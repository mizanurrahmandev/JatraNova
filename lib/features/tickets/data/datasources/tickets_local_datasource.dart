import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/data/models/booking_history_model.dart';
import 'package:jatra_nova/features/tickets/data/models/guest_ticket_model.dart';
import 'package:jatra_nova/features/tickets/data/models/my_ticket_model.dart';
import 'package:jatra_nova/features/tickets/data/models/ticket_details_model.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/aggregate_refund_status_calculator.dart';
import 'package:jatra_nova/features/tickets/domain/services/cancellation_policy_calculator.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Typed data-layer exception wrapping a domain [Failure] so SQLite
/// transactions roll back cleanly while preserving failure semantics.
class TicketsLocalException implements Exception {
  const TicketsLocalException(this.failure);

  final Failure failure;
}

/// Internal data-layer outcome of loading an issued E-Ticket + active QR row.
class ETicketDataRecord {
  const ETicketDataRecord.found({
    required String ticketId,
    required GuestTicketModel ticket,
    required bool isOwnerAuthenticated,
    String? activeQrTokenHash,
    String? activeEncryptedQrToken,
    int? activeQrKeyVersion,
  }) : _ticketId = ticketId,
       _ticket = ticket,
       _isOwnerAuthenticated = isOwnerAuthenticated,
       _activeQrTokenHash = activeQrTokenHash,
       _activeEncryptedQrToken = activeEncryptedQrToken,
       _activeQrKeyVersion = activeQrKeyVersion,
       isRevokedExchanged = false,
       isAccessDenied = false;

  const ETicketDataRecord.revokedExchanged()
    : _ticketId = null,
      _ticket = null,
      _isOwnerAuthenticated = false,
      _activeQrTokenHash = null,
      _activeEncryptedQrToken = null,
      _activeQrKeyVersion = null,
      isRevokedExchanged = true,
      isAccessDenied = false;

  const ETicketDataRecord.accessDenied()
    : _ticketId = null,
      _ticket = null,
      _isOwnerAuthenticated = false,
      _activeQrTokenHash = null,
      _activeEncryptedQrToken = null,
      _activeQrKeyVersion = null,
      isRevokedExchanged = false,
      isAccessDenied = true;

  final String? _ticketId;
  final GuestTicketModel? _ticket;
  final bool _isOwnerAuthenticated;
  final String? _activeQrTokenHash;
  final String? _activeEncryptedQrToken;
  final int? _activeQrKeyVersion;
  final bool isRevokedExchanged;
  final bool isAccessDenied;

  String? get ticketId => _ticketId;
  GuestTicketModel? get ticket => _ticket;
  bool get isOwnerAuthenticated => _isOwnerAuthenticated;
  String? get activeQrTokenHash => _activeQrTokenHash;
  String? get activeEncryptedQrToken => _activeEncryptedQrToken;
  int? get activeQrKeyVersion => _activeQrKeyVersion;

  @override
  String toString() =>
      'ETicketDataRecord(hasTicket: ${_ticket != null}, isRevoked: $isRevokedExchanged, isDenied: $isAccessDenied, qr: [REDACTED])';
}

/// Internal data-layer outcome of a guest ticket lookup.
class GuestTicketLookupRecord {
  const GuestTicketLookupRecord.found(this.ticket) : isRevokedExchanged = false;

  const GuestTicketLookupRecord.revokedExchanged()
    : ticket = null,
      isRevokedExchanged = true;

  final GuestTicketModel? ticket;
  final bool isRevokedExchanged;
}

/// Internal data-layer outcome of loading full Ticket Details.
class TicketDetailsDataRecord {
  const TicketDetailsDataRecord.found(this.details) : isRevokedExchanged = false;

  const TicketDetailsDataRecord.revokedExchanged()
    : details = null,
      isRevokedExchanged = true;

  final TicketDetailsModel? details;
  final bool isRevokedExchanged;
}

abstract class ITicketsLocalDataSource {
  /// Queries SQLite for a single ticket matching **both** [ticketNumber] and
  /// canonical [normalizedMobile] on the same `tickets` row.
  Future<GuestTicketLookupRecord?> lookupTicketByNumberAndMobile({
    required String ticketNumber,
    required String normalizedMobile,
    required String languageCode,
  });

  /// Loads all tickets owned by [authenticatedUserId] (`owner_user_id = ?`)
  /// together with their ordered journey legs without N+1 queries.
  ///
  /// Never includes guest tickets (`owner_user_id IS NULL`), another user's
  /// tickets, raw QR tokens, encrypted blobs, or `token_hash`.
  Future<List<MyTicketModel>> loadTicketsForOwner({
    required String authenticatedUserId,
    required String languageCode,
  });

  /// Loads Ticket Details for a single ticket owned by [authenticatedUserId]
  /// (`t.ticket_number = ? AND t.owner_user_id = ?`).
  Future<TicketDetailsDataRecord?> loadAuthenticatedTicketDetails({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
  });

  /// Loads Ticket Details for a single ticket matching both [ticketNumber] and
  /// canonical [normalizedMobile] (`t.ticket_number = ? AND t.holder_mobile = ?`).
  Future<TicketDetailsDataRecord?> loadGuestTicketDetails({
    required String ticketNumber,
    required String normalizedMobile,
    required String languageCode,
  });

  /// Loads aggregated booking history rows strictly owned by
  /// [authenticatedUserId] (`bookings.user_id = ?` or owning at least one
  /// ticket inside a non-guest booking) without N+1 queries or PII leaks.
  Future<List<BookingHistoryModel>> loadBookingHistoryForUser({
    required String authenticatedUserId,
    required String languageCode,
  });

  /// Loads an authoritative ticket record and active QR row for [ticketNumber]
  /// while enforcing authenticated ownership (`owner_user_id`) or canonical
  /// guest mobile matching (`holder_mobile`).
  Future<ETicketDataRecord?> loadETicketRecord({
    required String ticketNumber,
    String? authenticatedUserId,
    String? normalizedGuestMobile,
    required String languageCode,
  });

  /// Loads cancellation eligibility and policy preview for a ticket owned by
  /// [authenticatedUserId].
  Future<CancellationPreviewEntity> loadAuthenticatedCancellationPreview({
    required String authenticatedUserId,
    required String ticketNumber,
    required int nowUtcMs,
  });

  /// Atomically cancels a single passenger Master E-Ticket owned by
  /// [authenticatedUserId] inside one SQLite transaction.
  Future<CancelTicketResultEntity> cancelAuthenticatedTicket({
    required String authenticatedUserId,
    required String ticketNumber,
    String? reason,
    required String languageCode,
    required int nowUtcMs,
  });

  /// Atomically completes a pending demo refund owned by [authenticatedUserId]
  /// (`refund_pending_demo` -> `refund_completed_demo`) and recalculates
  /// aggregate `bookings.payment_status`.
  Future<DemoRefundCompletionResultEntity> completeAuthenticatedDemoRefund({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  });
}

@LazySingleton(as: ITicketsLocalDataSource)
class TicketsLocalDataSourceImpl implements ITicketsLocalDataSource {
  TicketsLocalDataSourceImpl(this._database)
    : onBeforeCancellationNotification = null,
      onBeforeRefundNotification = null;

  @visibleForTesting
  TicketsLocalDataSourceImpl.withTestHooks(
    this._database, {
    this.onBeforeCancellationNotification,
    this.onBeforeRefundNotification,
  });

  static const int _maxCancellationReasonLength = 250;
  static const Uuid _uuid = Uuid();

  final Database _database;

  @visibleForTesting
  final Future<void> Function(Transaction txn)? onBeforeCancellationNotification;

  @visibleForTesting
  final Future<void> Function(Transaction txn)? onBeforeRefundNotification;

  @override
  Future<GuestTicketLookupRecord?> lookupTicketByNumberAndMobile({
    required String ticketNumber,
    required String normalizedMobile,
    required String languageCode,
  }) async {
    final ticketRows = await _database.rawQuery(
      '''
      SELECT
        t.${TicketsCols.id} AS ticket_id,
        t.${TicketsCols.ticketNumber},
        t.${TicketsCols.holderName},
        t.${TicketsCols.holderMobile},
        t.${TicketsCols.originalTicketPriceMinor},
        t.${TicketsCols.status},
        t.${TicketsCols.issuedAt},
        b.${BookingsCols.bookingNumber},
        b.${BookingsCols.bookingType},
        b.${BookingsCols.bookingStatus}
      FROM ${DbTables.tickets} t
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      WHERE t.${TicketsCols.ticketNumber} = ?
        AND t.${TicketsCols.holderMobile} = ?
      LIMIT 1
      ''',
      <Object?>[ticketNumber, normalizedMobile],
    );

    if (ticketRows.isEmpty) {
      return null;
    }

    final row = ticketRows.first;
    final rawStatus = row[TicketsCols.status]! as String;

    // R-04 Option A: When both Ticket Number and Mobile Number match a
    // `revoked_exchanged` ticket, return neutral revoked status without
    // exposing holder/receiver PII, legs, or QR data.
    if (rawStatus == 'revoked_exchanged') {
      return const GuestTicketLookupRecord.revokedExchanged();
    }

    final ticketId = row['ticket_id']! as String;

    final qrRows = await _database.rawQuery(
      '''
      SELECT 1 AS active_flag
      FROM ${DbTables.ticketQrTokens}
      WHERE ${TicketQrTokensCols.ticketId} = ?
        AND ${TicketQrTokensCols.status} = 'active'
      LIMIT 1
      ''',
      <Object?>[ticketId],
    );
    final hasActiveQrToken = rawStatus == 'issued' && qrRows.isNotEmpty;

    final legs = await _fetchTicketLegs(
      ticketId: ticketId,
      languageCode: languageCode,
    );

    final model = GuestTicketModel.fromMap(
      row,
      hasActiveQrToken: hasActiveQrToken,
      legs: legs,
    );
    return GuestTicketLookupRecord.found(model);
  }

  @override
  Future<ETicketDataRecord?> loadETicketRecord({
    required String ticketNumber,
    String? authenticatedUserId,
    String? normalizedGuestMobile,
    required String languageCode,
  }) async {
    final ticketRows = await _database.rawQuery(
      '''
      SELECT
        t.${TicketsCols.id} AS ticket_id,
        t.${TicketsCols.ownerUserId} AS owner_user_id,
        t.${TicketsCols.ticketNumber},
        t.${TicketsCols.holderName},
        t.${TicketsCols.holderMobile},
        t.${TicketsCols.originalTicketPriceMinor},
        t.${TicketsCols.status},
        t.${TicketsCols.issuedAt},
        b.${BookingsCols.bookingNumber},
        b.${BookingsCols.bookingType},
        b.${BookingsCols.bookingStatus}
      FROM ${DbTables.tickets} t
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      WHERE t.${TicketsCols.ticketNumber} = ?
      LIMIT 1
      ''',
      <Object?>[ticketNumber],
    );

    if (ticketRows.isEmpty) {
      return null;
    }

    final row = ticketRows.first;
    final rowOwnerUserId = row['owner_user_id'] as String?;
    final rowHolderMobile = row[TicketsCols.holderMobile]! as String;

    if (authenticatedUserId != null) {
      if (rowOwnerUserId != authenticatedUserId) {
        return const ETicketDataRecord.accessDenied();
      }
    } else {
      if (normalizedGuestMobile == null || normalizedGuestMobile.isEmpty) {
        return const ETicketDataRecord.accessDenied();
      }
      if (rowHolderMobile != normalizedGuestMobile) {
        return null;
      }
    }

    final rawStatus = row[TicketsCols.status]! as String;
    if (rawStatus == 'revoked_exchanged') {
      return const ETicketDataRecord.revokedExchanged();
    }

    final ticketId = row['ticket_id']! as String;
    final qrRows = await _database.query(
      DbTables.ticketQrTokens,
      columns: const <String>[
        TicketQrTokensCols.tokenHash,
        TicketQrTokensCols.encryptedToken,
        TicketQrTokensCols.keyVersion,
      ],
      where:
          '${TicketQrTokensCols.ticketId} = ? AND ${TicketQrTokensCols.status} = ?',
      whereArgs: <Object?>[ticketId, 'active'],
      limit: 1,
    );

    final activeQrRow = qrRows.isNotEmpty ? qrRows.first : null;
    final hasActiveQrToken = rawStatus == 'issued' && activeQrRow != null;
    final legs = await _fetchTicketLegs(
      ticketId: ticketId,
      languageCode: languageCode,
    );
    final model = GuestTicketModel.fromMap(
      row,
      hasActiveQrToken: hasActiveQrToken,
      legs: legs,
    );

    return ETicketDataRecord.found(
      ticketId: ticketId,
      ticket: model,
      isOwnerAuthenticated: rowOwnerUserId != null,
      activeQrTokenHash: activeQrRow?[TicketQrTokensCols.tokenHash] as String?,
      activeEncryptedQrToken:
          activeQrRow?[TicketQrTokensCols.encryptedToken] as String?,
      activeQrKeyVersion: activeQrRow?[TicketQrTokensCols.keyVersion] as int?,
    );
  }

  @override
  Future<List<MyTicketModel>> loadTicketsForOwner({
    required String authenticatedUserId,
    required String languageCode,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      return const <MyTicketModel>[];
    }

    final ticketRows = await _database.rawQuery(
      '''
      SELECT
        t.${TicketsCols.id} AS ticket_id,
        t.${TicketsCols.ticketNumber},
        t.${TicketsCols.passengerGroupIndex},
        t.${TicketsCols.holderName},
        t.${TicketsCols.holderMobile},
        t.${TicketsCols.holderEmail},
        t.${TicketsCols.originalTicketPriceMinor},
        t.${TicketsCols.status},
        t.${TicketsCols.issuedAt},
        b.${BookingsCols.bookingNumber},
        b.${BookingsCols.bookingType},
        b.${BookingsCols.bookingStatus},
        EXISTS (
          SELECT 1
          FROM ${DbTables.ticketQrTokens} q
          WHERE q.${TicketQrTokensCols.ticketId} = t.${TicketsCols.id}
            AND q.${TicketQrTokensCols.status} = 'active'
        ) AS has_active_qr_row
      FROM ${DbTables.tickets} t
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      WHERE t.${TicketsCols.ownerUserId} = ?
      ORDER BY t.${TicketsCols.issuedAt} DESC, t.${TicketsCols.ticketNumber} ASC
      ''',
      <Object?>[trimmedUserId],
    );

    if (ticketRows.isEmpty) {
      return const <MyTicketModel>[];
    }

    final legRows = await _database.rawQuery(
      '''
      SELECT
        tl.${TicketLegsCols.ticketId} AS ticket_id,
        $_legSelectColumns
      FROM ${DbTables.ticketLegs} tl
      INNER JOIN ${DbTables.tickets} t
        ON t.${TicketsCols.id} = tl.${TicketLegsCols.ticketId}
      $_legJoinClauses
      WHERE t.${TicketsCols.ownerUserId} = ?
      ORDER BY tl.${TicketLegsCols.ticketId} ASC, tl.${TicketLegsCols.legOrder} ASC
      ''',
      <Object?>[trimmedUserId],
    );

    final legsByTicketId = <String, List<GuestTicketLegModel>>{};
    for (final legRow in legRows) {
      final ticketId = legRow['ticket_id']! as String;
      final leg = GuestTicketLegModel.fromMap(
        legRow,
        languageCode: languageCode,
      );
      legsByTicketId.putIfAbsent(ticketId, () => <GuestTicketLegModel>[]).add(
        leg,
      );
    }

    return ticketRows
        .map((Map<String, Object?> row) {
          final ticketId = row['ticket_id']! as String;
          final hasActiveQrFlag = (row['has_active_qr_row'] as int? ?? 0) == 1;
          final legs = List<GuestTicketLegModel>.unmodifiable(
            legsByTicketId[ticketId] ?? const <GuestTicketLegModel>[],
          );
          return MyTicketModel.fromMap(
            row,
            hasActiveQrRow: hasActiveQrFlag,
            legs: legs,
          );
        })
        .toList(growable: false);
  }

  @override
  Future<TicketDetailsDataRecord?> loadAuthenticatedTicketDetails({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      return null;
    }
    return _loadTicketDetailsRecord(
      whereClause:
          't.${TicketsCols.ticketNumber} = ? AND t.${TicketsCols.ownerUserId} = ?',
      whereArgs: <Object?>[ticketNumber, trimmedUserId],
      languageCode: languageCode,
    );
  }

  @override
  Future<TicketDetailsDataRecord?> loadGuestTicketDetails({
    required String ticketNumber,
    required String normalizedMobile,
    required String languageCode,
  }) async {
    final trimmedMobile = normalizedMobile.trim();
    if (trimmedMobile.isEmpty) {
      return null;
    }
    return _loadTicketDetailsRecord(
      whereClause:
          't.${TicketsCols.ticketNumber} = ? AND t.${TicketsCols.holderMobile} = ?',
      whereArgs: <Object?>[ticketNumber, trimmedMobile],
      languageCode: languageCode,
    );
  }

  Future<TicketDetailsDataRecord?> _loadTicketDetailsRecord({
    required String whereClause,
    required List<Object?> whereArgs,
    required String languageCode,
  }) async {
    final ticketRows = await _database.rawQuery(
      '''
      SELECT
        t.${TicketsCols.id} AS ticket_id,
        t.${TicketsCols.bookingId} AS booking_id,
        t.${TicketsCols.ticketNumber},
        t.${TicketsCols.passengerGroupIndex},
        t.${TicketsCols.holderName},
        t.${TicketsCols.holderMobile},
        t.${TicketsCols.holderEmail},
        t.${TicketsCols.originalTicketPriceMinor},
        t.${TicketsCols.status},
        t.${TicketsCols.issuedAt},
        b.${BookingsCols.bookingNumber},
        b.${BookingsCols.bookingType},
        b.${BookingsCols.bookingStatus},
        b.${BookingsCols.paymentStatus},
        b.${BookingsCols.totalAmountMinor},
        b.${BookingsCols.createdAt} AS booking_created_at,
        EXISTS (
          SELECT 1
          FROM ${DbTables.ticketQrTokens} q
          WHERE q.${TicketQrTokensCols.ticketId} = t.${TicketsCols.id}
            AND q.${TicketQrTokensCols.status} = 'active'
        ) AS has_active_qr_row,
        EXISTS (
          SELECT 1
          FROM ${DbTables.ticketExchangeHistory} teh
          WHERE teh.${TicketExchangeHistoryCols.newTicketId} = t.${TicketsCols.id}
        ) AS is_transferred_replacement,
        (
          SELECT ter.${TicketExchangeRequestsCols.status}
          FROM ${DbTables.ticketExchangeRequests} ter
          WHERE ter.${TicketExchangeRequestsCols.ticketId} = t.${TicketsCols.id}
          ORDER BY ter.${TicketExchangeRequestsCols.updatedAt} DESC
          LIMIT 1
        ) AS ticket_flex_status,
        tc.${TicketCancellationsCols.refundPercentage} AS cancel_refund_percentage,
        tc.${TicketCancellationsCols.refundAmountMinor} AS cancel_refund_amount_minor,
        tc.${TicketCancellationsCols.refundStatus} AS cancel_refund_status,
        tc.${TicketCancellationsCols.cancelledAt} AS cancel_cancelled_at,
        tc.${TicketCancellationsCols.reason} AS cancel_reason
      FROM ${DbTables.tickets} t
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      LEFT JOIN ${DbTables.ticketCancellations} tc
        ON tc.${TicketCancellationsCols.ticketId} = t.${TicketsCols.id}
      WHERE $whereClause
      LIMIT 1
      ''',
      whereArgs,
    );

    if (ticketRows.isEmpty) {
      return null;
    }

    final row = ticketRows.first;
    final rawStatus = row[TicketsCols.status]! as String;

    // R-04 neutral revocation behavior: never expose legs, holder/receiver
    // PII, payment metadata, or QR data for Ticket Flex revoked tickets.
    if (rawStatus == 'revoked_exchanged') {
      return const TicketDetailsDataRecord.revokedExchanged();
    }

    final ticketId = row['ticket_id']! as String;
    final bookingId = row['booking_id']! as String;
    final hasActiveQrFlag = (row['has_active_qr_row'] as int? ?? 0) == 1;
    final isTransferredReplacement =
        (row['is_transferred_replacement'] as int? ?? 0) == 1;

    final legs = await _fetchTicketLegs(
      ticketId: ticketId,
      languageCode: languageCode,
    );

    // D7B: A Ticket Flex receiver must never receive the original creator's
    // payment method, payment attempt details, or multi-passenger booking spend.
    final paymentRows = isTransferredReplacement
        ? const <Map<String, Object?>>[]
        : await _database.rawQuery(
            '''
            SELECT
              ${DemoPaymentsCols.method},
              ${DemoPaymentsCols.status},
              ${DemoPaymentsCols.amountMinor},
              ${DemoPaymentsCols.completedAt}
            FROM ${DbTables.demoPayments}
            WHERE ${DemoPaymentsCols.bookingId} = ?
            ORDER BY
              CASE ${DemoPaymentsCols.status} WHEN 'success' THEN 0 ELSE 1 END ASC,
              COALESCE(${DemoPaymentsCols.completedAt}, ${DemoPaymentsCols.createdAt}) DESC,
              ${DemoPaymentsCols.createdAt} DESC
            LIMIT 1
            ''',
            <Object?>[bookingId],
          );

    final model = TicketDetailsModel.fromMap(
      row,
      hasActiveQrRow: hasActiveQrFlag,
      legs: legs,
      paymentRow: paymentRows.isNotEmpty ? paymentRows.first : null,
    );
    return TicketDetailsDataRecord.found(model);
  }

  static const String _legSelectColumns =
      '''
        tl.${TicketLegsCols.legOrder},
        tl.${TicketLegsCols.boardingStatus},
        tl.${TicketLegsCols.validatedAt},
        tl.${TicketLegsCols.missedAt},
        bl.${BookingLegsCols.transferPointEn},
        bl.${BookingLegsCols.transferPointBn},
        bl.${BookingLegsCols.bufferMinutes},
        bp.${BookingPassengersCols.seatNumberSnapshot},
        tr.${TripsCols.busNameEn},
        tr.${TripsCols.busNameBn},
        tr.${TripsCols.busType},
        tr.${TripsCols.departureAt},
        tr.${TripsCols.arrivalAt},
        tr.${TripsCols.boardingPointEn},
        tr.${TripsCols.boardingPointBn},
        tr.${TripsCols.dropOffPointEn},
        tr.${TripsCols.dropOffPointBn},
        op.${BusOperatorsCols.nameEn} AS operator_name_en,
        op.${BusOperatorsCols.nameBn} AS operator_name_bn,
        orig.${StopsCols.nameEn} AS origin_name_en,
        orig.${StopsCols.nameBn} AS origin_name_bn,
        dest.${StopsCols.nameEn} AS destination_name_en,
        dest.${StopsCols.nameBn} AS destination_name_bn
      ''';

  static const String _legJoinClauses =
      '''
      INNER JOIN ${DbTables.bookingLegs} bl
        ON bl.${BookingLegsCols.id} = tl.${TicketLegsCols.bookingLegId}
      INNER JOIN ${DbTables.bookingPassengers} bp
        ON bp.${BookingPassengersCols.id} = tl.${TicketLegsCols.bookingPassengerId}
      INNER JOIN ${DbTables.trips} tr
        ON tr.${TripsCols.id} = bl.${BookingLegsCols.tripId}
      INNER JOIN ${DbTables.busOperators} op
        ON op.${BusOperatorsCols.id} = tr.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = tr.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = tr.${TripsCols.destinationStopId}
      ''';

  Future<List<GuestTicketLegModel>> _fetchTicketLegs({
    required String ticketId,
    required String languageCode,
  }) async {
    final legRows = await _database.rawQuery(
      '''
      SELECT
        $_legSelectColumns
      FROM ${DbTables.ticketLegs} tl
      $_legJoinClauses
      WHERE tl.${TicketLegsCols.ticketId} = ?
      ORDER BY tl.${TicketLegsCols.legOrder} ASC
      ''',
      <Object?>[ticketId],
    );

    return legRows
        .map(
          (Map<String, Object?> legRow) =>
              GuestTicketLegModel.fromMap(legRow, languageCode: languageCode),
        )
        .toList(growable: false);
  }

  @override
  Future<List<BookingHistoryModel>> loadBookingHistoryForUser({
    required String authenticatedUserId,
    required String languageCode,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      return const <BookingHistoryModel>[];
    }

    const ownershipPredicate =
        '''
        (b.${BookingsCols.userId} = ?
          OR (b.${BookingsCols.userId} IS NOT NULL
            AND EXISTS (
              SELECT 1
              FROM ${DbTables.tickets} t_own
              WHERE t_own.${TicketsCols.bookingId} = b.${BookingsCols.id}
                AND t_own.${TicketsCols.ownerUserId} = ?
            )))
        ''';

    final bookingRows = await _database.rawQuery(
      '''
      SELECT
        b.${BookingsCols.id} AS booking_id,
        b.${BookingsCols.bookingNumber},
        b.${BookingsCols.userId} AS booking_user_id,
        b.${BookingsCols.bookingType},
        b.${BookingsCols.bookingStatus},
        b.${BookingsCols.paymentStatus},
        b.${BookingsCols.totalAmountMinor},
        b.${BookingsCols.createdAt},
        b.${BookingsCols.updatedAt}
      FROM ${DbTables.bookings} b
      WHERE $ownershipPredicate
      ORDER BY b.${BookingsCols.createdAt} DESC, b.${BookingsCols.bookingNumber} ASC
      ''',
      <Object?>[trimmedUserId, trimmedUserId],
    );

    if (bookingRows.isEmpty) {
      return const <BookingHistoryModel>[];
    }

    // Load all ordered booking legs (1 or 2 per booking) in one query.
    final bookingLegRows = await _database.rawQuery(
      '''
      SELECT
        bl.${BookingLegsCols.id} AS booking_leg_id,
        bl.${BookingLegsCols.bookingId} AS booking_id,
        bl.${BookingLegsCols.legOrder},
        bl.${BookingLegsCols.transferPointEn},
        bl.${BookingLegsCols.transferPointBn},
        bl.${BookingLegsCols.bufferMinutes},
        tr.${TripsCols.busNameEn},
        tr.${TripsCols.busNameBn},
        tr.${TripsCols.busType},
        tr.${TripsCols.departureAt},
        tr.${TripsCols.arrivalAt},
        op.${BusOperatorsCols.nameEn} AS operator_name_en,
        op.${BusOperatorsCols.nameBn} AS operator_name_bn,
        orig.${StopsCols.nameEn} AS origin_name_en,
        orig.${StopsCols.nameBn} AS origin_name_bn,
        dest.${StopsCols.nameEn} AS destination_name_en,
        dest.${StopsCols.nameBn} AS destination_name_bn
      FROM ${DbTables.bookingLegs} bl
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = bl.${BookingLegsCols.bookingId}
      INNER JOIN ${DbTables.trips} tr
        ON tr.${TripsCols.id} = bl.${BookingLegsCols.tripId}
      INNER JOIN ${DbTables.busOperators} op
        ON op.${BusOperatorsCols.id} = tr.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = tr.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = tr.${TripsCols.destinationStopId}
      WHERE $ownershipPredicate
      ORDER BY bl.${BookingLegsCols.bookingId} ASC, bl.${BookingLegsCols.legOrder} ASC
      ''',
      <Object?>[trimmedUserId, trimmedUserId],
    );

    // Load strictly owned tickets (`t.owner_user_id = ?`) and their legs.
    final ownedTicketRows = await _database.rawQuery(
      '''
      SELECT
        t.${TicketsCols.id} AS ticket_id,
        t.${TicketsCols.bookingId} AS booking_id,
        t.${TicketsCols.ticketNumber},
        t.${TicketsCols.passengerGroupIndex},
        t.${TicketsCols.holderName},
        t.${TicketsCols.holderMobile},
        t.${TicketsCols.holderEmail},
        t.${TicketsCols.originalTicketPriceMinor},
        t.${TicketsCols.status},
        t.${TicketsCols.issuedAt},
        b.${BookingsCols.bookingNumber},
        b.${BookingsCols.bookingType},
        b.${BookingsCols.bookingStatus},
        EXISTS (
          SELECT 1
          FROM ${DbTables.ticketQrTokens} q
          WHERE q.${TicketQrTokensCols.ticketId} = t.${TicketsCols.id}
            AND q.${TicketQrTokensCols.status} = 'active'
        ) AS has_active_qr_row
      FROM ${DbTables.tickets} t
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      WHERE t.${TicketsCols.ownerUserId} = ?
        AND b.${BookingsCols.userId} IS NOT NULL
      ORDER BY t.${TicketsCols.issuedAt} DESC, t.${TicketsCols.ticketNumber} ASC
      ''',
      <Object?>[trimmedUserId],
    );

    final ownedLegRows = await _database.rawQuery(
      '''
      SELECT
        tl.${TicketLegsCols.ticketId} AS ticket_id,
        tl.${TicketLegsCols.bookingId} AS booking_id,
        tl.${TicketLegsCols.bookingLegId} AS booking_leg_id,
        $_legSelectColumns
      FROM ${DbTables.ticketLegs} tl
      INNER JOIN ${DbTables.tickets} t
        ON t.${TicketsCols.id} = tl.${TicketLegsCols.ticketId}
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      $_legJoinClauses
      WHERE t.${TicketsCols.ownerUserId} = ?
        AND b.${BookingsCols.userId} IS NOT NULL
      ORDER BY tl.${TicketLegsCols.ticketId} ASC, tl.${TicketLegsCols.legOrder} ASC
      ''',
      <Object?>[trimmedUserId],
    );

    // Seats from owned booking_passengers for creator-owned bookings that do
    // not yet have issued tickets (e.g., pending_payment / payment_failed).
    final creatorReservedSeatRows = await _database.rawQuery(
      '''
      SELECT
        bp.${BookingPassengersCols.bookingId} AS booking_id,
        bp.${BookingPassengersCols.bookingLegId} AS booking_leg_id,
        bp.${BookingPassengersCols.seatNumberSnapshot} AS seat_number_snapshot
      FROM ${DbTables.bookingPassengers} bp
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = bp.${BookingPassengersCols.bookingId}
      WHERE b.${BookingsCols.userId} = ?
      ORDER BY bp.${BookingPassengersCols.bookingId} ASC,
               bp.${BookingPassengersCols.passengerGroupIndex} ASC
      ''',
      <Object?>[trimmedUserId],
    );

    // Latest payment attempt strictly for bookings created by this user.
    final paymentRows = await _database.rawQuery(
      '''
      SELECT
        dp.${DemoPaymentsCols.bookingId} AS booking_id,
        dp.${DemoPaymentsCols.method},
        dp.${DemoPaymentsCols.status}
      FROM ${DbTables.demoPayments} dp
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = dp.${DemoPaymentsCols.bookingId}
      WHERE b.${BookingsCols.userId} = ?
      ORDER BY
        CASE dp.${DemoPaymentsCols.status} WHEN 'success' THEN 0 ELSE 1 END ASC,
        COALESCE(dp.${DemoPaymentsCols.completedAt}, dp.${DemoPaymentsCols.createdAt}) DESC,
        dp.${DemoPaymentsCols.createdAt} DESC
      ''',
      <Object?>[trimmedUserId],
    );

    // Stored cancellations strictly for tickets owned by this user.
    final cancellationRows = await _database.rawQuery(
      '''
      SELECT
        tc.${TicketCancellationsCols.bookingId} AS booking_id,
        tc.${TicketCancellationsCols.refundPercentage},
        tc.${TicketCancellationsCols.refundAmountMinor},
        tc.${TicketCancellationsCols.refundStatus},
        tc.${TicketCancellationsCols.cancelledAt}
      FROM ${DbTables.ticketCancellations} tc
      INNER JOIN ${DbTables.tickets} t
        ON t.${TicketsCols.id} = tc.${TicketCancellationsCols.ticketId}
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = tc.${TicketCancellationsCols.bookingId}
      WHERE t.${TicketsCols.ownerUserId} = ?
        AND b.${BookingsCols.userId} IS NOT NULL
      ORDER BY tc.${TicketCancellationsCols.cancelledAt} DESC
      ''',
      <Object?>[trimmedUserId],
    );

    // Non-PII Ticket Flex request summary strictly scoped to user's bookings.
    final ticketFlexRows = await _database.rawQuery(
      '''
      SELECT
        t.${TicketsCols.bookingId} AS booking_id,
        ter.${TicketExchangeRequestsCols.status},
        CASE WHEN ter.${TicketExchangeRequestsCols.senderUserId} = ? THEN 1 ELSE 0 END AS is_sender,
        CASE WHEN ter.${TicketExchangeRequestsCols.receiverUserId} = ? THEN 1 ELSE 0 END AS is_receiver,
        EXISTS (
          SELECT 1
          FROM ${DbTables.ticketExchangeHistory} teh
          WHERE teh.${TicketExchangeHistoryCols.requestId} = ter.${TicketExchangeRequestsCols.id}
        ) AS has_completed_history
      FROM ${DbTables.ticketExchangeRequests} ter
      INNER JOIN ${DbTables.tickets} t
        ON t.${TicketsCols.id} = ter.${TicketExchangeRequestsCols.ticketId}
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      WHERE b.${BookingsCols.userId} IS NOT NULL
        AND (
          ter.${TicketExchangeRequestsCols.senderUserId} = ?
          OR ter.${TicketExchangeRequestsCols.receiverUserId} = ?
        )
      ORDER BY
        CASE ter.${TicketExchangeRequestsCols.status}
          WHEN 'completed' THEN 0
          WHEN 'approved' THEN 1
          WHEN 'pending' THEN 2
          ELSE 3
        END ASC,
        ter.${TicketExchangeRequestsCols.updatedAt} DESC
      ''',
      <Object?>[
        trimmedUserId,
        trimmedUserId,
        trimmedUserId,
        trimmedUserId,
      ],
    );

    final legsByTicketId = <String, List<GuestTicketLegModel>>{};
    final ownedSeatsByBookingLegId = <String, List<String>>{};
    for (final legRow in ownedLegRows) {
      final ticketId = legRow['ticket_id']! as String;
      final leg = GuestTicketLegModel.fromMap(
        legRow,
        languageCode: languageCode,
      );
      legsByTicketId.putIfAbsent(ticketId, () => <GuestTicketLegModel>[]).add(
        leg,
      );

      final bookingLegId = legRow['booking_leg_id']! as String;
      final seatList = ownedSeatsByBookingLegId.putIfAbsent(
        bookingLegId,
        () => <String>[],
      );
      if (!seatList.contains(leg.seatNumber)) {
        seatList.add(leg.seatNumber);
      }
    }

    final creatorSeatsByBookingLegId = <String, List<String>>{};
    for (final seatRow in creatorReservedSeatRows) {
      final bookingLegId = seatRow['booking_leg_id']! as String;
      final seat = seatRow['seat_number_snapshot']! as String;
      final seatList = creatorSeatsByBookingLegId.putIfAbsent(
        bookingLegId,
        () => <String>[],
      );
      if (!seatList.contains(seat)) {
        seatList.add(seat);
      }
    }

    final ticketsByBookingId = <String, List<MyTicketModel>>{};
    for (final row in ownedTicketRows) {
      final ticketId = row['ticket_id']! as String;
      final bookingId = row['booking_id']! as String;
      final hasActiveQrFlag = (row['has_active_qr_row'] as int? ?? 0) == 1;
      final legs = List<GuestTicketLegModel>.unmodifiable(
        legsByTicketId[ticketId] ?? const <GuestTicketLegModel>[],
      );
      ticketsByBookingId.putIfAbsent(bookingId, () => <MyTicketModel>[]).add(
        MyTicketModel.fromMap(
          row,
          hasActiveQrRow: hasActiveQrFlag,
          legs: legs,
        ),
      );
    }

    final paymentByBookingId = <String, Map<String, Object?>>{};
    for (final row in paymentRows) {
      final bookingId = row['booking_id']! as String;
      paymentByBookingId.putIfAbsent(bookingId, () => row);
    }

    final cancellationsByBookingId = <String, List<Map<String, Object?>>>{};
    for (final row in cancellationRows) {
      final bookingId = row['booking_id']! as String;
      cancellationsByBookingId
          .putIfAbsent(bookingId, () => <Map<String, Object?>>[])
          .add(row);
    }

    final ticketFlexByBookingId = <String, Map<String, Object?>>{};
    for (final row in ticketFlexRows) {
      final bookingId = row['booking_id']! as String;
      ticketFlexByBookingId.putIfAbsent(bookingId, () => row);
    }

    final creatorIdsByBookingId = <String, String?>{
      for (final row in bookingRows)
        row['booking_id']! as String: row['booking_user_id'] as String?,
    };

    final legsByBookingId = <String, List<BookingHistoryLegModel>>{};
    for (final legRow in bookingLegRows) {
      final bookingId = legRow['booking_id']! as String;
      final bookingLegId = legRow['booking_leg_id']! as String;
      final ownedTicketsForBooking =
          ticketsByBookingId[bookingId] ?? const <MyTicketModel>[];
      final isCreator = creatorIdsByBookingId[bookingId] == trimmedUserId;

      final List<String> seatsForLeg;
      if (ownedTicketsForBooking.isNotEmpty) {
        seatsForLeg =
            ownedSeatsByBookingLegId[bookingLegId] ?? const <String>[];
      } else if (isCreator) {
        seatsForLeg =
            creatorSeatsByBookingLegId[bookingLegId] ?? const <String>[];
      } else {
        seatsForLeg = const <String>[];
      }

      legsByBookingId
          .putIfAbsent(bookingId, () => <BookingHistoryLegModel>[])
          .add(
            BookingHistoryLegModel.fromMap(
              legRow,
              languageCode: languageCode,
              seatNumbers: seatsForLeg,
            ),
          );
    }

    return bookingRows
        .map((Map<String, Object?> row) {
          final bookingId = row['booking_id']! as String;
          final isCreator = (row['booking_user_id'] as String?) == trimmedUserId;
          return BookingHistoryModel.fromRows(
            bookingRow: row,
            isBookingCreator: isCreator,
            legs: List<BookingHistoryLegModel>.unmodifiable(
              legsByBookingId[bookingId] ?? const <BookingHistoryLegModel>[],
            ),
            ownedTickets: List<MyTicketModel>.unmodifiable(
              ticketsByBookingId[bookingId] ?? const <MyTicketModel>[],
            ),
            paymentRow: paymentByBookingId[bookingId],
            cancellationRows:
                cancellationsByBookingId[bookingId] ??
                const <Map<String, Object?>>[],
            ticketFlexRow: ticketFlexByBookingId[bookingId],
          );
        })
        .toList(growable: false);
  }

  @override
  Future<CancellationPreviewEntity> loadAuthenticatedCancellationPreview({
    required String authenticatedUserId,
    required String ticketNumber,
    required int nowUtcMs,
  }) async {
    final context = await _loadCancellationContext(
      _database,
      authenticatedUserId: authenticatedUserId,
      ticketNumber: ticketNumber,
      allowRevokedPreviewCheck: true,
    );

    final ineligibility = _resolveIneligibilityReason(
      context: context,
      nowUtcMs: nowUtcMs,
    );
    if (ineligibility != null) {
      return CancellationPreviewEntity(
        ticketNumber: context.ticketNumber,
        bookingNumber: context.bookingNumber,
        bookingType: context.bookingType,
        ticketStatus: context.ticketStatus,
        bookingStatus: context.bookingStatus,
        originalTicketPriceMinor: context.originalTicketPriceMinor,
        leg1DepartureAt: DateTime.fromMillisecondsSinceEpoch(
          context.leg1DepartureAtUtcMs,
          isUtc: true,
        ).toLocal(),
        evaluatedAt: DateTime.fromMillisecondsSinceEpoch(
          nowUtcMs,
          isUtc: true,
        ).toLocal(),
        isEligible: false,
        ineligibilityReason: ineligibility,
        policyConfig: context.policyConfig,
        affectedLegCount: context.legs.length,
      );
    }

    final quoteResult = CancellationPolicyCalculator.calculate(
      leg1DepartureAtUtcMs: context.leg1DepartureAtUtcMs,
      originalTicketPriceMinor: context.originalTicketPriceMinor,
      policyJson: context.leg1PolicyJson,
      nowUtcMs: nowUtcMs,
    );
    final quote = quoteResult.fold(
      (Failure failure) => throw TicketsLocalException(failure),
      (CancellationRefundQuote value) => value,
    );

    return CancellationPreviewEntity(
      ticketNumber: context.ticketNumber,
      bookingNumber: context.bookingNumber,
      bookingType: context.bookingType,
      ticketStatus: context.ticketStatus,
      bookingStatus: context.bookingStatus,
      originalTicketPriceMinor: context.originalTicketPriceMinor,
      leg1DepartureAt: DateTime.fromMillisecondsSinceEpoch(
        context.leg1DepartureAtUtcMs,
        isUtc: true,
      ).toLocal(),
      evaluatedAt: DateTime.fromMillisecondsSinceEpoch(
        nowUtcMs,
        isUtc: true,
      ).toLocal(),
      isEligible: true,
      policyConfig: quote.policyConfig,
      affectedLegCount: context.legs.length,
      refundPercentage: quote.refundPercentage,
      estimatedRefundAmountMinor: quote.refundAmountMinor,
      initialRefundStatus: quote.initialRefundStatus,
    );
  }

  @override
  Future<CancelTicketResultEntity> cancelAuthenticatedTicket({
    required String authenticatedUserId,
    required String ticketNumber,
    String? reason,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      throw const TicketsLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    final normalizedReason = _normalizeCancellationReason(reason);

    return _database.transaction<CancelTicketResultEntity>((
      Transaction txn,
    ) async {
      final context = await _loadCancellationContext(
        txn,
        authenticatedUserId: trimmedUserId,
        ticketNumber: ticketNumber,
        allowRevokedPreviewCheck: false,
      );

      final failure = _resolveCancellationBlockingFailure(
        context: context,
        nowUtcMs: nowUtcMs,
      );
      if (failure != null) {
        throw TicketsLocalException(failure);
      }

      final quoteResult = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: context.leg1DepartureAtUtcMs,
        originalTicketPriceMinor: context.originalTicketPriceMinor,
        policyJson: context.leg1PolicyJson,
        nowUtcMs: nowUtcMs,
      );
      final quote = quoteResult.fold(
        (Failure err) => throw TicketsLocalException(err),
        (CancellationRefundQuote value) => value,
      );

      final originalPaidMinor = await _resolveOriginalPaidMinorForCancel(
        txn,
        bookingId: context.bookingId,
        bookingTotalAmountMinor: context.bookingTotalAmountMinor,
      );
      final completedRefundMinor = await _sumCompletedRefundMinorInTxn(
        txn,
        bookingId: context.bookingId,
      );
      final aggregatePaymentResult = AggregateRefundStatusCalculator.calculate(
        originalPaidMinor: originalPaidMinor,
        completedRefundMinor: completedRefundMinor,
      );
      final updatedPaymentStatus = aggregatePaymentResult.fold(
        (Failure err) => throw TicketsLocalException(err),
        (BookingPaymentStatus value) => value,
      );

      final cancellationId = _uuid.v4();
      final refundStatusDbValue = _refundStatusToDb(quote.initialRefundStatus);

      await txn.insert(DbTables.ticketCancellations, <String, Object?>{
        TicketCancellationsCols.id: cancellationId,
        TicketCancellationsCols.bookingId: context.bookingId,
        TicketCancellationsCols.ticketId: context.ticketId,
        TicketCancellationsCols.cancelledByUserId: trimmedUserId,
        TicketCancellationsCols.reason: normalizedReason,
        TicketCancellationsCols.refundPercentage: quote.refundPercentage,
        TicketCancellationsCols.refundAmountMinor: quote.refundAmountMinor,
        TicketCancellationsCols.refundStatus: refundStatusDbValue,
        TicketCancellationsCols.cancelledAt: nowUtcMs,
      });

      final updatedTickets = await txn.update(
        DbTables.tickets,
        <String, Object?>{TicketsCols.status: 'cancelled'},
        where:
            '${TicketsCols.id} = ? AND ${TicketsCols.ownerUserId} = ? AND ${TicketsCols.status} = ?',
        whereArgs: <Object?>[context.ticketId, trimmedUserId, 'issued'],
      );
      if (updatedTickets != 1) {
        throw const TicketsLocalException(
          Failure(type: FailureType.conflict, code: 'ticket_status_conflict'),
        );
      }

      final updatedLegs = await txn.update(
        DbTables.ticketLegs,
        <String, Object?>{TicketLegsCols.boardingStatus: 'cancelled'},
        where:
            '${TicketLegsCols.ticketId} = ? AND ${TicketLegsCols.boardingStatus} = ?',
        whereArgs: <Object?>[context.ticketId, 'pending'],
      );
      if (updatedLegs != context.legs.length) {
        throw const TicketsLocalException(
          Failure(type: FailureType.conflict, code: 'ticket_leg_conflict'),
        );
      }

      await txn.update(
        DbTables.ticketQrTokens,
        <String, Object?>{
          TicketQrTokensCols.status: 'revoked',
          TicketQrTokensCols.revokedAt: nowUtcMs,
        },
        where:
            '${TicketQrTokensCols.ticketId} = ? AND ${TicketQrTokensCols.status} = ?',
        whereArgs: <Object?>[context.ticketId, 'active'],
      );

      for (final leg in context.legs) {
        final released = await txn.update(
          DbTables.tripSeats,
          <String, Object?>{
            TripSeatsCols.status: 'available',
            TripSeatsCols.bookingId: null,
            TripSeatsCols.holdUserId: null,
            TripSeatsCols.holdSessionId: null,
            TripSeatsCols.holdExpiry: null,
          },
          where:
              '${TripSeatsCols.id} = ? AND ${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.bookingId} = ? AND ${TripSeatsCols.status} = ?',
          whereArgs: <Object?>[
            leg.seatId,
            leg.tripId,
            context.bookingId,
            'booked',
          ],
        );
        if (released != 1) {
          throw const TicketsLocalException(
            Failure(type: FailureType.conflict, code: 'seat_release_conflict'),
          );
        }
      }

      final remainingActiveCount = Sqflite.firstIntValue(
        await txn.rawQuery(
          '''
          SELECT COUNT(*)
          FROM ${DbTables.tickets}
          WHERE ${TicketsCols.bookingId} = ?
            AND ${TicketsCols.status} IN ('issued', 'used', 'partially_used', 'expired')
          ''',
          <Object?>[context.bookingId],
        ),
      );
      final updatedBookingStatus = (remainingActiveCount ?? 0) > 0
          ? BookingStatus.partiallyCancelled
          : BookingStatus.cancelled;

      await txn.update(
        DbTables.bookings,
        <String, Object?>{
          BookingsCols.bookingStatus: _bookingStatusToDb(updatedBookingStatus),
          BookingsCols.paymentStatus: _paymentStatusToDb(updatedPaymentStatus),
          BookingsCols.updatedAt: nowUtcMs,
        },
        where: '${BookingsCols.id} = ?',
        whereArgs: <Object?>[context.bookingId],
      );

      if (onBeforeCancellationNotification != null) {
        await onBeforeCancellationNotification!(txn);
      }

      await _insertCancellationNotificationInTxn(
        txn,
        userId: trimmedUserId,
        cancellationId: cancellationId,
        ticketNumber: context.ticketNumber,
        refundPercentage: quote.refundPercentage,
        refundAmountMinor: quote.refundAmountMinor,
        refundStatus: quote.initialRefundStatus,
        createdAtUtcMs: nowUtcMs,
      );

      return CancelTicketResultEntity(
        ticketNumber: context.ticketNumber,
        bookingNumber: context.bookingNumber,
        ticketStatus: TicketStatus.cancelled,
        bookingStatus: updatedBookingStatus,
        bookingPaymentStatus: updatedPaymentStatus,
        refundPercentage: quote.refundPercentage,
        refundAmountMinor: quote.refundAmountMinor,
        refundStatus: quote.initialRefundStatus,
        cancelledAt: DateTime.fromMillisecondsSinceEpoch(
          nowUtcMs,
          isUtc: true,
        ).toLocal(),
        cancelledLegCount: context.legs.length,
        reason: normalizedReason,
      );
    });
  }

  @override
  Future<DemoRefundCompletionResultEntity> completeAuthenticatedDemoRefund({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      throw const TicketsLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    return _database.transaction<DemoRefundCompletionResultEntity>((
      Transaction txn,
    ) async {
      final ticketRows = await txn.rawQuery(
        '''
        SELECT
          t.${TicketsCols.id} AS ticket_id,
          t.${TicketsCols.bookingId} AS booking_id,
          t.${TicketsCols.ticketNumber},
          t.${TicketsCols.originalTicketPriceMinor},
          t.${TicketsCols.status} AS ticket_status,
          b.${BookingsCols.bookingNumber},
          b.${BookingsCols.totalAmountMinor}
        FROM ${DbTables.tickets} t
        INNER JOIN ${DbTables.bookings} b
          ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
        WHERE t.${TicketsCols.ticketNumber} = ?
          AND t.${TicketsCols.ownerUserId} = ?
        LIMIT 1
        ''',
        <Object?>[ticketNumber.trim(), trimmedUserId],
      );

      if (ticketRows.isEmpty) {
        throw const TicketsLocalException(
          Failure(type: FailureType.notFound, code: 'ticket_not_found'),
        );
      }

      final ticketRow = ticketRows.first;
      final ticketId = ticketRow['ticket_id']! as String;
      final bookingId = ticketRow['booking_id']! as String;
      final resolvedTicketNumber =
          ticketRow[TicketsCols.ticketNumber]! as String;
      final originalTicketPriceMinor =
          ticketRow[TicketsCols.originalTicketPriceMinor]! as int;
      final bookingNumber = ticketRow[BookingsCols.bookingNumber]! as String;
      final bookingTotalAmountMinor =
          ticketRow[BookingsCols.totalAmountMinor]! as int;

      final cancellationRows = await txn.query(
        DbTables.ticketCancellations,
        where:
            '${TicketCancellationsCols.ticketId} = ? AND ${TicketCancellationsCols.bookingId} = ?',
        whereArgs: <Object?>[ticketId, bookingId],
        limit: 1,
      );
      if (cancellationRows.isEmpty) {
        throw const TicketsLocalException(
          Failure(type: FailureType.notFound, code: 'cancellation_not_found'),
        );
      }

      final cancellation = cancellationRows.first;
      final cancellationId =
          cancellation[TicketCancellationsCols.id]! as String;
      final refundPercentage =
          cancellation[TicketCancellationsCols.refundPercentage]! as int;
      final refundAmountMinor =
          cancellation[TicketCancellationsCols.refundAmountMinor]! as int;
      final rawRefundStatus =
          cancellation[TicketCancellationsCols.refundStatus]! as String;
      final cancelledAtUtcMs =
          cancellation[TicketCancellationsCols.cancelledAt]! as int;

      final parsedStatus = TicketDetailsModel.parseTicketRefundStatus(
        rawRefundStatus,
      );
      if (parsedStatus == TicketRefundStatus.refundCompletedDemo) {
        throw const TicketsLocalException(
          Failure(type: FailureType.conflict, code: 'refund_already_completed'),
        );
      }
      if (parsedStatus == TicketRefundStatus.noRefundApplicable ||
          refundPercentage == 0 ||
          refundAmountMinor <= 0) {
        throw const TicketsLocalException(
          Failure(type: FailureType.notEligible, code: 'refund_not_applicable'),
        );
      }

      if (refundPercentage != 75 && refundPercentage != 100) {
        throw const TicketsLocalException(
          Failure(
            type: FailureType.validation,
            code: 'invalid_refund_percentage',
          ),
        );
      }

      final expectedAmountResult =
          CancellationPolicyCalculator.calculateRefundAmountMinor(
            originalTicketPriceMinor: originalTicketPriceMinor,
            refundPercentage: refundPercentage,
          );
      final expectedAmountMinor = expectedAmountResult.fold(
        (Failure failure) => throw TicketsLocalException(failure),
        (int value) => value,
      );
      if (refundAmountMinor != expectedAmountMinor) {
        throw const TicketsLocalException(
          Failure(type: FailureType.conflict, code: 'refund_amount_mismatch'),
        );
      }

      final paymentRows = await txn.query(
        DbTables.demoPayments,
        columns: const <String>[DemoPaymentsCols.amountMinor],
        where:
            '${DemoPaymentsCols.bookingId} = ? AND ${DemoPaymentsCols.status} = ?',
        whereArgs: <Object?>[bookingId, 'success'],
      );
      if (paymentRows.isEmpty) {
        throw const TicketsLocalException(
          Failure(
            type: FailureType.notEligible,
            code: 'successful_payment_not_found',
          ),
        );
      }
      if (paymentRows.length > 1) {
        throw const TicketsLocalException(
          Failure(
            type: FailureType.conflict,
            code: 'multiple_successful_payments',
          ),
        );
      }

      final originalPaidMinor =
          paymentRows.first[DemoPaymentsCols.amountMinor]! as int;
      if (originalPaidMinor <= 0 ||
          originalPaidMinor != bookingTotalAmountMinor) {
        throw const TicketsLocalException(
          Failure(type: FailureType.conflict, code: 'payment_amount_mismatch'),
        );
      }

      final preCompletedMinor = await _sumCompletedRefundMinorInTxn(
        txn,
        bookingId: bookingId,
      );
      if (preCompletedMinor > 0x7FFFFFFFFFFFFFFF - refundAmountMinor ||
          preCompletedMinor + refundAmountMinor > originalPaidMinor) {
        throw const TicketsLocalException(
          Failure(
            type: FailureType.conflict,
            code: 'completed_refund_exceeds_paid',
          ),
        );
      }

      final transitionedRows = await txn.update(
        DbTables.ticketCancellations,
        <String, Object?>{
          TicketCancellationsCols.refundStatus: 'refund_completed_demo',
        },
        where:
            '${TicketCancellationsCols.id} = ? AND ${TicketCancellationsCols.refundStatus} = ?',
        whereArgs: <Object?>[cancellationId, 'refund_pending_demo'],
      );
      if (transitionedRows != 1) {
        throw const TicketsLocalException(
          Failure(type: FailureType.conflict, code: 'refund_status_conflict'),
        );
      }

      final postCompletedMinor = await _sumCompletedRefundMinorInTxn(
        txn,
        bookingId: bookingId,
      );
      final aggregateResult = AggregateRefundStatusCalculator.calculate(
        originalPaidMinor: originalPaidMinor,
        completedRefundMinor: postCompletedMinor,
      );
      final updatedPaymentStatus = aggregateResult.fold(
        (Failure failure) => throw TicketsLocalException(failure),
        (BookingPaymentStatus value) => value,
      );

      await txn.update(
        DbTables.bookings,
        <String, Object?>{
          BookingsCols.paymentStatus: _paymentStatusToDb(updatedPaymentStatus),
          BookingsCols.updatedAt: nowUtcMs,
        },
        where: '${BookingsCols.id} = ?',
        whereArgs: <Object?>[bookingId],
      );

      if (onBeforeRefundNotification != null) {
        await onBeforeRefundNotification!(txn);
      }

      await _insertRefundCompletedNotificationInTxn(
        txn,
        userId: trimmedUserId,
        cancellationId: cancellationId,
        ticketNumber: resolvedTicketNumber,
        refundAmountMinor: refundAmountMinor,
        createdAtUtcMs: nowUtcMs,
      );

      return DemoRefundCompletionResultEntity(
        ticketNumber: resolvedTicketNumber,
        bookingNumber: bookingNumber,
        refundPercentage: refundPercentage,
        refundAmountMinor: refundAmountMinor,
        refundStatus: TicketRefundStatus.refundCompletedDemo,
        bookingPaymentStatus: updatedPaymentStatus,
        bookingCompletedRefundMinor: postCompletedMinor,
        bookingOriginalPaidMinor: originalPaidMinor,
        cancelledAt: DateTime.fromMillisecondsSinceEpoch(
          cancelledAtUtcMs,
          isUtc: true,
        ).toLocal(),
        completedAt: DateTime.fromMillisecondsSinceEpoch(
          nowUtcMs,
          isUtc: true,
        ).toLocal(),
      );
    });
  }

  Future<_TicketCancellationContext> _loadCancellationContext(
    DatabaseExecutor executor, {
    required String authenticatedUserId,
    required String ticketNumber,
    required bool allowRevokedPreviewCheck,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    final trimmedTicketNumber = ticketNumber.trim();
    if (trimmedUserId.isEmpty) {
      throw const TicketsLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }
    if (trimmedTicketNumber.isEmpty) {
      throw const TicketsLocalException(
        Failure(type: FailureType.validation, code: 'ticket_number_required'),
      );
    }

    final rows = await executor.rawQuery(
      '''
      SELECT
        t.${TicketsCols.id} AS ticket_id,
        t.${TicketsCols.bookingId} AS booking_id,
        t.${TicketsCols.ticketNumber},
        t.${TicketsCols.status} AS ticket_status,
        t.${TicketsCols.originalTicketPriceMinor},
        b.${BookingsCols.bookingNumber},
        b.${BookingsCols.bookingType},
        b.${BookingsCols.bookingStatus},
        b.${BookingsCols.paymentStatus},
        b.${BookingsCols.totalAmountMinor},
        EXISTS (
          SELECT 1
          FROM ${DbTables.ticketCancellations} tc
          WHERE tc.${TicketCancellationsCols.ticketId} = t.${TicketsCols.id}
        ) AS has_cancellation_row,
        EXISTS (
          SELECT 1
          FROM ${DbTables.ticketExchangeHistory} teh
          WHERE teh.${TicketExchangeHistoryCols.newTicketId} = t.${TicketsCols.id}
        ) AS is_transferred_replacement,
        EXISTS (
          SELECT 1
          FROM ${DbTables.ticketExchangeRequests} ter
          WHERE ter.${TicketExchangeRequestsCols.ticketId} = t.${TicketsCols.id}
            AND ter.${TicketExchangeRequestsCols.status} IN ('pending', 'approved')
        ) AS has_active_ticket_flex
      FROM ${DbTables.tickets} t
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      WHERE t.${TicketsCols.ticketNumber} = ?
        AND t.${TicketsCols.ownerUserId} = ?
      LIMIT 1
      ''',
      <Object?>[trimmedTicketNumber, trimmedUserId],
    );

    if (rows.isEmpty) {
      throw const TicketsLocalException(
        Failure(type: FailureType.notFound, code: 'ticket_not_found'),
      );
    }

    final row = rows.first;
    final ticketStatus = GuestTicketModel.parseTicketStatus(
      row['ticket_status']! as String,
    );
    if (allowRevokedPreviewCheck &&
        ticketStatus == TicketStatus.revokedExchanged) {
      throw const TicketsLocalException(
        Failure(type: FailureType.notEligible, code: 'ticket_revoked_exchanged'),
      );
    }

    final ticketId = row['ticket_id']! as String;
    final bookingType = GuestTicketModel.parseBookingType(
      row[BookingsCols.bookingType]! as String,
    );

    final legRows = await executor.rawQuery(
      '''
      SELECT
        tl.${TicketLegsCols.id} AS ticket_leg_id,
        tl.${TicketLegsCols.legOrder},
        tl.${TicketLegsCols.boardingStatus},
        bp.${BookingPassengersCols.seatId} AS passenger_seat_id,
        bp.${BookingPassengersCols.tripId} AS passenger_trip_id,
        tr.${TripsCols.departureAt},
        op.${BusOperatorsCols.cancellationPolicyJson}
      FROM ${DbTables.ticketLegs} tl
      INNER JOIN ${DbTables.bookingLegs} bl
        ON bl.${BookingLegsCols.id} = tl.${TicketLegsCols.bookingLegId}
      INNER JOIN ${DbTables.bookingPassengers} bp
        ON bp.${BookingPassengersCols.id} = tl.${TicketLegsCols.bookingPassengerId}
      INNER JOIN ${DbTables.trips} tr
        ON tr.${TripsCols.id} = bl.${BookingLegsCols.tripId}
      INNER JOIN ${DbTables.busOperators} op
        ON op.${BusOperatorsCols.id} = tr.${TripsCols.operatorId}
      WHERE tl.${TicketLegsCols.ticketId} = ?
      ORDER BY tl.${TicketLegsCols.legOrder} ASC
      ''',
      <Object?>[ticketId],
    );

    if (legRows.isEmpty) {
      throw const TicketsLocalException(
        Failure(type: FailureType.notEligible, code: 'missing_journey_legs'),
      );
    }

    final legs = legRows
        .map(
          (Map<String, Object?> legRow) => _TicketCancellationLegRow(
            ticketLegId: legRow['ticket_leg_id']! as String,
            legOrder: legRow[TicketLegsCols.legOrder]! as int,
            boardingStatusRaw: legRow[TicketLegsCols.boardingStatus]! as String,
            seatId: legRow['passenger_seat_id']! as String,
            tripId: legRow['passenger_trip_id']! as String,
            departureAtUtcMs: legRow[TripsCols.departureAt]! as int,
            cancellationPolicyJson:
                legRow[BusOperatorsCols.cancellationPolicyJson] as String?,
          ),
        )
        .toList(growable: false);

    final expectedLegCount = bookingType == BookingType.connecting ? 2 : 1;
    if (legs.length != expectedLegCount) {
      throw const TicketsLocalException(
        Failure(type: FailureType.notEligible, code: 'incomplete_journey_legs'),
      );
    }

    _TicketCancellationLegRow? leg1;
    final seenOrders = <int>{};
    for (final leg in legs) {
      if (!seenOrders.add(leg.legOrder)) {
        throw const TicketsLocalException(
          Failure(type: FailureType.validation, code: 'duplicate_leg_order'),
        );
      }
      if (leg.legOrder == 1) {
        leg1 = leg;
      }
    }
    if (leg1 == null) {
      throw const TicketsLocalException(
        Failure(type: FailureType.notEligible, code: 'missing_leg_1'),
      );
    }

    final policyResult = CancellationPolicyCalculator.parsePolicyJson(
      leg1.cancellationPolicyJson,
    );
    final policyConfig = policyResult.fold(
      (Failure failure) => throw TicketsLocalException(failure),
      (TicketCancellationPolicyConfig config) => config,
    );

    final originalTicketPriceMinor =
        row[TicketsCols.originalTicketPriceMinor]! as int;
    if (originalTicketPriceMinor < 0) {
      throw const TicketsLocalException(
        Failure(type: FailureType.validation, code: 'invalid_ticket_price'),
      );
    }

    return _TicketCancellationContext(
      ticketId: ticketId,
      bookingId: row['booking_id']! as String,
      ticketNumber: row[TicketsCols.ticketNumber]! as String,
      bookingNumber: row[BookingsCols.bookingNumber]! as String,
      bookingType: bookingType,
      ticketStatus: ticketStatus,
      bookingStatus: GuestTicketModel.parseBookingStatus(
        row[BookingsCols.bookingStatus]! as String,
      ),
      bookingTotalAmountMinor: row[BookingsCols.totalAmountMinor]! as int,
      originalTicketPriceMinor: originalTicketPriceMinor,
      hasCancellationRow: (row['has_cancellation_row'] as int? ?? 0) == 1,
      isTransferredReplacement:
          (row['is_transferred_replacement'] as int? ?? 0) == 1,
      hasActiveTicketFlex: (row['has_active_ticket_flex'] as int? ?? 0) == 1,
      leg1DepartureAtUtcMs: leg1.departureAtUtcMs,
      leg1PolicyJson: leg1.cancellationPolicyJson,
      policyConfig: policyConfig,
      legs: legs,
    );
  }

  CancellationIneligibilityReason? _resolveIneligibilityReason({
    required _TicketCancellationContext context,
    required int nowUtcMs,
  }) {
    if (context.hasCancellationRow ||
        context.ticketStatus == TicketStatus.cancelled) {
      return CancellationIneligibilityReason.alreadyCancelled;
    }
    if (context.ticketStatus != TicketStatus.issued) {
      return CancellationIneligibilityReason.ticketNotIssued;
    }
    if (context.bookingStatus != BookingStatus.confirmed &&
        context.bookingStatus != BookingStatus.partiallyCancelled) {
      return CancellationIneligibilityReason.bookingNotActive;
    }
    if (context.isTransferredReplacement) {
      return CancellationIneligibilityReason.transferredReplacementTicket;
    }
    if (context.hasActiveTicketFlex) {
      return CancellationIneligibilityReason.activeTicketFlexRequest;
    }
    if (context.legs.any((_TicketCancellationLegRow l) => !l.isPending)) {
      return CancellationIneligibilityReason.ticketNotIssued;
    }
    if (context.leg1DepartureAtUtcMs <= nowUtcMs) {
      return CancellationIneligibilityReason.departurePassed;
    }
    return null;
  }

  Failure? _resolveCancellationBlockingFailure({
    required _TicketCancellationContext context,
    required int nowUtcMs,
  }) {
    final reason = _resolveIneligibilityReason(
      context: context,
      nowUtcMs: nowUtcMs,
    );
    if (reason == null) {
      return null;
    }
    return switch (reason) {
      CancellationIneligibilityReason.alreadyCancelled => const Failure(
        type: FailureType.conflict,
        code: 'ticket_already_cancelled',
      ),
      CancellationIneligibilityReason.activeTicketFlexRequest => const Failure(
        type: FailureType.conflict,
        code: 'active_ticket_flex_exists',
      ),
      CancellationIneligibilityReason.transferredReplacementTicket =>
        const Failure(
          type: FailureType.notEligible,
          code: 'transferred_ticket_non_cancellable',
        ),
      CancellationIneligibilityReason.bookingNotActive => const Failure(
        type: FailureType.notEligible,
        code: 'booking_not_active',
      ),
      CancellationIneligibilityReason.departurePassed => const Failure(
        type: FailureType.notEligible,
        code: 'cancellation_departure_passed',
      ),
      CancellationIneligibilityReason.missingLegs => const Failure(
        type: FailureType.notEligible,
        code: 'missing_journey_legs',
      ),
      CancellationIneligibilityReason.ticketNotIssued => const Failure(
        type: FailureType.notEligible,
        code: 'ticket_not_issued',
      ),
    };
  }

  String? _normalizeCancellationReason(String? reason) {
    final trimmed = reason?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    if (trimmed.length > _maxCancellationReasonLength) {
      throw const TicketsLocalException(
        Failure(type: FailureType.validation, code: 'cancellation_reason_too_long'),
      );
    }
    return trimmed;
  }

  Future<int> _resolveOriginalPaidMinorForCancel(
    Transaction txn, {
    required String bookingId,
    required int bookingTotalAmountMinor,
  }) async {
    final paymentRows = await txn.query(
      DbTables.demoPayments,
      columns: const <String>[DemoPaymentsCols.amountMinor],
      where:
          '${DemoPaymentsCols.bookingId} = ? AND ${DemoPaymentsCols.status} = ?',
      whereArgs: <Object?>[bookingId, 'success'],
    );
    if (paymentRows.isEmpty) {
      return bookingTotalAmountMinor;
    }
    if (paymentRows.length > 1) {
      throw const TicketsLocalException(
        Failure(
          type: FailureType.conflict,
          code: 'multiple_successful_payments',
        ),
      );
    }
    final paidMinor = paymentRows.first[DemoPaymentsCols.amountMinor]! as int;
    if (paidMinor != bookingTotalAmountMinor) {
      throw const TicketsLocalException(
        Failure(type: FailureType.conflict, code: 'payment_amount_mismatch'),
      );
    }
    return paidMinor;
  }

  Future<int> _sumCompletedRefundMinorInTxn(
    Transaction txn, {
    required String bookingId,
  }) async {
    final rows = await txn.rawQuery(
      '''
      SELECT COALESCE(SUM(${TicketCancellationsCols.refundAmountMinor}), 0) AS total_completed
      FROM ${DbTables.ticketCancellations}
      WHERE ${TicketCancellationsCols.bookingId} = ?
        AND ${TicketCancellationsCols.refundStatus} = ?
      ''',
      <Object?>[bookingId, 'refund_completed_demo'],
    );
    return (rows.first['total_completed'] as int?) ?? 0;
  }

  Future<void> _insertCancellationNotificationInTxn(
    Transaction txn, {
    required String userId,
    required String cancellationId,
    required String ticketNumber,
    required int refundPercentage,
    required int refundAmountMinor,
    required TicketRefundStatus refundStatus,
    required int createdAtUtcMs,
  }) async {
    final formattedBdt = _formatBdtMinorForNotification(refundAmountMinor);
    final isZeroRefund = refundStatus == TicketRefundStatus.noRefundApplicable;
    final messageEn = isZeroRefund
        ? 'Ticket $ticketNumber was cancelled. No demo refund applies under the 0% late cancellation tier.'
        : 'Ticket $ticketNumber was cancelled. Estimated $refundPercentage% demo refund of $formattedBdt is pending demo completion.';
    final messageBn = isZeroRefund
        ? 'টিকিট $ticketNumber বাতিল করা হয়েছে। ০% নীতিমালা অনুযায়ী কোনো ডেমো রিফান্ড প্রযোজ্য নয়।'
        : 'টিকিট $ticketNumber বাতিল করা হয়েছে। $refundPercentage% হারে $formattedBdt ডেমো রিফান্ড প্রক্রিয়াধীন রয়েছে।';

    await txn.insert(DbTables.notifications, <String, Object?>{
      NotificationsCols.id: _uuid.v4(),
      NotificationsCols.userId: userId,
      NotificationsCols.titleEn: 'Ticket Cancelled (Demo)',
      NotificationsCols.titleBn: 'টিকিট বাতিল হয়েছে (ডেমো)',
      NotificationsCols.messageEn: messageEn,
      NotificationsCols.messageBn: messageBn,
      NotificationsCols.category: 'cancellation',
      NotificationsCols.isRead: 0,
      NotificationsCols.relatedRecordType: 'ticket_cancellation',
      NotificationsCols.relatedRecordId: cancellationId,
      NotificationsCols.createdAt: createdAtUtcMs,
    });
  }

  Future<void> _insertRefundCompletedNotificationInTxn(
    Transaction txn, {
    required String userId,
    required String cancellationId,
    required String ticketNumber,
    required int refundAmountMinor,
    required int createdAtUtcMs,
  }) async {
    final formattedBdt = _formatBdtMinorForNotification(refundAmountMinor);
    await txn.insert(DbTables.notifications, <String, Object?>{
      NotificationsCols.id: _uuid.v4(),
      NotificationsCols.userId: userId,
      NotificationsCols.titleEn: 'Demo Refund Completed',
      NotificationsCols.titleBn: 'ডেমো রিফান্ড সম্পন্ন হয়েছে',
      NotificationsCols.messageEn:
          'Simulated demo refund of $formattedBdt for ticket $ticketNumber is marked as completed.',
      NotificationsCols.messageBn:
          'টিকিট $ticketNumber-এর জন্য $formattedBdt ডেমো রিফান্ড সম্পন্ন হিসেবে চিহ্নিত হয়েছে।',
      NotificationsCols.category: 'cancellation',
      NotificationsCols.isRead: 0,
      NotificationsCols.relatedRecordType: 'ticket_cancellation',
      NotificationsCols.relatedRecordId: cancellationId,
      NotificationsCols.createdAt: createdAtUtcMs,
    });
  }

  static String _formatBdtMinorForNotification(int amountMinor) {
    final whole = amountMinor ~/ 100;
    final poisha = amountMinor % 100;
    if (poisha == 0) {
      return '৳$whole';
    }
    final poishaStr = poisha.toString().padLeft(2, '0');
    return '৳$whole.$poishaStr';
  }

  static String _refundStatusToDb(TicketRefundStatus status) => switch (status) {
    TicketRefundStatus.refundPendingDemo => 'refund_pending_demo',
    TicketRefundStatus.refundCompletedDemo => 'refund_completed_demo',
    TicketRefundStatus.noRefundApplicable => 'no_refund_applicable',
  };

  static String _bookingStatusToDb(BookingStatus status) => switch (status) {
    BookingStatus.pendingPayment => 'pending_payment',
    BookingStatus.paymentFailed => 'payment_failed',
    BookingStatus.paymentCancelled => 'payment_cancelled',
    BookingStatus.confirmed => 'confirmed',
    BookingStatus.cancelled => 'cancelled',
    BookingStatus.partiallyCancelled => 'partially_cancelled',
  };

  static String _paymentStatusToDb(BookingPaymentStatus status) =>
      switch (status) {
        BookingPaymentStatus.pending => 'pending',
        BookingPaymentStatus.paid => 'paid',
        BookingPaymentStatus.partiallyRefundedDemo => 'partially_refunded_demo',
        BookingPaymentStatus.refundedDemo => 'refunded_demo',
      };
}

class _TicketCancellationLegRow {
  const _TicketCancellationLegRow({
    required this.ticketLegId,
    required this.legOrder,
    required this.boardingStatusRaw,
    required this.seatId,
    required this.tripId,
    required this.departureAtUtcMs,
    this.cancellationPolicyJson,
  });

  final String ticketLegId;
  final int legOrder;
  final String boardingStatusRaw;
  final String seatId;
  final String tripId;
  final int departureAtUtcMs;
  final String? cancellationPolicyJson;

  bool get isPending => boardingStatusRaw == 'pending';
}

class _TicketCancellationContext {
  const _TicketCancellationContext({
    required this.ticketId,
    required this.bookingId,
    required this.ticketNumber,
    required this.bookingNumber,
    required this.bookingType,
    required this.ticketStatus,
    required this.bookingStatus,
    required this.bookingTotalAmountMinor,
    required this.originalTicketPriceMinor,
    required this.hasCancellationRow,
    required this.isTransferredReplacement,
    required this.hasActiveTicketFlex,
    required this.leg1DepartureAtUtcMs,
    required this.leg1PolicyJson,
    required this.policyConfig,
    required this.legs,
  });

  final String ticketId;
  final String bookingId;
  final String ticketNumber;
  final String bookingNumber;
  final BookingType bookingType;
  final TicketStatus ticketStatus;
  final BookingStatus bookingStatus;
  final int bookingTotalAmountMinor;
  final int originalTicketPriceMinor;
  final bool hasCancellationRow;
  final bool isTransferredReplacement;
  final bool hasActiveTicketFlex;
  final int leg1DepartureAtUtcMs;
  final String? leg1PolicyJson;
  final TicketCancellationPolicyConfig policyConfig;
  final List<_TicketCancellationLegRow> legs;
}
