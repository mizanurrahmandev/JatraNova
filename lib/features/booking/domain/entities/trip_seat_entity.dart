import 'package:equatable/equatable.dart';

/// Presentation-safe seat availability status derived from SQLite `trip_seats`
/// using lazy-expiry rules (`hold_expiry <= nowUtcMs` is treated as available).
enum SeatAvailabilityStatus {
  available,
  blocked,
  booked,
  heldBySelf,
  heldByOther,
}

/// Presentation-safe entity for a single seat on a point-to-point trip.
///
/// Intentionally excludes raw `holdUserId`, `holdSessionId`, and `bookingId` so
/// identity/session internals never leak to UI layers.
class TripSeatEntity extends Equatable {
  const TripSeatEntity({
    required this.id,
    required this.tripId,
    required this.seatNumber,
    this.seatClass,
    required this.status,
    this.holdExpiry,
  });

  final String id;
  final String tripId;
  final String seatNumber;
  final String? seatClass;
  final SeatAvailabilityStatus status;

  /// Active hold expiry (`DateTime`) exposed only when [status] is
  /// [SeatAvailabilityStatus.heldBySelf].
  final DateTime? holdExpiry;

  bool get isSelectable =>
      status == SeatAvailabilityStatus.available ||
      status == SeatAvailabilityStatus.heldBySelf;

  @override
  List<Object?> get props => <Object?>[
    id,
    tripId,
    seatNumber,
    seatClass,
    status,
    holdExpiry,
  ];
}

/// Complete seat map and summary for a single trip.
class TripSeatMapEntity extends Equatable {
  const TripSeatMapEntity({
    required this.tripId,
    required this.seats,
    this.activeHoldExpiry,
  });

  final String tripId;
  final List<TripSeatEntity> seats;

  /// Preserved active hold expiry (`DateTime`) for seats currently held by the
  /// active caller on this trip, if any.
  final DateTime? activeHoldExpiry;

  int get availableCount => seats
      .where((TripSeatEntity s) => s.status == SeatAvailabilityStatus.available)
      .length;

  int get heldBySelfCount => seats
      .where(
        (TripSeatEntity s) => s.status == SeatAvailabilityStatus.heldBySelf,
      )
      .length;

  @override
  List<Object?> get props => <Object?>[tripId, seats, activeHoldExpiry];
}

/// Result of acquiring holds across both legs of a same-operator Connecting
/// Journey inside one atomic SQLite transaction.
class ConnectingSeatHoldResultEntity extends Equatable {
  const ConnectingSeatHoldResultEntity({
    required this.leg1SeatMap,
    required this.leg2SeatMap,
    required this.sharedHoldExpiry,
  });

  final TripSeatMapEntity leg1SeatMap;
  final TripSeatMapEntity leg2SeatMap;
  final DateTime sharedHoldExpiry;

  @override
  List<Object?> get props => <Object?>[
    leg1SeatMap,
    leg2SeatMap,
    sharedHoldExpiry,
  ];
}

/// Target specification for ownership-safe seat hold release.
///
/// When [seatIds] is `null`, all active holds owned by the current caller on
/// [tripId] are released.
class SeatHoldReleaseTarget extends Equatable {
  const SeatHoldReleaseTarget({required this.tripId, this.seatIds});

  final String tripId;
  final List<String>? seatIds;

  @override
  List<Object?> get props => <Object?>[tripId, seatIds];
}
