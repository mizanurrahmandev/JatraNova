import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/tickets/data/models/guest_ticket_model.dart';
import 'package:sqflite/sqflite.dart';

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

abstract class ITicketsLocalDataSource {
  /// Queries SQLite for a single ticket matching **both** [ticketNumber] and
  /// canonical [normalizedMobile] on the same `tickets` row.
  Future<GuestTicketLookupRecord?> lookupTicketByNumberAndMobile({
    required String ticketNumber,
    required String normalizedMobile,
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
}

@LazySingleton(as: ITicketsLocalDataSource)
class TicketsLocalDataSourceImpl implements ITicketsLocalDataSource {
  TicketsLocalDataSourceImpl(this._database);

  final Database _database;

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

  Future<List<GuestTicketLegModel>> _fetchTicketLegs({
    required String ticketId,
    required String languageCode,
  }) async {
    final legRows = await _database.rawQuery(
      '''
      SELECT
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
      FROM ${DbTables.ticketLegs} tl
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
}
