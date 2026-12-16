import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/data/datasources/tickets_local_datasource.dart';
import 'package:jatra_nova/features/tickets/data/repositories/tickets_repository_impl.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/cancellation_policy_calculator.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockQrTokenService extends Mock implements IQrTokenService {}

void main() {
  late Database db;
  late TicketsLocalDataSourceImpl dataSource;
  late _MockQrTokenService qrTokenService;
  late TicketsRepositoryImpl repository;

  const userA = 'user_rahim';
  const userB = 'user_karim';
  const sixHoursMs = CancellationPolicyCalculator.sixHoursMs;
  const twentyFourHoursMs = CancellationPolicyCalculator.twentyFourHoursMs;
  final baseNowUtcMs = DateTime.utc(2026, 12, 20, 8, 0, 0).millisecondsSinceEpoch;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    db = await AppDatabase.instance.database;
    dataSource = TicketsLocalDataSourceImpl(db);
    qrTokenService = _MockQrTokenService();
    repository = TicketsRepositoryImpl(dataSource, qrTokenService);
    when(
      () => qrTokenService.recoverAndVerify(
        ticketId: any(named: 'ticketId'),
        encryptedToken: any(named: 'encryptedToken'),
        keyVersion: any(named: 'keyVersion'),
        expectedTokenHash: any(named: 'expectedTokenHash'),
      ),
    ).thenAnswer(
      (_) async => const Right<Failure, String>(
        'AbCdEfGhIjKlMnOpQrStUvWxYz0123456789_-AbCdE',
      ),
    );
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  Future<String> insertCustomOperator({
    required String id,
    required String policyJson,
  }) async {
    await db.insert(DbTables.busOperators, <String, Object?>{
      BusOperatorsCols.id: id,
      BusOperatorsCols.nameEn: 'Custom Demo $id',
      BusOperatorsCols.nameBn: 'কাস্টম ডেমো $id',
      BusOperatorsCols.logoPath: null,
      BusOperatorsCols.isVerified: 1,
      BusOperatorsCols.allowsExchange: 1,
      BusOperatorsCols.exchangeCutoffMinutes: 120,
      BusOperatorsCols.cancellationPolicyJson: policyJson,
      BusOperatorsCols.createdAt: baseNowUtcMs,
    });
    return id;
  }

  Future<String> insertCustomTrip({
    required String tripId,
    required String operatorId,
    required String routeId,
    required String originStopId,
    required String destinationStopId,
    required int departureAtUtcMs,
    int fareMinor = 100000,
  }) async {
    await db.insert(DbTables.trips, <String, Object?>{
      TripsCols.id: tripId,
      TripsCols.operatorId: operatorId,
      TripsCols.routeId: routeId,
      TripsCols.originStopId: originStopId,
      TripsCols.destinationStopId: destinationStopId,
      TripsCols.busNameEn: 'Coach $tripId',
      TripsCols.busNameBn: 'কোচ $tripId',
      TripsCols.busType: 'ac_business',
      TripsCols.departureAt: departureAtUtcMs,
      TripsCols.arrivalAt: departureAtUtcMs + const Duration(hours: 5).inMilliseconds,
      TripsCols.boardingPointEn: 'Dhaka Counter',
      TripsCols.boardingPointBn: 'ঢাকা কাউন্টার',
      TripsCols.dropOffPointEn: 'Dest Stand',
      TripsCols.dropOffPointBn: 'গন্তব্য স্ট্যান্ড',
      TripsCols.facilitiesJson: '["ac"]',
      TripsCols.fareMinor: fareMinor,
      TripsCols.totalSeats: 4,
      TripsCols.isPopular: 0,
      TripsCols.isActive: 1,
    });
    for (final code in const <String>['A1', 'A2', 'A3', 'A4']) {
      await db.insert(DbTables.tripSeats, <String, Object?>{
        TripSeatsCols.id: '${tripId}_$code',
        TripSeatsCols.tripId: tripId,
        TripSeatsCols.seatNumber: code,
        TripSeatsCols.seatClass: 'standard',
        TripSeatsCols.status: code == 'A4' ? 'blocked' : 'available',
        TripSeatsCols.holdUserId: null,
        TripSeatsCols.holdSessionId: null,
        TripSeatsCols.holdExpiry: null,
        TripSeatsCols.bookingId: null,
      });
    }
    return tripId;
  }

  /// Creates a booking with 1 or 2 passengers and 1 (direct) or 2 (connecting)
  /// legs using explicit timestamps, preserving full schema constraints.
  Future<({String bookingId, List<String> ticketIds, List<String> ticketNumbers})>
  seedPaidBooking({
    required String suffix,
    required String? bookingUserId,
    required List<({String? ownerUserId, String ticketStatus, String legStatus})>
    passengers,
    required int leg1DepartureUtcMs,
    int? leg2DepartureUtcMs,
    String operatorPolicyJson = '{"gte_24h":100,"gte_6h":75,"lt_6h":0}',
    String bookingStatus = 'confirmed',
    int pricePerTicketMinor = 100000,
    bool insertSuccessfulPayment = true,
    int? overridePaidAmountMinor,
    bool insertLegsInReverseOrder = false,
  }) async {
    final opId = await insertCustomOperator(
      id: 'op_$suffix',
      policyJson: operatorPolicyJson,
    );
    final routeRows = await db.query(DbTables.routes, limit: 2);
    final r1 = routeRows[0];
    final leg1TripId = await insertCustomTrip(
      tripId: 'trip1_$suffix',
      operatorId: opId,
      routeId: r1[RoutesCols.id]! as String,
      originStopId: r1[RoutesCols.originStopId]! as String,
      destinationStopId: r1[RoutesCols.destinationStopId]! as String,
      departureAtUtcMs: leg1DepartureUtcMs,
      fareMinor: pricePerTicketMinor,
    );

    final isConnecting = leg2DepartureUtcMs != null;
    String? leg2TripId;
    if (isConnecting) {
      final r2 = routeRows.length > 1 ? routeRows[1] : routeRows[0];
      leg2TripId = await insertCustomTrip(
        tripId: 'trip2_$suffix',
        operatorId: opId,
        routeId: r2[RoutesCols.id]! as String,
        originStopId: r2[RoutesCols.originStopId]! as String,
        destinationStopId: r2[RoutesCols.destinationStopId]! as String,
        departureAtUtcMs: leg2DepartureUtcMs,
        fareMinor: 0,
      );
    }

    final bookingId = 'bkg_$suffix';
    final totalMinor = pricePerTicketMinor * passengers.length;
    await db.insert(DbTables.bookings, <String, Object?>{
      BookingsCols.id: bookingId,
      BookingsCols.bookingNumber: 'BKG-$suffix',
      BookingsCols.userId: bookingUserId,
      BookingsCols.bookingType: isConnecting ? 'connecting' : 'direct',
      BookingsCols.bookingStatus: bookingStatus,
      BookingsCols.paymentStatus: 'paid',
      BookingsCols.totalAmountMinor: totalMinor,
      BookingsCols.createdAt: baseNowUtcMs,
      BookingsCols.updatedAt: baseNowUtcMs,
    });

    if (insertSuccessfulPayment) {
      await db.insert(DbTables.demoPayments, <String, Object?>{
        DemoPaymentsCols.id: 'pay_$suffix',
        DemoPaymentsCols.bookingId: bookingId,
        DemoPaymentsCols.idempotencyKey: 'idem_$suffix',
        DemoPaymentsCols.method: 'mobile_banking',
        DemoPaymentsCols.status: 'success',
        DemoPaymentsCols.amountMinor: overridePaidAmountMinor ?? totalMinor,
        DemoPaymentsCols.createdAt: baseNowUtcMs,
        DemoPaymentsCols.completedAt: baseNowUtcMs,
      });
    }

    final leg1BookingLegId = 'bl1_$suffix';
    final leg2BookingLegId = 'bl2_$suffix';
    Future<void> insertBookingLeg1() async {
      await db.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: leg1BookingLegId,
        BookingLegsCols.bookingId: bookingId,
        BookingLegsCols.tripId: leg1TripId,
        BookingLegsCols.legOrder: 1,
        BookingLegsCols.transferPointEn: isConnecting ? 'Hub' : null,
        BookingLegsCols.transferPointBn: isConnecting ? 'হাব' : null,
        BookingLegsCols.bufferMinutes: isConnecting ? 60 : null,
        BookingLegsCols.demoDelayMinutes: 0,
      });
    }

    Future<void> insertBookingLeg2() async {
      await db.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: leg2BookingLegId,
        BookingLegsCols.bookingId: bookingId,
        BookingLegsCols.tripId: leg2TripId!,
        BookingLegsCols.legOrder: 2,
        BookingLegsCols.transferPointEn: 'Hub',
        BookingLegsCols.transferPointBn: 'হাব',
        BookingLegsCols.bufferMinutes: 60,
        BookingLegsCols.demoDelayMinutes: 0,
      });
    }

    if (isConnecting && insertLegsInReverseOrder) {
      await insertBookingLeg2();
      await insertBookingLeg1();
    } else {
      await insertBookingLeg1();
      if (isConnecting) {
        await insertBookingLeg2();
      }
    }

    final ticketIds = <String>[];
    final ticketNumbers = <String>[];

    for (var i = 0; i < passengers.length; i++) {
      final groupIndex = i + 1;
      final seatCode = 'A$groupIndex';
      final passenger = passengers[i];
      final ticketId = 'tkt_${suffix}_$groupIndex';
      final ticketNumber = 'TKT-$suffix-$groupIndex';
      ticketIds.add(ticketId);
      ticketNumbers.add(ticketNumber);

      await db.insert(DbTables.tickets, <String, Object?>{
        TicketsCols.id: ticketId,
        TicketsCols.ticketNumber: ticketNumber,
        TicketsCols.bookingId: bookingId,
        TicketsCols.passengerGroupIndex: groupIndex,
        TicketsCols.ownerUserId: passenger.ownerUserId,
        TicketsCols.holderName: 'Passenger $groupIndex',
        TicketsCols.holderMobile: '0171100000$groupIndex',
        TicketsCols.holderEmail: null,
        TicketsCols.originalTicketPriceMinor: pricePerTicketMinor,
        TicketsCols.status: passenger.ticketStatus,
        TicketsCols.issuedAt: baseNowUtcMs,
      });

      await db.insert(DbTables.ticketQrTokens, <String, Object?>{
        TicketQrTokensCols.id: 'qr_${suffix}_$groupIndex',
        TicketQrTokensCols.ticketId: ticketId,
        TicketQrTokensCols.tokenHash: 'hash_${suffix}_$groupIndex',
        TicketQrTokensCols.encryptedToken: 'enc_${suffix}_$groupIndex',
        TicketQrTokensCols.keyVersion: 1,
        TicketQrTokensCols.status: passenger.ticketStatus == 'issued'
            ? 'active'
            : 'revoked',
        TicketQrTokensCols.createdAt: baseNowUtcMs,
        TicketQrTokensCols.revokedAt: passenger.ticketStatus == 'issued'
            ? null
            : baseNowUtcMs,
      });

      Future<void> insertLegPassengerAndTicketLeg({
        required int legOrder,
        required String tripId,
        required String bookingLegId,
      }) async {
        final seatId = '${tripId}_$seatCode';
        final bpId = 'bp_${suffix}_l${legOrder}_$groupIndex';
        if (passenger.ticketStatus != 'cancelled') {
          await db.update(
            DbTables.tripSeats,
            <String, Object?>{
              TripSeatsCols.status: 'booked',
              TripSeatsCols.bookingId: bookingId,
            },
            where: '${TripSeatsCols.id} = ?',
            whereArgs: <Object?>[seatId],
          );
        }
        await db.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: bpId,
          BookingPassengersCols.bookingId: bookingId,
          BookingPassengersCols.bookingLegId: bookingLegId,
          BookingPassengersCols.tripId: tripId,
          BookingPassengersCols.savedPassengerId: null,
          BookingPassengersCols.passengerGroupIndex: groupIndex,
          BookingPassengersCols.passengerName: 'Passenger $groupIndex',
          BookingPassengersCols.passengerMobile: '0171100000$groupIndex',
          BookingPassengersCols.passengerEmail: null,
          BookingPassengersCols.seatId: seatId,
          BookingPassengersCols.seatNumberSnapshot: seatCode,
        });
        await db.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: 'tl_${suffix}_l${legOrder}_$groupIndex',
          TicketLegsCols.ticketId: ticketId,
          TicketLegsCols.bookingId: bookingId,
          TicketLegsCols.bookingLegId: bookingLegId,
          TicketLegsCols.legOrder: legOrder,
          TicketLegsCols.bookingPassengerId: bpId,
          TicketLegsCols.passengerGroupIndex: groupIndex,
          TicketLegsCols.boardingStatus: passenger.legStatus,
          TicketLegsCols.validatedAt: passenger.legStatus == 'boarded'
              ? baseNowUtcMs
              : null,
          TicketLegsCols.missedAt: passenger.legStatus == 'missed'
              ? baseNowUtcMs
              : null,
          TicketLegsCols.validatedByDemoContext: null,
        });
      }

      if (isConnecting && insertLegsInReverseOrder) {
        await insertLegPassengerAndTicketLeg(
          legOrder: 2,
          tripId: leg2TripId!,
          bookingLegId: leg2BookingLegId,
        );
        await insertLegPassengerAndTicketLeg(
          legOrder: 1,
          tripId: leg1TripId,
          bookingLegId: leg1BookingLegId,
        );
      } else {
        await insertLegPassengerAndTicketLeg(
          legOrder: 1,
          tripId: leg1TripId,
          bookingLegId: leg1BookingLegId,
        );
        if (isConnecting) {
          await insertLegPassengerAndTicketLeg(
            legOrder: 2,
            tripId: leg2TripId!,
            bookingLegId: leg2BookingLegId,
          );
        }
      }
    }

    return (
      bookingId: bookingId,
      ticketIds: ticketIds,
      ticketNumbers: ticketNumbers,
    );
  }

  group('Cancellation tests — ownership, eligibility & cutoff boundaries', () {
    test('authenticated owner cancels eligible direct ticket with 24h = 100%', () async {
      final seeded = await seedPaidBooking(
        suffix: 'c24',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );

      final result = await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        reason: '  Family emergency  ',
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );

      final cancel = result.getOrElse(() => throw StateError('Expected Right'));
      expect(cancel.ticketNumber, seeded.ticketNumbers.first);
      expect(cancel.ticketStatus, TicketStatus.cancelled);
      expect(cancel.bookingStatus, BookingStatus.cancelled);
      expect(cancel.bookingPaymentStatus, BookingPaymentStatus.paid);
      expect(cancel.refundPercentage, 100);
      expect(cancel.refundAmountMinor, 100000);
      expect(cancel.refundStatus, TicketRefundStatus.refundPendingDemo);
      expect(cancel.reason, 'Family emergency');
      expect(cancel.cancelledLegCount, 1);

      final qrRows = await db.query(
        DbTables.ticketQrTokens,
        where: '${TicketQrTokensCols.ticketId} = ?',
        whereArgs: <Object?>[seeded.ticketIds.first],
      );
      expect(qrRows.single[TicketQrTokensCols.status], 'revoked');
      expect(qrRows.single[TicketQrTokensCols.revokedAt], baseNowUtcMs);

      final seatRows = await db.query(
        DbTables.tripSeats,
        where: '${TripSeatsCols.id} = ?',
        whereArgs: <Object?>['trip1_c24_A1'],
      );
      expect(seatRows.single[TripSeatsCols.status], 'available');
      expect(seatRows.single[TripSeatsCols.bookingId], isNull);

      final notifs = await db.query(
        DbTables.notifications,
        where: '${NotificationsCols.userId} = ?',
        whereArgs: <Object?>[userA],
      );
      expect(notifs.length, 1);
      expect(notifs.single[NotificationsCols.category], 'cancellation');
    });

    test('just under 24h -> 75%, exactly 6h -> 75%, just under 6h -> 0% no_refund_applicable', () async {
      final sUnder24 = await seedPaidBooking(
        suffix: 'u24',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs - 1,
      );
      final r1 = (await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: sUnder24.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(r1.refundPercentage, 75);
      expect(r1.refundAmountMinor, 75000);
      expect(r1.refundStatus, TicketRefundStatus.refundPendingDemo);

      final sExact6 = await seedPaidBooking(
        suffix: 'e6',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + sixHoursMs,
      );
      final r2 = (await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: sExact6.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(r2.refundPercentage, 75);
      expect(r2.refundAmountMinor, 75000);
      expect(r2.refundStatus, TicketRefundStatus.refundPendingDemo);

      final sUnder6 = await seedPaidBooking(
        suffix: 'u6',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + sixHoursMs - 1,
      );
      final r3 = (await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: sUnder6.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(r3.refundPercentage, 0);
      expect(r3.refundAmountMinor, 0);
      expect(r3.refundStatus, TicketRefundStatus.noRefundApplicable);
      expect(r3.bookingPaymentStatus, BookingPaymentStatus.paid);
    });

    test('departure reached is rejected without mutating DB', () async {
      final seeded = await seedPaidBooking(
        suffix: 'dep0',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs,
      );

      final preview = (await repository.loadAuthenticatedCancellationPreview(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(preview.isEligible, isFalse);
      expect(
        preview.ineligibilityReason,
        CancellationIneligibilityReason.departurePassed,
      );

      final cancelRes = await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        cancelRes.fold((Failure f) => f.type, (_) => null),
        FailureType.notEligible,
      );
    });

    test('foreign user gets neutral notFound and guest tickets cannot use authenticated cancellation', () async {
      final ownedByA = await seedPaidBooking(
        suffix: 'own_a',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );
      final guestTicket = await seedPaidBooking(
        suffix: 'guest_only',
        bookingUserId: null,
        passengers: const [
          (ownerUserId: null, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );

      final foreignPreview = await repository
          .loadAuthenticatedCancellationPreview(
            authenticatedUserId: userB,
            ticketNumber: ownedByA.ticketNumbers.first,
            nowUtcMs: baseNowUtcMs,
          );
      final missingPreview = await repository
          .loadAuthenticatedCancellationPreview(
            authenticatedUserId: userB,
            ticketNumber: 'TKT-DOES-NOT-EXIST',
            nowUtcMs: baseNowUtcMs,
          );
      expect(
        foreignPreview.fold((Failure f) => (f.type, f.code), (_) => null),
        missingPreview.fold((Failure f) => (f.type, f.code), (_) => null),
      );
      expect(
        foreignPreview.fold((Failure f) => f.type, (_) => null),
        FailureType.notFound,
      );

      final guestCancelByEmpty = await repository.cancelAuthenticatedTicket(
        authenticatedUserId: '',
        ticketNumber: guestTicket.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        guestCancelByEmpty.fold((Failure f) => f.type, (_) => null),
        FailureType.unauthorized,
      );

      final guestTicketCancelByUser = await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: guestTicket.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        guestTicketCancelByUser.fold((Failure f) => f.type, (_) => null),
        FailureType.notFound,
      );
    });

    test('rejects already cancelled, existing cancellation row, pending/approved flex, and used/expired/invalidated/revoked tickets', () async {
      final sDup = await seedPaidBooking(
        suffix: 'dup',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );
      await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: sDup.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      final secondAttempt = await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: sDup.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        secondAttempt.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'ticket_already_cancelled'),
      );

      // Existing cancellation row even if ticket row somehow stayed issued:
      final sOrphanCancel = await seedPaidBooking(
        suffix: 'has_row',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );
      await db.insert(DbTables.ticketCancellations, <String, Object?>{
        TicketCancellationsCols.id: 'tc_orphan',
        TicketCancellationsCols.bookingId: sOrphanCancel.bookingId,
        TicketCancellationsCols.ticketId: sOrphanCancel.ticketIds.first,
        TicketCancellationsCols.cancelledByUserId: userA,
        TicketCancellationsCols.reason: null,
        TicketCancellationsCols.refundPercentage: 100,
        TicketCancellationsCols.refundAmountMinor: 100000,
        TicketCancellationsCols.refundStatus: 'refund_pending_demo',
        TicketCancellationsCols.cancelledAt: baseNowUtcMs,
      });
      final orphanAttempt = await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: sOrphanCancel.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        orphanAttempt.fold((Failure f) => f.type, (_) => null),
        FailureType.conflict,
      );

      // Pending and approved Ticket Flex requests block cancellation (D4):
      for (final flexStatus in const <String>['pending', 'approved']) {
        final sFlex = await seedPaidBooking(
          suffix: 'flex_$flexStatus',
          bookingUserId: userA,
          passengers: const [
            (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
          ],
          leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
        );
        await db.insert(DbTables.ticketExchangeRequests, <String, Object?>{
          TicketExchangeRequestsCols.id: 'ter_$flexStatus',
          TicketExchangeRequestsCols.ticketId: sFlex.ticketIds.first,
          TicketExchangeRequestsCols.senderUserId: userA,
          TicketExchangeRequestsCols.receiverUserId: userB,
          TicketExchangeRequestsCols.receiverNameSnapshot: 'Karim',
          TicketExchangeRequestsCols.receiverMobileSnapshot: '+8801722222222',
          TicketExchangeRequestsCols.optionalMessage: null,
          TicketExchangeRequestsCols.status: flexStatus,
          TicketExchangeRequestsCols.createdAt: baseNowUtcMs,
          TicketExchangeRequestsCols.updatedAt: baseNowUtcMs,
        });

        final preview = (await repository.loadAuthenticatedCancellationPreview(
          authenticatedUserId: userA,
          ticketNumber: sFlex.ticketNumbers.first,
          nowUtcMs: baseNowUtcMs,
        )).getOrElse(() => throw StateError('Expected Right'));
        expect(preview.isEligible, isFalse);
        expect(
          preview.ineligibilityReason,
          CancellationIneligibilityReason.activeTicketFlexRequest,
        );

        final res = await repository.cancelAuthenticatedTicket(
          authenticatedUserId: userA,
          ticketNumber: sFlex.ticketNumbers.first,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs,
        );
        expect(
          res.fold((Failure f) => (f.type, f.code), (_) => null),
          (FailureType.conflict, 'active_ticket_flex_exists'),
        );
      }

      // Used, partially_used, expired, invalidated, revoked_exchanged rejected:
      for (final st in const <(String, String)>[
        ('used', 'boarded'),
        ('partially_used', 'boarded'),
        ('expired', 'missed'),
        ('invalidated', 'invalidated'),
        ('revoked_exchanged', 'invalidated'),
      ]) {
        final seeded = await seedPaidBooking(
          suffix: 'st_${st.$1}',
          bookingUserId: userA,
          passengers: [
            (ownerUserId: userA, ticketStatus: st.$1, legStatus: st.$2),
          ],
          leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
        );
        final res = await repository.cancelAuthenticatedTicket(
          authenticatedUserId: userA,
          ticketNumber: seeded.ticketNumbers.first,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs,
        );
        expect(
          res.fold((Failure f) => f.type, (_) => null),
          FailureType.notEligible,
          reason: 'Status ${st.$1} should be rejected',
        );
      }
    });

    test('transferred replacement ticket (D7B) is detected in TicketDetailsEntity and blocked from normal cancellation', () async {
      final seeded = await seedPaidBooking(
        suffix: 'rep_src',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'revoked_exchanged', legStatus: 'invalidated'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );

      // Insert replacement issued ticket for User B in the same booking & group_index.
      const newTicketId = 'tkt_replacement_b';
      const newTicketNumber = 'TKT-REPL-B1';
      await db.insert(DbTables.tickets, <String, Object?>{
        TicketsCols.id: newTicketId,
        TicketsCols.ticketNumber: newTicketNumber,
        TicketsCols.bookingId: seeded.bookingId,
        TicketsCols.passengerGroupIndex: 1,
        TicketsCols.ownerUserId: userB,
        TicketsCols.holderName: 'Karim',
        TicketsCols.holderMobile: '+8801722222222',
        TicketsCols.holderEmail: null,
        TicketsCols.originalTicketPriceMinor: 100000,
        TicketsCols.status: 'issued',
        TicketsCols.issuedAt: baseNowUtcMs,
      });
      final bpRows = await db.query(
        DbTables.bookingPassengers,
        where: '${BookingPassengersCols.bookingId} = ?',
        whereArgs: <Object?>[seeded.bookingId],
      );
      await db.insert(DbTables.ticketLegs, <String, Object?>{
        TicketLegsCols.id: 'tl_repl_b',
        TicketLegsCols.ticketId: newTicketId,
        TicketLegsCols.bookingId: seeded.bookingId,
        TicketLegsCols.bookingLegId: bpRows.first[BookingPassengersCols.bookingLegId]!,
        TicketLegsCols.legOrder: 1,
        TicketLegsCols.bookingPassengerId: bpRows.first[BookingPassengersCols.id]!,
        TicketLegsCols.passengerGroupIndex: 1,
        TicketLegsCols.boardingStatus: 'pending',
        TicketLegsCols.validatedAt: null,
        TicketLegsCols.missedAt: null,
        TicketLegsCols.validatedByDemoContext: null,
      });
      await db.insert(DbTables.ticketQrTokens, <String, Object?>{
        TicketQrTokensCols.id: 'qr_repl_b',
        TicketQrTokensCols.ticketId: newTicketId,
        TicketQrTokensCols.tokenHash: 'hash_repl_b',
        TicketQrTokensCols.encryptedToken: 'enc_repl_b',
        TicketQrTokensCols.keyVersion: 1,
        TicketQrTokensCols.status: 'active',
        TicketQrTokensCols.createdAt: baseNowUtcMs,
        TicketQrTokensCols.revokedAt: null,
      });
      await db.insert(DbTables.ticketExchangeRequests, <String, Object?>{
        TicketExchangeRequestsCols.id: 'ter_done',
        TicketExchangeRequestsCols.ticketId: seeded.ticketIds.first,
        TicketExchangeRequestsCols.senderUserId: userA,
        TicketExchangeRequestsCols.receiverUserId: userB,
        TicketExchangeRequestsCols.receiverNameSnapshot: 'Karim',
        TicketExchangeRequestsCols.receiverMobileSnapshot: '+8801722222222',
        TicketExchangeRequestsCols.optionalMessage: null,
        TicketExchangeRequestsCols.status: 'completed',
        TicketExchangeRequestsCols.createdAt: baseNowUtcMs,
        TicketExchangeRequestsCols.updatedAt: baseNowUtcMs,
      });
      await db.insert(DbTables.ticketExchangeHistory, <String, Object?>{
        TicketExchangeHistoryCols.id: 'teh_done',
        TicketExchangeHistoryCols.requestId: 'ter_done',
        TicketExchangeHistoryCols.oldTicketId: seeded.ticketIds.first,
        TicketExchangeHistoryCols.newTicketId: newTicketId,
        TicketExchangeHistoryCols.previousOwnerId: userA,
        TicketExchangeHistoryCols.newOwnerId: userB,
        TicketExchangeHistoryCols.completedAt: baseNowUtcMs,
      });

      final detailsRes = await repository.loadAuthenticatedTicketDetails(
        authenticatedUserId: userB,
        ticketNumber: newTicketNumber,
        languageCode: 'en',
      );
      final details = detailsRes
          .getOrElse(() => throw StateError('Expected Right'))
          .details!;
      expect(details.isTransferredReplacementTicket, isTrue);
      expect(details.hasActiveQr, isTrue);
      expect(details.ticketFlexStatus, TicketFlexStatus.none);

      final preview = (await repository.loadAuthenticatedCancellationPreview(
        authenticatedUserId: userB,
        ticketNumber: newTicketNumber,
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(preview.isEligible, isFalse);
      expect(
        preview.ineligibilityReason,
        CancellationIneligibilityReason.transferredReplacementTicket,
      );

      final cancelRes = await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userB,
        ticketNumber: newTicketNumber,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        cancelRes.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'transferred_ticket_non_cancellable'),
      );
    });

    test('invalid policy JSON fails safely without mutating DB', () async {
      final seeded = await seedPaidBooking(
        suffix: 'bad_pol',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
        operatorPolicyJson: '{"gte_24h":90,"gte_6h":70,"lt_6h":0}',
      );

      final res = await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(
        res.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'invalid_cancellation_policy'),
      );
    });
  });

  group('Connecting journeys, Leg 1 ordering, seat release & rollback', () {
    test('resolves Leg 1 by leg_order regardless of insert order and releases only target passenger seats across both legs', () async {
      // Leg 1 is 10h away (75%), Leg 2 is 28h away; inserted in reverse order (Leg 2 first).
      // 2 passengers share the booking: cancelling Passenger 1 leaves Passenger 2 active.
      final seeded = await seedPaidBooking(
        suffix: 'conn_rev',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + const Duration(hours: 10).inMilliseconds,
        leg2DepartureUtcMs: baseNowUtcMs + const Duration(hours: 28).inMilliseconds,
        insertLegsInReverseOrder: true,
      );

      final cancelRes = (await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers[0],
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));

      expect(cancelRes.refundPercentage, 75);
      expect(cancelRes.refundAmountMinor, 75000);
      expect(cancelRes.cancelledLegCount, 2);
      expect(cancelRes.bookingStatus, BookingStatus.partiallyCancelled);
      expect(cancelRes.bookingPaymentStatus, BookingPaymentStatus.paid);

      // Cancelled ticket's legs & QR are updated; sibling ticket & QR stay active.
      final t1Legs = await db.query(
        DbTables.ticketLegs,
        where: '${TicketLegsCols.ticketId} = ?',
        whereArgs: <Object?>[seeded.ticketIds[0]],
      );
      expect(t1Legs.every((r) => r[TicketLegsCols.boardingStatus] == 'cancelled'), isTrue);

      final t2Legs = await db.query(
        DbTables.ticketLegs,
        where: '${TicketLegsCols.ticketId} = ?',
        whereArgs: <Object?>[seeded.ticketIds[1]],
      );
      expect(t2Legs.every((r) => r[TicketLegsCols.boardingStatus] == 'pending'), isTrue);

      final t2Qr = await db.query(
        DbTables.ticketQrTokens,
        where: '${TicketQrTokensCols.ticketId} = ?',
        whereArgs: <Object?>[seeded.ticketIds[1]],
      );
      expect(t2Qr.single[TicketQrTokensCols.status], 'active');

      // Passenger 1's A1 seats on BOTH trips are released; Passenger 2's A2 remain booked;
      // unrelated A3 stays available and A4 stays blocked.
      for (final tripId in const <String>['trip1_conn_rev', 'trip2_conn_rev']) {
        final seats = await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.tripId} = ?',
          whereArgs: <Object?>[tripId],
          orderBy: '${TripSeatsCols.seatNumber} ASC',
        );
        final byCode = <String, Map<String, Object?>>{
          for (final s in seats) s[TripSeatsCols.seatNumber]! as String: s,
        };
        expect(byCode['A1']![TripSeatsCols.status], 'available');
        expect(byCode['A1']![TripSeatsCols.bookingId], isNull);
        expect(byCode['A2']![TripSeatsCols.status], 'booked');
        expect(byCode['A2']![TripSeatsCols.bookingId], seeded.bookingId);
        expect(byCode['A3']![TripSeatsCols.status], 'available');
        expect(byCode['A4']![TripSeatsCols.status], 'blocked');
      }

      // Sibling ticket still loads active E-Ticket QR and MyTickets Upcoming!
      final siblingETicket = (await repository.loadETicket(
        ticketNumber: seeded.ticketNumbers[1],
        authenticatedUserId: userA,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right')).ticket!;
      expect(siblingETicket.qrState, ETicketQrState.valid);

      final myUpcoming = (await repository.loadAuthenticatedTickets(
        authenticatedUserId: userA,
        filter: MyTicketsFilter.upcoming,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(myUpcoming.tickets.map((t) => t.ticketNumber), [seeded.ticketNumbers[1]]);
    });

    test('injected failure before notification rolls back all cancellation mutations', () async {
      final seeded = await seedPaidBooking(
        suffix: 'rb_cancel',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );

      final hookDataSource = TicketsLocalDataSourceImpl.withTestHooks(
        db,
        onBeforeCancellationNotification: (_) async {
          throw StateError('Simulated cancellation notification failure');
        },
      );
      final hookRepo = TicketsRepositoryImpl(hookDataSource, qrTokenService);

      final res = await hookRepo.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      expect(res.isLeft(), isTrue);

      final ticketRow = (await db.query(
        DbTables.tickets,
        where: '${TicketsCols.id} = ?',
        whereArgs: <Object?>[seeded.ticketIds.first],
      )).single;
      expect(ticketRow[TicketsCols.status], 'issued');

      final cancelRows = await db.query(
        DbTables.ticketCancellations,
        where: '${TicketCancellationsCols.ticketId} = ?',
        whereArgs: <Object?>[seeded.ticketIds.first],
      );
      expect(cancelRows, isEmpty);

      final qrRow = (await db.query(
        DbTables.ticketQrTokens,
        where: '${TicketQrTokensCols.ticketId} = ?',
        whereArgs: <Object?>[seeded.ticketIds.first],
      )).single;
      expect(qrRow[TicketQrTokensCols.status], 'active');

      final seatRow = (await db.query(
        DbTables.tripSeats,
        where: '${TripSeatsCols.id} = ?',
        whereArgs: <Object?>['trip1_rb_cancel_A1'],
      )).single;
      expect(seatRow[TripSeatsCols.status], 'booked');

      final bookingRow = (await db.query(
        DbTables.bookings,
        where: '${BookingsCols.id} = ?',
        whereArgs: <Object?>[seeded.bookingId],
      )).single;
      expect(bookingRow[BookingsCols.bookingStatus], 'confirmed');
      expect(bookingRow[BookingsCols.paymentStatus], 'paid');
    });
  });

  group('Demo refund completion & aggregate integer-poisha invariant', () {
    test('completes pending refund, updates aggregate payment status across multi-seat tiers, and blocks duplicate completion', () async {
      // 2 tickets @ 100000 each -> totalPaidMinor = 200000.
      final seeded = await seedPaidBooking(
        suffix: 'ref_multi',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );

      // Cancel Ticket 1 at >=24h (100% -> 100000) and Ticket 2 after advancing clock to 10h (75% -> 75000).
      await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers[0],
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers[1],
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + const Duration(hours: 14).inMilliseconds,
      );

      // Both still pending -> booking.payment_status stays 'paid'!
      var bookingRow = (await db.query(
        DbTables.bookings,
        where: '${BookingsCols.id} = ?',
        whereArgs: <Object?>[seeded.bookingId],
      )).single;
      expect(bookingRow[BookingsCols.paymentStatus], 'paid');

      // Complete Ticket 1 refund (100000 < 200000) -> partiallyRefundedDemo.
      final comp1 = (await repository.completeAuthenticatedDemoRefund(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers[0],
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(comp1.refundStatus, TicketRefundStatus.refundCompletedDemo);
      expect(comp1.bookingPaymentStatus, BookingPaymentStatus.partiallyRefundedDemo);
      expect(comp1.bookingCompletedRefundMinor, 100000);
      expect(comp1.bookingOriginalPaidMinor, 200000);

      // Repeating Ticket 1 fails with conflict.
      final comp1Again = await repository.completeAuthenticatedDemoRefund(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers[0],
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 2000,
      );
      expect(
        comp1Again.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'refund_already_completed'),
      );

      // Complete Ticket 2 refund (75000). Aggregate 175000 < 200000 -> MUST stay partiallyRefundedDemo, NOT refundedDemo!
      final comp2 = (await repository.completeAuthenticatedDemoRefund(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers[1],
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 3000,
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(comp2.bookingPaymentStatus, BookingPaymentStatus.partiallyRefundedDemo);
      expect(comp2.bookingCompletedRefundMinor, 175000);
      expect(comp2.bookingOriginalPaidMinor, 200000);

      bookingRow = (await db.query(
        DbTables.bookings,
        where: '${BookingsCols.id} = ?',
        whereArgs: <Object?>[seeded.bookingId],
      )).single;
      expect(bookingRow[BookingsCols.paymentStatus], 'partially_refunded_demo');
    });

    test('single 100% ticket completion equals originalPaidMinor -> refunded_demo and emits 1 notification', () async {
      final seeded = await seedPaidBooking(
        suffix: 'ref_full',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );
      await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );

      final comp = (await repository.completeAuthenticatedDemoRefund(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'bn',
        nowUtcMs: baseNowUtcMs + 5000,
      )).getOrElse(() => throw StateError('Expected Right'));

      expect(comp.bookingPaymentStatus, BookingPaymentStatus.refundedDemo);
      expect(comp.bookingCompletedRefundMinor, 100000);
      expect(comp.bookingOriginalPaidMinor, 100000);

      final notifs = await db.query(
        DbTables.notifications,
        where: '${NotificationsCols.userId} = ?',
        whereArgs: <Object?>[userA],
      );
      // 1 from cancellation + 1 from refund completion.
      expect(notifs.length, 2);
    });

    test('zero-refund (no_refund_applicable) and foreign owner cannot complete refund', () async {
      final seeded = await seedPaidBooking(
        suffix: 'ref_zero',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + sixHoursMs - 1000,
      );
      await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );

      final zeroRes = await repository.completeAuthenticatedDemoRefund(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
      expect(
        zeroRes.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'refund_not_applicable'),
      );

      final foreignRes = await repository.completeAuthenticatedDemoRefund(
        authenticatedUserId: userB,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
      expect(
        foreignRes.fold((Failure f) => f.type, (_) => null),
        FailureType.notFound,
      );
    });

    test('enforces over-refund invariant when payment total is lower than cancellation sum', () async {
      final seeded = await seedPaidBooking(
        suffix: 'over_ref',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );
      await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );

      // Simulate corrupted payment row < refund_amount_minor.
      await db.update(
        DbTables.demoPayments,
        <String, Object?>{DemoPaymentsCols.amountMinor: 50000},
        where: '${DemoPaymentsCols.bookingId} = ?',
        whereArgs: <Object?>[seeded.bookingId],
      );
      await db.update(
        DbTables.bookings,
        <String, Object?>{BookingsCols.totalAmountMinor: 50000},
        where: '${BookingsCols.id} = ?',
        whereArgs: <Object?>[seeded.bookingId],
      );

      final res = await repository.completeAuthenticatedDemoRefund(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
      expect(
        res.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'completed_refund_exceeds_paid'),
      );
    });

    test('concurrent double completion executes only once and emits only one refund notification', () async {
      final seeded = await seedPaidBooking(
        suffix: 'dbl_tap',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );
      await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );

      final results = await Future.wait<Either<Failure, DemoRefundCompletionResultEntity>>(
        <Future<Either<Failure, DemoRefundCompletionResultEntity>>>[
          repository.completeAuthenticatedDemoRefund(
            authenticatedUserId: userA,
            ticketNumber: seeded.ticketNumbers.first,
            languageCode: 'en',
            nowUtcMs: baseNowUtcMs + 1000,
          ),
          repository.completeAuthenticatedDemoRefund(
            authenticatedUserId: userA,
            ticketNumber: seeded.ticketNumbers.first,
            languageCode: 'en',
            nowUtcMs: baseNowUtcMs + 1001,
          ),
        ],
      );

      final successes = results.where((r) => r.isRight()).toList();
      final failures = results.where((r) => r.isLeft()).toList();
      expect(successes.length, 1);
      expect(failures.length, 1);
      expect(
        failures.single.fold((Failure f) => f.type, (_) => null),
        FailureType.conflict,
      );

      final notifs = await db.query(
        DbTables.notifications,
        where: '${NotificationsCols.userId} = ?',
        whereArgs: <Object?>[userA],
      );
      // Exactly 1 cancellation + 1 refund completion notification.
      expect(notifs.length, 2);
    });

    test('notification failure rolls back refund completion and booking payment status', () async {
      final seeded = await seedPaidBooking(
        suffix: 'rb_ref',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );
      await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );

      final hookDataSource = TicketsLocalDataSourceImpl.withTestHooks(
        db,
        onBeforeRefundNotification: (_) async {
          throw StateError('Simulated refund notification failure');
        },
      );
      final hookRepo = TicketsRepositoryImpl(hookDataSource, qrTokenService);

      final res = await hookRepo.completeAuthenticatedDemoRefund(
        authenticatedUserId: userA,
        ticketNumber: seeded.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );
      expect(res.isLeft(), isTrue);

      final cancelRow = (await db.query(
        DbTables.ticketCancellations,
        where: '${TicketCancellationsCols.ticketId} = ?',
        whereArgs: <Object?>[seeded.ticketIds.first],
      )).single;
      expect(
        cancelRow[TicketCancellationsCols.refundStatus],
        'refund_pending_demo',
      );

      final bookingRow = (await db.query(
        DbTables.bookings,
        where: '${BookingsCols.id} = ?',
        whereArgs: <Object?>[seeded.bookingId],
      )).single;
      expect(bookingRow[BookingsCols.paymentStatus], 'paid');
    });

    test(
      'rejects payment amount mismatch against booking total on both cancel and demo refund completion',
      () async {
        final seeded = await seedPaidBooking(
          suffix: 'pay_mismatch',
          bookingUserId: userA,
          passengers: const [
            (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
          ],
          leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
        );
        await db.update(
          DbTables.demoPayments,
          <String, Object?>{DemoPaymentsCols.amountMinor: 50000},
          where: '${DemoPaymentsCols.bookingId} = ?',
          whereArgs: <Object?>[seeded.bookingId],
        );

        final cancelRes = await repository.cancelAuthenticatedTicket(
          authenticatedUserId: userA,
          ticketNumber: seeded.ticketNumbers.first,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs,
        );
        expect(
          cancelRes.fold((Failure f) => (f.type, f.code), (_) => null),
          (FailureType.conflict, 'payment_amount_mismatch'),
        );

        // Restore valid payment for cancellation, then induce mismatch before refund completion.
        await db.update(
          DbTables.demoPayments,
          <String, Object?>{DemoPaymentsCols.amountMinor: 100000},
          where: '${DemoPaymentsCols.bookingId} = ?',
          whereArgs: <Object?>[seeded.bookingId],
        );
        final validCancel = await repository.cancelAuthenticatedTicket(
          authenticatedUserId: userA,
          ticketNumber: seeded.ticketNumbers.first,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs,
        );
        expect(validCancel.isRight(), isTrue);

        await db.update(
          DbTables.demoPayments,
          <String, Object?>{DemoPaymentsCols.amountMinor: 50000},
          where: '${DemoPaymentsCols.bookingId} = ?',
          whereArgs: <Object?>[seeded.bookingId],
        );
        final refundRes = await repository.completeAuthenticatedDemoRefund(
          authenticatedUserId: userA,
          ticketNumber: seeded.ticketNumbers.first,
          languageCode: 'en',
          nowUtcMs: baseNowUtcMs + 1000,
        );
        expect(
          refundRes.fold((Failure f) => (f.type, f.code), (_) => null),
          (FailureType.conflict, 'payment_amount_mismatch'),
        );

        final cancelRow = (await db.query(
          DbTables.ticketCancellations,
          where: '${TicketCancellationsCols.ticketId} = ?',
          whereArgs: <Object?>[seeded.ticketIds.first],
        )).single;
        expect(
          cancelRow[TicketCancellationsCols.refundStatus],
          'refund_pending_demo',
        );
      },
    );
  });

  group('Regression isolation — TicketDetails, BookingHistory & Guest lookup', () {
    test('cancelled ticket reflects in TicketDetails, BookingHistory, and blocks Guest E-Ticket QR while leaving separate guest lookup intact', () async {
      final owned = await seedPaidBooking(
        suffix: 'reg_a',
        bookingUserId: userA,
        passengers: const [
          (ownerUserId: userA, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );
      final guest = await seedPaidBooking(
        suffix: 'reg_g',
        bookingUserId: null,
        passengers: const [
          (ownerUserId: null, ticketStatus: 'issued', legStatus: 'pending'),
        ],
        leg1DepartureUtcMs: baseNowUtcMs + twentyFourHoursMs,
      );

      await repository.cancelAuthenticatedTicket(
        authenticatedUserId: userA,
        ticketNumber: owned.ticketNumbers.first,
        reason: 'Work travel',
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      );
      await repository.completeAuthenticatedDemoRefund(
        authenticatedUserId: userA,
        ticketNumber: owned.ticketNumbers.first,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs + 1000,
      );

      final details = (await repository.loadAuthenticatedTicketDetails(
        authenticatedUserId: userA,
        ticketNumber: owned.ticketNumbers.first,
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right')).details!;
      expect(details.ticketStatus, TicketStatus.cancelled);
      expect(details.bookingStatus, BookingStatus.cancelled);
      expect(details.bookingPaymentStatus, BookingPaymentStatus.refundedDemo);
      expect(details.hasActiveQr, isFalse);
      expect(details.isTransferredReplacementTicket, isFalse);
      expect(
        details.cancellationSummary?.refundStatus,
        TicketRefundStatus.refundCompletedDemo,
      );

      final history = (await repository.loadAuthenticatedBookingHistory(
        authenticatedUserId: userA,
        filter: BookingHistoryFilter.cancelled,
        languageCode: 'en',
        nowUtcMs: baseNowUtcMs,
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(history.entries.length, 1);
      expect(
        history.entries.single.bookingPaymentStatus,
        BookingPaymentStatus.refundedDemo,
      );

      final guestLookup = (await repository.lookupGuestTicket(
        ticketNumber: guest.ticketNumbers.first,
        mobileNumber: '01711000001',
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right'));
      expect(guestLookup.ticket?.hasActiveQrToken, isTrue);
    });
  });
}
