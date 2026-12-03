import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';

/// Domain repository contract for loading trip/operator/connection details
/// and performing atomic lazy-expiring seat hold operations (`BK-04`, `BK-05`).
abstract class IBookingRepository {
  /// Approved seat hold duration: 5 minutes (`300,000 ms`).
  static const int holdDurationMs = 300000;

  Future<Either<Failure, TripDetailsEntity>> getTripDetails({
    required String tripId,
    required String languageCode,
  });

  Future<Either<Failure, ConnectionDetailsEntity>> getConnectionDetails({
    required String leg1TripId,
    required String leg2TripId,
    required String languageCode,
  });

  /// Lazily clears expired holds on [tripId] inside a transaction and returns
  /// the presentation-safe seat map scoped to [callerOwner].
  Future<Either<Failure, TripSeatMapEntity>> getTripSeatMap({
    required String tripId,
    SeatHoldOwner? callerOwner,
  });

  /// Atomically acquires holds on all [seatIds] of [tripId] for [owner],
  /// preserving any existing non-expired hold expiry already held by [owner]
  /// (`BK-04`) or setting `nowUtcMs + 300000`. Rolls back completely on failure.
  Future<Either<Failure, TripSeatMapEntity>> acquireDirectSeatHolds({
    required String tripId,
    required List<String> seatIds,
    required SeatHoldOwner owner,
  });

  /// Atomically validates same-operator / hub / buffer rules across [leg1TripId]
  /// and [leg2TripId] and acquires all requested seats on both legs with one
  /// shared [owner] and one shared hold expiry inside a single transaction.
  Future<Either<Failure, ConnectingSeatHoldResultEntity>>
  acquireConnectingSeatHolds({
    required String leg1TripId,
    required List<String> leg1SeatIds,
    required String leg2TripId,
    required List<String> leg2SeatIds,
    required SeatHoldOwner owner,
  });

  /// Releases held seats on each target trip only when owned by [callerOwner].
  Future<Either<Failure, Unit>> releaseSeatHolds({
    required List<SeatHoldReleaseTarget> targets,
    SeatHoldOwner? callerOwner,
  });

  /// Lazily clears expired holds and verifies that every seat in [seatsByTrip]
  /// is still actively held by [owner], returning `FailureType.holdExpired` or
  /// `FailureType.conflict` if any seat expired or changed hands (`BK-05`).
  Future<Either<Failure, DateTime>> verifyActiveSeatHolds({
    required Map<String, List<String>> seatsByTrip,
    required SeatHoldOwner owner,
  });
}
