import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';

/// Contract for ownership-safe release of one or more held seats across direct
/// or connecting trips.
abstract class IReleaseSeatHoldsUsecase {
  Future<Either<Failure, Unit>> call({
    required List<SeatHoldReleaseTarget> targets,
  });

  /// Releases holds owned by [previousUserId] during an authenticated-to-guest
  /// checkout transition (`Phase 2.4C Decision 2`).
  Future<Either<Failure, Unit>> releaseAuthenticatedHoldsOnTransition({
    required List<SeatHoldReleaseTarget> targets,
    required String previousUserId,
  });
}
