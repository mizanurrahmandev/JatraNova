import 'dart:math' as math;

import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/qr_token_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

class DemoPaymentLocalException implements Exception {
  const DemoPaymentLocalException(this.failure);

  final Failure failure;
}

abstract class IDemoPaymentLocalDataSource {
  Future<DemoPaymentResult> executeDemoPayment({
    required DemoPaymentAttemptRequest request,
    required SeatHoldOwner owner,
    required String languageCode,
  });
}

@LazySingleton(as: IDemoPaymentLocalDataSource)
class DemoPaymentLocalDataSourceImpl implements IDemoPaymentLocalDataSource {
  DemoPaymentLocalDataSourceImpl(
    this._database,
    this._clock,
    this._qrTokenService,
  ) : _uuid = const Uuid();

  DemoPaymentLocalDataSourceImpl.withUuid(
    this._database,
    this._clock,
    this._qrTokenService,
    this._uuid,
  );

  final Database _database;
  final IBookingClock _clock;
  final IQrTokenService _qrTokenService;
  final Uuid _uuid;

  @override
  Future<DemoPaymentResult> executeDemoPayment({
    required DemoPaymentAttemptRequest request,
    required SeatHoldOwner owner,
    required String languageCode,
  }) async {
    final nowUtcMs = _clock.nowUtcMs();
    final isBangla = languageCode.trim().toLowerCase() == 'bn';

    // When confirming (`success`), run a read-only preflight check and generate
    // AES-256-GCM QR tokens outside any open SQLite transaction so
    // `IQrMasterKeyStore` / `IQrKeyDependencyChecker` never query `_database`
    // while a transaction lock is held.
    final preGeneratedTickets = <int, _PreGeneratedTicketQr>{};
    if (request.simulatedOutcome == DemoPaymentOutcome.success) {
      final existingPreCheck = await _database.query(
        DbTables.demoPayments,
        columns: const <String>[DemoPaymentsCols.id],
        where: '${DemoPaymentsCols.idempotencyKey} = ?',
        whereArgs: <Object?>[request.idempotencyKey],
        limit: 1,
      );
      if (existingPreCheck.isEmpty) {
        final preJourney = await _loadAuthoritativeJourney(
          txn: _database,
          isConnecting: request.isConnecting,
          leg1TripId: request.leg1TripId,
          leg2TripId: request.leg2TripId,
          isBangla: isBangla,
        );
        final prePerPassengerMinor = request.isConnecting
            ? preJourney.leg1FareMinor + (preJourney.leg2FareMinor ?? 0)
            : preJourney.leg1FareMinor;
        if (prePerPassengerMinor * request.seatCount !=
            request.expectedTotalAmountMinor) {
          throw const DemoPaymentLocalException(
            Failure(
              type: FailureType.conflict,
              code: 'payment_amount_mismatch',
            ),
          );
        }
        await _verifySeatsHeldByOwner(
          txn: _database,
          tripId: request.leg1TripId,
          seatIds: request.leg1SelectedSeatIds,
          owner: owner,
          nowUtcMs: nowUtcMs,
        );
        if (request.isConnecting && request.leg2TripId != null) {
          await _verifySeatsHeldByOwner(
            txn: _database,
            tripId: request.leg2TripId!,
            seatIds: request.leg2SelectedSeatIds,
            owner: owner,
            nowUtcMs: nowUtcMs,
          );
        }
        for (final passenger in request.passengers) {
          final ticketId = _uuid.v4();
          final qrResult = await _qrTokenService.generateAndEncrypt(
            ticketId: ticketId,
          );
          final generatedQr = qrResult.fold(
            (failure) => throw DemoPaymentLocalException(failure),
            (token) => token,
          );
          preGeneratedTickets[passenger.passengerGroupIndex] =
              _PreGeneratedTicketQr(
                ticketId: ticketId,
                qrToken: generatedQr,
              );
        }
      }
    }

    return _database.transaction<DemoPaymentResult>((Transaction txn) async {
      // 1. Check idempotency key first so duplicate clicks replay atomically.
      final existingPaymentRows = await txn.query(
        DbTables.demoPayments,
        where: '${DemoPaymentsCols.idempotencyKey} = ?',
        whereArgs: <Object?>[request.idempotencyKey],
        limit: 1,
      );

      if (existingPaymentRows.isNotEmpty) {
        return _handleIdempotentReplay(
          txn: txn,
          existingPaymentRow: existingPaymentRows.first,
          request: request,
          owner: owner,
          isBangla: isBangla,
        );
      }

      // 2. Load authoritative active trips, connection rule, and per-seat fare.
      final journey = await _loadAuthoritativeJourney(
        txn: txn,
        isConnecting: request.isConnecting,
        leg1TripId: request.leg1TripId,
        leg2TripId: request.leg2TripId,
        isBangla: isBangla,
      );

      final perPassengerMinor = request.isConnecting
          ? journey.leg1FareMinor + (journey.leg2FareMinor ?? 0)
          : journey.leg1FareMinor;
      final authoritativeTotalMinor = perPassengerMinor * request.seatCount;
      if (authoritativeTotalMinor != request.expectedTotalAmountMinor) {
        throw const DemoPaymentLocalException(
          Failure(type: FailureType.conflict, code: 'payment_amount_mismatch'),
        );
      }

      // 3. Reclaim expired holds lazily and verify active hold ownership.
      await _reclaimExpiredHolds(
        txn,
        tripId: request.leg1TripId,
        nowUtcMs: nowUtcMs,
      );
      if (request.isConnecting && request.leg2TripId != null) {
        await _reclaimExpiredHolds(
          txn,
          tripId: request.leg2TripId!,
          nowUtcMs: nowUtcMs,
        );
      }

      final leg1SeatRows = await _verifySeatsHeldByOwner(
        txn: txn,
        tripId: request.leg1TripId,
        seatIds: request.leg1SelectedSeatIds,
        owner: owner,
        nowUtcMs: nowUtcMs,
      );
      final leg2SeatRows = request.isConnecting && request.leg2TripId != null
          ? await _verifySeatsHeldByOwner(
              txn: txn,
              tripId: request.leg2TripId!,
              seatIds: request.leg2SelectedSeatIds,
              owner: owner,
              nowUtcMs: nowUtcMs,
            )
          : const <Map<String, Object?>>[];

      // 4. Sort passengers strictly by group index 1..N matching seat order.
      final sortedPassengers = List<BookingDraftPassengerEntity>.from(
        request.passengers,
      )..sort((a, b) => a.passengerGroupIndex.compareTo(b.passengerGroupIndex));

      await _verifyPassengerEntitiesInTxn(
        txn: txn,
        passengers: sortedPassengers,
        owner: owner,
      );

      // 5. Create or reuse pending/failed/cancelled master booking + legs + passengers.
      final bookingMeta = await _ensureBookingRecords(
        txn: txn,
        request: request,
        owner: owner,
        journey: journey,
        sortedPassengers: sortedPassengers,
        leg1SeatRows: leg1SeatRows,
        leg2SeatRows: leg2SeatRows,
        authoritativeTotalMinor: authoritativeTotalMinor,
        nowUtcMs: nowUtcMs,
      );

      // 6. Insert Demo Payment attempt record.
      final paymentId = _uuid.v4();
      await txn.insert(DbTables.demoPayments, <String, Object?>{
        DemoPaymentsCols.id: paymentId,
        DemoPaymentsCols.bookingId: bookingMeta.bookingId,
        DemoPaymentsCols.idempotencyKey: request.idempotencyKey,
        DemoPaymentsCols.method: request.method.storageValue,
        DemoPaymentsCols.status: request.simulatedOutcome.storageValue,
        DemoPaymentsCols.amountMinor: authoritativeTotalMinor,
        DemoPaymentsCols.createdAt: nowUtcMs,
        DemoPaymentsCols.completedAt: nowUtcMs,
      });

      // 7. Apply outcome: failed/cancelled keeps holds intact; success commits 10 steps.
      if (request.simulatedOutcome != DemoPaymentOutcome.success) {
        final targetBookingStatus =
            request.simulatedOutcome == DemoPaymentOutcome.failed
            ? 'payment_failed'
            : 'payment_cancelled';
        await txn.update(
          DbTables.bookings,
          <String, Object?>{
            BookingsCols.bookingStatus: targetBookingStatus,
            BookingsCols.paymentStatus: 'pending',
            BookingsCols.updatedAt: nowUtcMs,
          },
          where: '${BookingsCols.id} = ?',
          whereArgs: <Object?>[bookingMeta.bookingId],
        );

        return DemoPaymentResult(
          bookingId: bookingMeta.bookingId,
          bookingNumber: bookingMeta.bookingNumber,
          paymentId: paymentId,
          idempotencyKey: request.idempotencyKey,
          method: request.method,
          outcome: request.simulatedOutcome,
          bookingStatus: targetBookingStatus,
          paymentStatus: 'pending',
          totalAmountMinor: authoritativeTotalMinor,
          isConnecting: request.isConnecting,
          originCity: journey.originCity,
          destinationCity: journey.destinationCity,
          departureAt: DateTime.fromMillisecondsSinceEpoch(
            journey.departureAtUtcMs,
            isUtc: true,
          ),
          arrivalAt: DateTime.fromMillisecondsSinceEpoch(
            journey.arrivalAtUtcMs,
            isUtc: true,
          ),
          hubStopName: journey.hubStopName,
          leg1BusName: journey.leg1BusName,
          leg2BusName: journey.leg2BusName,
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            bookingMeta.createdAtUtcMs,
            isUtc: true,
          ),
          completedAt: DateTime.fromMillisecondsSinceEpoch(
            nowUtcMs,
            isUtc: true,
          ),
        );
      }

      // Confirmed path: update booking to confirmed + paid.
      await txn.update(
        DbTables.bookings,
        <String, Object?>{
          BookingsCols.bookingStatus: 'confirmed',
          BookingsCols.paymentStatus: 'paid',
          BookingsCols.updatedAt: nowUtcMs,
        },
        where: '${BookingsCols.id} = ?',
        whereArgs: <Object?>[bookingMeta.bookingId],
      );

      // Atomically book all held seats, clearing hold fields.
      await _bookHeldSeatsInTxn(
        txn: txn,
        tripId: request.leg1TripId,
        seatIds: request.leg1SelectedSeatIds,
        bookingId: bookingMeta.bookingId,
        owner: owner,
        nowUtcMs: nowUtcMs,
      );
      if (request.isConnecting && request.leg2TripId != null) {
        await _bookHeldSeatsInTxn(
          txn: txn,
          tripId: request.leg2TripId!,
          seatIds: request.leg2SelectedSeatIds,
          bookingId: bookingMeta.bookingId,
          owner: owner,
          nowUtcMs: nowUtcMs,
        );
      }

      // Issue one Master E-Ticket + TicketLeg(s) + encrypted TicketQrToken per passenger.
      final issuedTickets = <ConfirmedTicketSummary>[];
      for (var i = 0; i < sortedPassengers.length; i++) {
        final passenger = sortedPassengers[i];
        final preGenerated =
            preGeneratedTickets[passenger.passengerGroupIndex]!;
        final ticketId = preGenerated.ticketId;
        final ticketNumber = await _generateUniqueTicketNumber(
          txn: txn,
          nowUtcMs: nowUtcMs,
          sequenceOffset: i,
        );
        final trimmedEmail = passenger.email?.trim();

        await txn.insert(DbTables.tickets, <String, Object?>{
          TicketsCols.id: ticketId,
          TicketsCols.ticketNumber: ticketNumber,
          TicketsCols.bookingId: bookingMeta.bookingId,
          TicketsCols.passengerGroupIndex: passenger.passengerGroupIndex,
          TicketsCols.ownerUserId: owner.userId,
          TicketsCols.holderName: passenger.fullName.trim(),
          TicketsCols.holderMobile: passenger.mobile.trim(),
          TicketsCols.holderEmail:
              (trimmedEmail != null && trimmedEmail.isNotEmpty)
              ? trimmedEmail
              : null,
          TicketsCols.originalTicketPriceMinor: perPassengerMinor,
          TicketsCols.status: 'issued',
          TicketsCols.issuedAt: nowUtcMs,
        });

        final leg1SeatRow = leg1SeatRows[i];
        final leg1SeatNumber =
            leg1SeatRow[TripSeatsCols.seatNumber] as String;
        final leg1PassengerRowId =
            bookingMeta.leg1PassengerIdsByGroup[passenger.passengerGroupIndex]!;

        await txn.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: _uuid.v4(),
          TicketLegsCols.ticketId: ticketId,
          TicketLegsCols.bookingId: bookingMeta.bookingId,
          TicketLegsCols.bookingLegId: bookingMeta.leg1BookingLegId,
          TicketLegsCols.legOrder: 1,
          TicketLegsCols.bookingPassengerId: leg1PassengerRowId,
          TicketLegsCols.passengerGroupIndex: passenger.passengerGroupIndex,
          TicketLegsCols.boardingStatus: 'pending',
          TicketLegsCols.validatedAt: null,
          TicketLegsCols.missedAt: null,
          TicketLegsCols.validatedByDemoContext: null,
        });

        String? leg2SeatNumber;
        if (request.isConnecting && bookingMeta.leg2BookingLegId != null) {
          final leg2SeatRow = leg2SeatRows[i];
          leg2SeatNumber = leg2SeatRow[TripSeatsCols.seatNumber] as String;
          final leg2PassengerRowId = bookingMeta
              .leg2PassengerIdsByGroup[passenger.passengerGroupIndex]!;
          await txn.insert(DbTables.ticketLegs, <String, Object?>{
            TicketLegsCols.id: _uuid.v4(),
            TicketLegsCols.ticketId: ticketId,
            TicketLegsCols.bookingId: bookingMeta.bookingId,
            TicketLegsCols.bookingLegId: bookingMeta.leg2BookingLegId,
            TicketLegsCols.legOrder: 2,
            TicketLegsCols.bookingPassengerId: leg2PassengerRowId,
            TicketLegsCols.passengerGroupIndex: passenger.passengerGroupIndex,
            TicketLegsCols.boardingStatus: 'pending',
            TicketLegsCols.validatedAt: null,
            TicketLegsCols.missedAt: null,
            TicketLegsCols.validatedByDemoContext: null,
          });
        }

        final generatedQr = preGenerated.qrToken;

        await txn.insert(DbTables.ticketQrTokens, <String, Object?>{
          TicketQrTokensCols.id: _uuid.v4(),
          TicketQrTokensCols.ticketId: ticketId,
          TicketQrTokensCols.tokenHash: generatedQr.tokenHash,
          TicketQrTokensCols.encryptedToken: generatedQr.encryptedToken,
          TicketQrTokensCols.keyVersion: generatedQr.keyVersion,
          TicketQrTokensCols.status: 'active',
          TicketQrTokensCols.createdAt: nowUtcMs,
          TicketQrTokensCols.revokedAt: null,
        });

        issuedTickets.add(
          ConfirmedTicketSummary(
            ticketId: ticketId,
            ticketNumber: ticketNumber,
            passengerGroupIndex: passenger.passengerGroupIndex,
            holderName: passenger.fullName.trim(),
            holderMobile: passenger.mobile.trim(),
            originalTicketPriceMinor: perPassengerMinor,
            leg1SeatNumber: leg1SeatNumber,
            leg2SeatNumber: leg2SeatNumber,
          ),
        );
      }

      // Insert local confirmation notification for signed-in users only.
      if (owner.isAuthenticated && owner.userId != null) {
        final ticketCount = issuedTickets.length;
        final enCountLabel = ticketCount == 1 ? '1 ticket' : '$ticketCount tickets';
        final bnCountLabel = '${_toBanglaDigits(ticketCount)}টি টিকিট';
        await txn.insert(DbTables.notifications, <String, Object?>{
          NotificationsCols.id: _uuid.v4(),
          NotificationsCols.userId: owner.userId,
          NotificationsCols.titleEn: 'Booking Confirmed',
          NotificationsCols.titleBn: 'বুকিং নিশ্চিত হয়েছে',
          NotificationsCols.messageEn:
              'Your demo booking ${bookingMeta.bookingNumber} is confirmed with $enCountLabel.',
          NotificationsCols.messageBn:
              'আপনার ডেমো বুকিং ${bookingMeta.bookingNumber} ($bnCountLabel) নিশ্চিত হয়েছে।',
          NotificationsCols.category: 'booking',
          NotificationsCols.isRead: 0,
          NotificationsCols.relatedRecordType: 'booking',
          NotificationsCols.relatedRecordId: bookingMeta.bookingId,
          NotificationsCols.createdAt: nowUtcMs,
        });
      }

      return DemoPaymentResult(
        bookingId: bookingMeta.bookingId,
        bookingNumber: bookingMeta.bookingNumber,
        paymentId: paymentId,
        idempotencyKey: request.idempotencyKey,
        method: request.method,
        outcome: DemoPaymentOutcome.success,
        bookingStatus: 'confirmed',
        paymentStatus: 'paid',
        totalAmountMinor: authoritativeTotalMinor,
        isConnecting: request.isConnecting,
        originCity: journey.originCity,
        destinationCity: journey.destinationCity,
        departureAt: DateTime.fromMillisecondsSinceEpoch(
          journey.departureAtUtcMs,
          isUtc: true,
        ),
        arrivalAt: DateTime.fromMillisecondsSinceEpoch(
          journey.arrivalAtUtcMs,
          isUtc: true,
        ),
        hubStopName: journey.hubStopName,
        leg1BusName: journey.leg1BusName,
        leg2BusName: journey.leg2BusName,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          bookingMeta.createdAtUtcMs,
          isUtc: true,
        ),
        completedAt: DateTime.fromMillisecondsSinceEpoch(
          nowUtcMs,
          isUtc: true,
        ),
        tickets: List<ConfirmedTicketSummary>.unmodifiable(issuedTickets),
      );
    });
  }

  Future<DemoPaymentResult> _handleIdempotentReplay({
    required Transaction txn,
    required Map<String, Object?> existingPaymentRow,
    required DemoPaymentAttemptRequest request,
    required SeatHoldOwner owner,
    required bool isBangla,
  }) async {
    final existingBookingId =
        existingPaymentRow[DemoPaymentsCols.bookingId] as String;
    final bookingRows = await txn.query(
      DbTables.bookings,
      where: '${BookingsCols.id} = ?',
      whereArgs: <Object?>[existingBookingId],
      limit: 1,
    );
    if (bookingRows.isEmpty) {
      throw const DemoPaymentLocalException(
        Failure(type: FailureType.database, code: 'payment_booking_missing'),
      );
    }

    final bookingRow = bookingRows.first;
    final storedMethod = existingPaymentRow[DemoPaymentsCols.method] as String;
    final storedStatus = existingPaymentRow[DemoPaymentsCols.status] as String;
    final storedAmount =
        existingPaymentRow[DemoPaymentsCols.amountMinor] as int;
    final storedBookingType = bookingRow[BookingsCols.bookingType] as String;
    final storedUserId = bookingRow[BookingsCols.userId] as String?;
    final expectedBookingType = request.isConnecting ? 'connecting' : 'direct';

    final matchesFingerprint =
        existingBookingId == request.bookingId &&
        storedAmount == request.expectedTotalAmountMinor &&
        storedMethod == request.method.storageValue &&
        storedBookingType == expectedBookingType &&
        storedUserId == owner.userId &&
        storedStatus == request.simulatedOutcome.storageValue;

    if (!matchesFingerprint) {
      throw const DemoPaymentLocalException(
        Failure(
          type: FailureType.conflict,
          code: 'payment_idempotency_conflict',
        ),
      );
    }

    final journey = await _loadAuthoritativeJourney(
      txn: txn,
      isConnecting: request.isConnecting,
      leg1TripId: request.leg1TripId,
      leg2TripId: request.leg2TripId,
      isBangla: isBangla,
    );

    final storedOutcome =
        DemoPaymentOutcome.fromStorageValue(storedStatus) ??
        DemoPaymentOutcome.failed;
    final bookingStatus = bookingRow[BookingsCols.bookingStatus] as String;
    final paymentStatus = bookingRow[BookingsCols.paymentStatus] as String;

    var tickets = const <ConfirmedTicketSummary>[];
    if (storedOutcome == DemoPaymentOutcome.success &&
        bookingStatus == 'confirmed') {
      tickets = await _loadIssuedTicketsForBooking(
        txn: txn,
        bookingId: existingBookingId,
      );
    }

    return DemoPaymentResult(
      bookingId: existingBookingId,
      bookingNumber: bookingRow[BookingsCols.bookingNumber] as String,
      paymentId: existingPaymentRow[DemoPaymentsCols.id] as String,
      idempotencyKey: request.idempotencyKey,
      method: request.method,
      outcome: storedOutcome,
      bookingStatus: bookingStatus,
      paymentStatus: paymentStatus,
      totalAmountMinor: storedAmount,
      isConnecting: request.isConnecting,
      originCity: journey.originCity,
      destinationCity: journey.destinationCity,
      departureAt: DateTime.fromMillisecondsSinceEpoch(
        journey.departureAtUtcMs,
        isUtc: true,
      ),
      arrivalAt: DateTime.fromMillisecondsSinceEpoch(
        journey.arrivalAtUtcMs,
        isUtc: true,
      ),
      hubStopName: journey.hubStopName,
      leg1BusName: journey.leg1BusName,
      leg2BusName: journey.leg2BusName,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        bookingRow[BookingsCols.createdAt] as int,
        isUtc: true,
      ),
      completedAt: DateTime.fromMillisecondsSinceEpoch(
        (existingPaymentRow[DemoPaymentsCols.completedAt] as int?) ??
            (existingPaymentRow[DemoPaymentsCols.createdAt] as int),
        isUtc: true,
      ),
      tickets: tickets,
      isIdempotentReplay: true,
    );
  }

  Future<List<ConfirmedTicketSummary>> _loadIssuedTicketsForBooking({
    required Transaction txn,
    required String bookingId,
  }) async {
    final ticketRows = await txn.query(
      DbTables.tickets,
      where: '${TicketsCols.bookingId} = ?',
      whereArgs: <Object?>[bookingId],
      orderBy: '${TicketsCols.passengerGroupIndex} ASC',
    );
    if (ticketRows.isEmpty) {
      return const <ConfirmedTicketSummary>[];
    }

    final legRows = await txn.rawQuery(
      '''
      SELECT
        tl.${TicketLegsCols.ticketId} AS ticket_id,
        tl.${TicketLegsCols.legOrder} AS leg_order,
        bp.${BookingPassengersCols.seatNumberSnapshot} AS seat_number_snapshot
      FROM ${DbTables.ticketLegs} tl
      INNER JOIN ${DbTables.bookingPassengers} bp
        ON bp.${BookingPassengersCols.id} = tl.${TicketLegsCols.bookingPassengerId}
      WHERE tl.${TicketLegsCols.bookingId} = ?
      ORDER BY tl.${TicketLegsCols.legOrder} ASC
      ''',
      <Object?>[bookingId],
    );

    final seatsByTicket = <String, Map<int, String>>{};
    for (final row in legRows) {
      final tid = row['ticket_id'] as String;
      final order = row['leg_order'] as int;
      final seatNum = row['seat_number_snapshot'] as String;
      seatsByTicket.putIfAbsent(tid, () => <int, String>{})[order] = seatNum;
    }

    return List<ConfirmedTicketSummary>.unmodifiable(
      ticketRows.map((row) {
        final ticketId = row[TicketsCols.id] as String;
        final seatMap = seatsByTicket[ticketId] ?? const <int, String>{};
        return ConfirmedTicketSummary(
          ticketId: ticketId,
          ticketNumber: row[TicketsCols.ticketNumber] as String,
          passengerGroupIndex: row[TicketsCols.passengerGroupIndex] as int,
          holderName: row[TicketsCols.holderName] as String,
          holderMobile: row[TicketsCols.holderMobile] as String,
          originalTicketPriceMinor:
              row[TicketsCols.originalTicketPriceMinor] as int,
          leg1SeatNumber: seatMap[1] ?? '',
          leg2SeatNumber: seatMap[2],
        );
      }),
    );
  }

  Future<_AuthoritativeJourneyMeta> _loadAuthoritativeJourney({
    required DatabaseExecutor txn,
    required bool isConnecting,
    required String leg1TripId,
    String? leg2TripId,
    required bool isBangla,
  }) async {
    final leg1 = await _loadSingleTripMeta(txn: txn, tripId: leg1TripId);
    if (!isConnecting) {
      return _AuthoritativeJourneyMeta(
        originCity: isBangla ? leg1.originNameBn : leg1.originNameEn,
        destinationCity: isBangla
            ? leg1.destinationNameBn
            : leg1.destinationNameEn,
        departureAtUtcMs: leg1.departureAtUtcMs,
        arrivalAtUtcMs: leg1.arrivalAtUtcMs,
        leg1BusName: isBangla ? leg1.busNameBn : leg1.busNameEn,
        leg1FareMinor: leg1.fareMinor,
      );
    }

    if (leg2TripId == null || leg2TripId == leg1TripId) {
      throw const DemoPaymentLocalException(
        Failure(
          type: FailureType.validation,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    final leg2 = await _loadSingleTripMeta(txn: txn, tripId: leg2TripId);
    if (leg1.operatorId != leg2.operatorId ||
        leg1.destinationStopId != leg2.originStopId ||
        leg1.arrivalAtUtcMs >= leg2.departureAtUtcMs) {
      throw const DemoPaymentLocalException(
        Failure(
          type: FailureType.notEligible,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    final ruleRows = await txn.query(
      DbTables.connectionRules,
      columns: <String>[
        ConnectionRulesCols.minBufferMinutes,
        ConnectionRulesCols.maxBufferMinutes,
      ],
      where:
          '${ConnectionRulesCols.hubStopId} = ? '
          'AND ${ConnectionRulesCols.isActive} = 1 '
          'AND (${ConnectionRulesCols.operatorId} IS NULL OR ${ConnectionRulesCols.operatorId} = ?)',
      whereArgs: <Object?>[leg1.destinationStopId, leg1.operatorId],
      orderBy:
          'CASE WHEN ${ConnectionRulesCols.operatorId} IS NOT NULL THEN 0 ELSE 1 END ASC',
      limit: 1,
    );
    if (ruleRows.isEmpty) {
      throw const DemoPaymentLocalException(
        Failure(
          type: FailureType.notEligible,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    final rule = ruleRows.first;
    final diffMs = leg2.departureAtUtcMs - leg1.arrivalAtUtcMs;
    final minMs = (rule[ConnectionRulesCols.minBufferMinutes] as int) * 60000;
    final maxMs = (rule[ConnectionRulesCols.maxBufferMinutes] as int) * 60000;
    if (diffMs < minMs || diffMs > maxMs) {
      throw const DemoPaymentLocalException(
        Failure(
          type: FailureType.notEligible,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    return _AuthoritativeJourneyMeta(
      originCity: isBangla ? leg1.originNameBn : leg1.originNameEn,
      destinationCity: isBangla
          ? leg2.destinationNameBn
          : leg2.destinationNameEn,
      departureAtUtcMs: leg1.departureAtUtcMs,
      arrivalAtUtcMs: leg2.arrivalAtUtcMs,
      hubStopName: isBangla ? leg1.destinationNameBn : leg1.destinationNameEn,
      hubStopNameEn: leg1.destinationNameEn,
      hubStopNameBn: leg1.destinationNameBn,
      bufferMinutes: diffMs ~/ 60000,
      leg1BusName: isBangla ? leg1.busNameBn : leg1.busNameEn,
      leg2BusName: isBangla ? leg2.busNameBn : leg2.busNameEn,
      leg1FareMinor: leg1.fareMinor,
      leg2FareMinor: leg2.fareMinor,
    );
  }

  Future<_TripMeta> _loadSingleTripMeta({
    required DatabaseExecutor txn,
    required String tripId,
  }) async {
    final rows = await txn.rawQuery(
      '''
      SELECT
        t.${TripsCols.operatorId} AS operator_id,
        t.${TripsCols.originStopId} AS origin_stop_id,
        t.${TripsCols.destinationStopId} AS destination_stop_id,
        t.${TripsCols.busNameEn} AS bus_name_en,
        t.${TripsCols.busNameBn} AS bus_name_bn,
        t.${TripsCols.departureAt} AS departure_at,
        t.${TripsCols.arrivalAt} AS arrival_at,
        t.${TripsCols.fareMinor} AS fare_minor,
        orig.${StopsCols.nameEn} AS orig_name_en,
        orig.${StopsCols.nameBn} AS orig_name_bn,
        dest.${StopsCols.nameEn} AS dest_name_en,
        dest.${StopsCols.nameBn} AS dest_name_bn
      FROM ${DbTables.trips} t
      INNER JOIN ${DbTables.busOperators} o
        ON o.${BusOperatorsCols.id} = t.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = t.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = t.${TripsCols.destinationStopId}
      WHERE t.${TripsCols.id} = ?
        AND t.${TripsCols.isActive} = 1
      LIMIT 1
      ''',
      <Object?>[tripId],
    );

    if (rows.isEmpty) {
      throw const DemoPaymentLocalException(
        Failure(type: FailureType.notFound, code: 'trip_not_found'),
      );
    }

    final row = rows.first;
    return _TripMeta(
      operatorId: row['operator_id'] as String,
      originStopId: row['origin_stop_id'] as String,
      destinationStopId: row['destination_stop_id'] as String,
      busNameEn: row['bus_name_en'] as String,
      busNameBn: row['bus_name_bn'] as String,
      departureAtUtcMs: row['departure_at'] as int,
      arrivalAtUtcMs: row['arrival_at'] as int,
      fareMinor: row['fare_minor'] as int,
      originNameEn: row['orig_name_en'] as String,
      originNameBn: row['orig_name_bn'] as String,
      destinationNameEn: row['dest_name_en'] as String,
      destinationNameBn: row['dest_name_bn'] as String,
    );
  }

  Future<void> _reclaimExpiredHolds(
    Transaction txn, {
    required String tripId,
    required int nowUtcMs,
  }) async {
    await txn.update(
      DbTables.tripSeats,
      <String, Object?>{
        TripSeatsCols.status: 'available',
        TripSeatsCols.holdUserId: null,
        TripSeatsCols.holdSessionId: null,
        TripSeatsCols.holdExpiry: null,
      },
      where:
          '${TripSeatsCols.tripId} = ? '
          'AND ${TripSeatsCols.status} = ? '
          'AND ${TripSeatsCols.holdExpiry} <= ?',
      whereArgs: <Object?>[tripId, 'held', nowUtcMs],
    );
  }

  Future<List<Map<String, Object?>>> _verifySeatsHeldByOwner({
    required DatabaseExecutor txn,
    required String tripId,
    required List<String> seatIds,
    required SeatHoldOwner owner,
    required int nowUtcMs,
  }) async {
    if (seatIds.isEmpty) {
      throw const DemoPaymentLocalException(
        Failure(
          type: FailureType.validation,
          code: 'seat_selection_incomplete',
        ),
      );
    }

    final placeholders = List<String>.filled(seatIds.length, '?').join(', ');
    final rows = await txn.query(
      DbTables.tripSeats,
      where:
          '${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.id} IN ($placeholders)',
      whereArgs: <Object?>[tripId, ...seatIds],
    );

    final byId = <String, Map<String, Object?>>{
      for (final row in rows) row[TripSeatsCols.id] as String: row,
    };

    final ordered = <Map<String, Object?>>[];
    for (final seatId in seatIds) {
      final seat = byId[seatId];
      if (seat == null) {
        throw const DemoPaymentLocalException(
          Failure(type: FailureType.validation, code: 'invalid_seat'),
        );
      }

      final rawStatus = seat[TripSeatsCols.status] as String;
      if (rawStatus == 'available') {
        throw const DemoPaymentLocalException(
          Failure(type: FailureType.holdExpired, code: 'hold_expired'),
        );
      }
      if (rawStatus == 'blocked' || rawStatus == 'booked') {
        throw const DemoPaymentLocalException(
          Failure(type: FailureType.conflict, code: 'seat_unavailable'),
        );
      }

      final holdExpiry = seat[TripSeatsCols.holdExpiry] as int?;
      if (rawStatus != 'held' || holdExpiry == null || holdExpiry <= nowUtcMs) {
        throw const DemoPaymentLocalException(
          Failure(type: FailureType.holdExpired, code: 'hold_expired'),
        );
      }

      final holdUserId = seat[TripSeatsCols.holdUserId] as String?;
      final holdSessionId = seat[TripSeatsCols.holdSessionId] as String?;
      final ownsSeat = owner.isAuthenticated
          ? (holdUserId == owner.userId && holdSessionId == null)
          : (holdSessionId == owner.guestSessionId && holdUserId == null);

      if (!ownsSeat) {
        throw const DemoPaymentLocalException(
          Failure(type: FailureType.conflict, code: 'hold_ownership_conflict'),
        );
      }
      ordered.add(seat);
    }

    return ordered;
  }

  Future<void> _verifyPassengerEntitiesInTxn({
    required Transaction txn,
    required List<BookingDraftPassengerEntity> passengers,
    required SeatHoldOwner owner,
  }) async {
    if (owner.isAuthenticated) {
      final userRows = await txn.query(
        DbTables.users,
        columns: <String>[UsersCols.id],
        where: '${UsersCols.id} = ?',
        whereArgs: <Object?>[owner.userId],
        limit: 1,
      );
      if (userRows.isEmpty) {
        throw const DemoPaymentLocalException(
          Failure(type: FailureType.unauthorized, code: 'user_not_found'),
        );
      }
    }

    for (final passenger in passengers) {
      if (owner.isAuthenticated && passenger.passengerGroupIndex > 1) {
        final savedId = passenger.savedPassengerId?.trim();
        if (savedId == null || savedId.isEmpty) {
          throw const DemoPaymentLocalException(
            Failure(
              type: FailureType.validation,
              code: 'saved_passenger_required',
            ),
          );
        }
        final savedRows = await txn.query(
          DbTables.savedPassengers,
          columns: <String>[SavedPassengersCols.id],
          where:
              '${SavedPassengersCols.id} = ? AND ${SavedPassengersCols.userId} = ?',
          whereArgs: <Object?>[savedId, owner.userId],
          limit: 1,
        );
        if (savedRows.isEmpty) {
          throw const DemoPaymentLocalException(
            Failure(
              type: FailureType.notFound,
              code: 'saved_passenger_not_found',
            ),
          );
        }
      } else if (passenger.savedPassengerId != null &&
          passenger.savedPassengerId!.trim().isNotEmpty) {
        throw DemoPaymentLocalException(
          Failure(
            type: FailureType.validation,
            code: owner.isAuthenticated
                ? 'passenger_1_saved_id_not_allowed'
                : 'guest_saved_passenger_not_allowed',
          ),
        );
      }
    }
  }

  Future<_BookingGraphMeta> _ensureBookingRecords({
    required Transaction txn,
    required DemoPaymentAttemptRequest request,
    required SeatHoldOwner owner,
    required _AuthoritativeJourneyMeta journey,
    required List<BookingDraftPassengerEntity> sortedPassengers,
    required List<Map<String, Object?>> leg1SeatRows,
    required List<Map<String, Object?>> leg2SeatRows,
    required int authoritativeTotalMinor,
    required int nowUtcMs,
  }) async {
    final expectedType = request.isConnecting ? 'connecting' : 'direct';
    final existingBookings = await txn.query(
      DbTables.bookings,
      where: '${BookingsCols.id} = ?',
      whereArgs: <Object?>[request.bookingId],
      limit: 1,
    );

    if (existingBookings.isNotEmpty) {
      final existing = existingBookings.first;
      final existingUserId = existing[BookingsCols.userId] as String?;
      final existingStatus = existing[BookingsCols.bookingStatus] as String;
      final existingPayStatus = existing[BookingsCols.paymentStatus] as String;
      final existingType = existing[BookingsCols.bookingType] as String;
      final existingTotal = existing[BookingsCols.totalAmountMinor] as int;

      if (existingUserId != owner.userId ||
          existingType != expectedType ||
          existingTotal != authoritativeTotalMinor) {
        throw const DemoPaymentLocalException(
          Failure(
            type: FailureType.conflict,
            code: 'booking_ownership_conflict',
          ),
        );
      }

      if (existingStatus == 'confirmed' || existingPayStatus == 'paid') {
        throw const DemoPaymentLocalException(
          Failure(
            type: FailureType.conflict,
            code: 'booking_already_confirmed',
          ),
        );
      }

      await txn.update(
        DbTables.bookings,
        <String, Object?>{
          BookingsCols.bookingStatus: 'pending_payment',
          BookingsCols.paymentStatus: 'pending',
          BookingsCols.updatedAt: nowUtcMs,
        },
        where: '${BookingsCols.id} = ?',
        whereArgs: <Object?>[request.bookingId],
      );

      final legRows = await txn.query(
        DbTables.bookingLegs,
        where: '${BookingLegsCols.bookingId} = ?',
        whereArgs: <Object?>[request.bookingId],
        orderBy: '${BookingLegsCols.legOrder} ASC',
      );
      final passengerRows = await txn.query(
        DbTables.bookingPassengers,
        where: '${BookingPassengersCols.bookingId} = ?',
        whereArgs: <Object?>[request.bookingId],
      );

      final leg1Row = legRows.firstWhere(
        (r) => r[BookingLegsCols.legOrder] == 1,
      );
      final leg1Id = leg1Row[BookingLegsCols.id] as String;
      final leg2Row = request.isConnecting
          ? legRows.firstWhere((r) => r[BookingLegsCols.legOrder] == 2)
          : null;
      final leg2Id = leg2Row?[BookingLegsCols.id] as String?;

      final leg1Passengers = <int, String>{};
      final leg2Passengers = <int, String>{};
      for (final row in passengerRows) {
        final legId = row[BookingPassengersCols.bookingLegId] as String;
        final groupIndex =
            row[BookingPassengersCols.passengerGroupIndex] as int;
        final rowId = row[BookingPassengersCols.id] as String;
        if (legId == leg1Id) {
          leg1Passengers[groupIndex] = rowId;
        } else if (leg2Id != null && legId == leg2Id) {
          leg2Passengers[groupIndex] = rowId;
        }
      }

      return _BookingGraphMeta(
        bookingId: request.bookingId,
        bookingNumber: existing[BookingsCols.bookingNumber] as String,
        createdAtUtcMs: existing[BookingsCols.createdAt] as int,
        leg1BookingLegId: leg1Id,
        leg2BookingLegId: leg2Id,
        leg1PassengerIdsByGroup: leg1Passengers,
        leg2PassengerIdsByGroup: leg2Passengers,
      );
    }

    final bookingNumber = await _resolveUniqueBookingNumber(
      txn: txn,
      preferred: request.bookingNumber,
      nowUtcMs: nowUtcMs,
    );

    await txn.insert(DbTables.bookings, <String, Object?>{
      BookingsCols.id: request.bookingId,
      BookingsCols.bookingNumber: bookingNumber,
      BookingsCols.userId: owner.userId,
      BookingsCols.bookingType: expectedType,
      BookingsCols.bookingStatus: 'pending_payment',
      BookingsCols.paymentStatus: 'pending',
      BookingsCols.totalAmountMinor: authoritativeTotalMinor,
      BookingsCols.createdAt: nowUtcMs,
      BookingsCols.updatedAt: nowUtcMs,
    });

    final leg1BookingLegId = _uuid.v4();
    await txn.insert(DbTables.bookingLegs, <String, Object?>{
      BookingLegsCols.id: leg1BookingLegId,
      BookingLegsCols.bookingId: request.bookingId,
      BookingLegsCols.tripId: request.leg1TripId,
      BookingLegsCols.legOrder: 1,
      BookingLegsCols.transferPointEn: journey.hubStopNameEn,
      BookingLegsCols.transferPointBn: journey.hubStopNameBn,
      BookingLegsCols.bufferMinutes: journey.bufferMinutes,
      BookingLegsCols.demoTrackingStage: 'scheduled',
      BookingLegsCols.demoDelayMinutes: 0,
    });

    String? leg2BookingLegId;
    if (request.isConnecting && request.leg2TripId != null) {
      leg2BookingLegId = _uuid.v4();
      await txn.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: leg2BookingLegId,
        BookingLegsCols.bookingId: request.bookingId,
        BookingLegsCols.tripId: request.leg2TripId,
        BookingLegsCols.legOrder: 2,
        BookingLegsCols.transferPointEn: journey.hubStopNameEn,
        BookingLegsCols.transferPointBn: journey.hubStopNameBn,
        BookingLegsCols.bufferMinutes: journey.bufferMinutes,
        BookingLegsCols.demoTrackingStage: 'scheduled',
        BookingLegsCols.demoDelayMinutes: 0,
      });
    }

    final leg1Passengers = <int, String>{};
    final leg2Passengers = <int, String>{};
    for (var i = 0; i < sortedPassengers.length; i++) {
      final p = sortedPassengers[i];
      final trimmedEmail = p.email?.trim();
      final emailValue = (trimmedEmail != null && trimmedEmail.isNotEmpty)
          ? trimmedEmail
          : null;
      final savedId = (owner.isAuthenticated && p.passengerGroupIndex > 1)
          ? p.savedPassengerId?.trim()
          : null;

      final leg1SeatRow = leg1SeatRows[i];
      final leg1PassengerId = _uuid.v4();
      await txn.insert(DbTables.bookingPassengers, <String, Object?>{
        BookingPassengersCols.id: leg1PassengerId,
        BookingPassengersCols.bookingId: request.bookingId,
        BookingPassengersCols.bookingLegId: leg1BookingLegId,
        BookingPassengersCols.tripId: request.leg1TripId,
        BookingPassengersCols.savedPassengerId: savedId,
        BookingPassengersCols.passengerGroupIndex: p.passengerGroupIndex,
        BookingPassengersCols.passengerName: p.fullName.trim(),
        BookingPassengersCols.passengerMobile: p.mobile.trim(),
        BookingPassengersCols.passengerEmail: emailValue,
        BookingPassengersCols.seatId: leg1SeatRow[TripSeatsCols.id],
        BookingPassengersCols.seatNumberSnapshot:
            leg1SeatRow[TripSeatsCols.seatNumber],
      });
      leg1Passengers[p.passengerGroupIndex] = leg1PassengerId;

      if (request.isConnecting &&
          request.leg2TripId != null &&
          leg2BookingLegId != null) {
        final leg2SeatRow = leg2SeatRows[i];
        final leg2PassengerId = _uuid.v4();
        await txn.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: leg2PassengerId,
          BookingPassengersCols.bookingId: request.bookingId,
          BookingPassengersCols.bookingLegId: leg2BookingLegId,
          BookingPassengersCols.tripId: request.leg2TripId,
          BookingPassengersCols.savedPassengerId: savedId,
          BookingPassengersCols.passengerGroupIndex: p.passengerGroupIndex,
          BookingPassengersCols.passengerName: p.fullName.trim(),
          BookingPassengersCols.passengerMobile: p.mobile.trim(),
          BookingPassengersCols.passengerEmail: emailValue,
          BookingPassengersCols.seatId: leg2SeatRow[TripSeatsCols.id],
          BookingPassengersCols.seatNumberSnapshot:
              leg2SeatRow[TripSeatsCols.seatNumber],
        });
        leg2Passengers[p.passengerGroupIndex] = leg2PassengerId;
      }
    }

    return _BookingGraphMeta(
      bookingId: request.bookingId,
      bookingNumber: bookingNumber,
      createdAtUtcMs: nowUtcMs,
      leg1BookingLegId: leg1BookingLegId,
      leg2BookingLegId: leg2BookingLegId,
      leg1PassengerIdsByGroup: leg1Passengers,
      leg2PassengerIdsByGroup: leg2Passengers,
    );
  }

  Future<void> _bookHeldSeatsInTxn({
    required Transaction txn,
    required String tripId,
    required List<String> seatIds,
    required String bookingId,
    required SeatHoldOwner owner,
    required int nowUtcMs,
  }) async {
    for (final seatId in seatIds) {
      final affected = await txn.rawUpdate(
        '''
        UPDATE ${DbTables.tripSeats}
        SET ${TripSeatsCols.status} = ?,
            ${TripSeatsCols.bookingId} = ?,
            ${TripSeatsCols.holdUserId} = NULL,
            ${TripSeatsCols.holdSessionId} = NULL,
            ${TripSeatsCols.holdExpiry} = NULL
        WHERE ${TripSeatsCols.id} = ?
          AND ${TripSeatsCols.tripId} = ?
          AND ${TripSeatsCols.status} = ?
          AND ${TripSeatsCols.holdExpiry} > ?
          AND (
            (? IS NOT NULL AND ${TripSeatsCols.holdUserId} = ? AND ${TripSeatsCols.holdSessionId} IS NULL)
            OR (? IS NULL AND ${TripSeatsCols.holdSessionId} = ? AND ${TripSeatsCols.holdUserId} IS NULL)
          )
        ''',
        <Object?>[
          'booked',
          bookingId,
          seatId,
          tripId,
          'held',
          nowUtcMs,
          owner.userId,
          owner.userId,
          owner.userId,
          owner.guestSessionId,
        ],
      );

      if (affected != 1) {
        throw const DemoPaymentLocalException(
          Failure(type: FailureType.conflict, code: 'seat_unavailable'),
        );
      }
    }
  }

  Future<String> _resolveUniqueBookingNumber({
    required Transaction txn,
    required String preferred,
    required int nowUtcMs,
  }) async {
    var candidate = preferred.trim();
    if (candidate.isNotEmpty) {
      final hit = await txn.query(
        DbTables.bookings,
        columns: <String>[BookingsCols.id],
        where: '${BookingsCols.bookingNumber} = ?',
        whereArgs: <Object?>[candidate],
        limit: 1,
      );
      if (hit.isEmpty) {
        return candidate;
      }
    }

    for (var attempt = 0; attempt < 10; attempt++) {
      candidate = _formatGeneratedNumber(
        prefix: 'JN',
        nowUtcMs: nowUtcMs,
        salt: attempt,
      );
      final hit = await txn.query(
        DbTables.bookings,
        columns: <String>[BookingsCols.id],
        where: '${BookingsCols.bookingNumber} = ?',
        whereArgs: <Object?>[candidate],
        limit: 1,
      );
      if (hit.isEmpty) {
        return candidate;
      }
    }

    return 'JN-${_uuid.v4().substring(0, 8).toUpperCase()}';
  }

  Future<String> _generateUniqueTicketNumber({
    required Transaction txn,
    required int nowUtcMs,
    required int sequenceOffset,
  }) async {
    for (var attempt = 0; attempt < 10; attempt++) {
      final candidate = _formatGeneratedNumber(
        prefix: 'TKT',
        nowUtcMs: nowUtcMs,
        salt: sequenceOffset * 17 + attempt,
      );
      final hit = await txn.query(
        DbTables.tickets,
        columns: <String>[TicketsCols.id],
        where: '${TicketsCols.ticketNumber} = ?',
        whereArgs: <Object?>[candidate],
        limit: 1,
      );
      if (hit.isEmpty) {
        return candidate;
      }
    }

    return 'TKT-${_uuid.v4().substring(0, 8).toUpperCase()}';
  }

  String _formatGeneratedNumber({
    required String prefix,
    required int nowUtcMs,
    required int salt,
  }) {
    final dt = DateTime.fromMillisecondsSinceEpoch(nowUtcMs, isUtc: true);
    final yyyy = dt.year.toString().padLeft(4, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final random = math.Random.secure().nextInt(0xFFFFFF);
    final suffix = ((random + salt) & 0xFFFFFF)
        .toRadixString(36)
        .toUpperCase()
        .padLeft(5, '0')
        .substring(0, 5);
    return '$prefix-$yyyy$mm$dd-$suffix';
  }

  String _toBanglaDigits(int value) {
    const digits = <String>['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    return value
        .toString()
        .split('')
        .map((ch) {
          final parsed = int.tryParse(ch);
          return parsed == null ? ch : digits[parsed];
        })
        .join();
  }
}

class _TripMeta {
  const _TripMeta({
    required this.operatorId,
    required this.originStopId,
    required this.destinationStopId,
    required this.busNameEn,
    required this.busNameBn,
    required this.departureAtUtcMs,
    required this.arrivalAtUtcMs,
    required this.fareMinor,
    required this.originNameEn,
    required this.originNameBn,
    required this.destinationNameEn,
    required this.destinationNameBn,
  });

  final String operatorId;
  final String originStopId;
  final String destinationStopId;
  final String busNameEn;
  final String busNameBn;
  final int departureAtUtcMs;
  final int arrivalAtUtcMs;
  final int fareMinor;
  final String originNameEn;
  final String originNameBn;
  final String destinationNameEn;
  final String destinationNameBn;
}

class _AuthoritativeJourneyMeta {
  const _AuthoritativeJourneyMeta({
    required this.originCity,
    required this.destinationCity,
    required this.departureAtUtcMs,
    required this.arrivalAtUtcMs,
    this.hubStopName,
    this.hubStopNameEn,
    this.hubStopNameBn,
    this.bufferMinutes,
    required this.leg1BusName,
    this.leg2BusName,
    required this.leg1FareMinor,
    this.leg2FareMinor,
  });

  final String originCity;
  final String destinationCity;
  final int departureAtUtcMs;
  final int arrivalAtUtcMs;
  final String? hubStopName;
  final String? hubStopNameEn;
  final String? hubStopNameBn;
  final int? bufferMinutes;
  final String leg1BusName;
  final String? leg2BusName;
  final int leg1FareMinor;
  final int? leg2FareMinor;
}

class _BookingGraphMeta {
  const _BookingGraphMeta({
    required this.bookingId,
    required this.bookingNumber,
    required this.createdAtUtcMs,
    required this.leg1BookingLegId,
    this.leg2BookingLegId,
    required this.leg1PassengerIdsByGroup,
    required this.leg2PassengerIdsByGroup,
  });

  final String bookingId;
  final String bookingNumber;
  final int createdAtUtcMs;
  final String leg1BookingLegId;
  final String? leg2BookingLegId;
  final Map<int, String> leg1PassengerIdsByGroup;
  final Map<int, String> leg2PassengerIdsByGroup;
}

class _PreGeneratedTicketQr {
  const _PreGeneratedTicketQr({
    required this.ticketId,
    required this.qrToken,
  });

  final String ticketId;
  final GeneratedQrTokenEntity qrToken;
}
