import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';

/// Hand-written SQLite row model for [DbTables.tripSeats].
class TripSeatModel {
  const TripSeatModel({
    required this.id,
    required this.tripId,
    required this.seatNumber,
    this.seatClass,
    required this.rawStatus,
    this.holdUserId,
    this.holdSessionId,
    this.holdExpiryUtcMs,
    this.bookingId,
  });

  factory TripSeatModel.fromMap(Map<String, Object?> map) {
    return TripSeatModel(
      id: map[TripSeatsCols.id]! as String,
      tripId: map[TripSeatsCols.tripId]! as String,
      seatNumber: map[TripSeatsCols.seatNumber]! as String,
      seatClass: map[TripSeatsCols.seatClass] as String?,
      rawStatus: map[TripSeatsCols.status]! as String,
      holdUserId: map[TripSeatsCols.holdUserId] as String?,
      holdSessionId: map[TripSeatsCols.holdSessionId] as String?,
      holdExpiryUtcMs: map[TripSeatsCols.holdExpiry] as int?,
      bookingId: map[TripSeatsCols.bookingId] as String?,
    );
  }

  final String id;
  final String tripId;
  final String seatNumber;
  final String? seatClass;
  final String rawStatus;
  final String? holdUserId;
  final String? holdSessionId;
  final int? holdExpiryUtcMs;
  final String? bookingId;

  bool isHoldExpiredAt(int nowUtcMs) =>
      rawStatus == 'held' &&
      holdExpiryUtcMs != null &&
      holdExpiryUtcMs! <= nowUtcMs;

  bool isActivelyHeldAt(int nowUtcMs) =>
      rawStatus == 'held' &&
      holdExpiryUtcMs != null &&
      holdExpiryUtcMs! > nowUtcMs;

  bool isOwnedBy(SeatHoldOwner owner) => owner.matchesRow(
    rowHoldUserId: holdUserId,
    rowHoldSessionId: holdSessionId,
  );

  /// Maps raw database fields into a presentation-safe [TripSeatEntity],
  /// treating expired holds as [SeatAvailabilityStatus.available] and stripping
  /// user/session IDs.
  TripSeatEntity toEntity({required int nowUtcMs, SeatHoldOwner? callerOwner}) {
    final SeatAvailabilityStatus mappedStatus;
    DateTime? exposedExpiry;

    switch (rawStatus) {
      case 'available':
        mappedStatus = SeatAvailabilityStatus.available;
      case 'blocked':
        mappedStatus = SeatAvailabilityStatus.blocked;
      case 'booked':
        mappedStatus = SeatAvailabilityStatus.booked;
      case 'held':
        if (isHoldExpiredAt(nowUtcMs) || holdExpiryUtcMs == null) {
          mappedStatus = SeatAvailabilityStatus.available;
        } else if (callerOwner != null && isOwnedBy(callerOwner)) {
          mappedStatus = SeatAvailabilityStatus.heldBySelf;
          exposedExpiry = DateTime.fromMillisecondsSinceEpoch(
            holdExpiryUtcMs!,
            isUtc: true,
          ).toLocal();
        } else {
          mappedStatus = SeatAvailabilityStatus.heldByOther;
        }
      default:
        mappedStatus = SeatAvailabilityStatus.blocked;
    }

    return TripSeatEntity(
      id: id,
      tripId: tripId,
      seatNumber: seatNumber,
      seatClass: seatClass,
      status: mappedStatus,
      holdExpiry: exposedExpiry,
    );
  }

  /// Deterministic seat-number comparator ordering rows first (`A1, B1, C1, D1,
  /// A2, ...`).
  static int compareSeatNumbers(TripSeatModel a, TripSeatModel b) {
    final parsedA = _parseSeatCode(a.seatNumber);
    final parsedB = _parseSeatCode(b.seatNumber);
    if (parsedA != null && parsedB != null) {
      final rowCmp = parsedA.row.compareTo(parsedB.row);
      if (rowCmp != 0) {
        return rowCmp;
      }
      final colCmp = parsedA.col.compareTo(parsedB.col);
      if (colCmp != 0) {
        return colCmp;
      }
    }
    return a.seatNumber.compareTo(b.seatNumber);
  }

  static final RegExp _seatCodeRegex = RegExp(r'^([A-Za-z]+)(\d+)$');

  static ({String col, int row})? _parseSeatCode(String code) {
    final match = _seatCodeRegex.firstMatch(code.trim());
    if (match == null) {
      return null;
    }
    final row = int.tryParse(match.group(2)!);
    if (row == null) {
      return null;
    }
    return (col: match.group(1)!.toUpperCase(), row: row);
  }
}
