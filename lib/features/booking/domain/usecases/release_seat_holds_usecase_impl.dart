import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_release_seat_holds_usecase.dart';

@Injectable(as: IReleaseSeatHoldsUsecase)
class ReleaseSeatHoldsUsecaseImpl implements IReleaseSeatHoldsUsecase {
  ReleaseSeatHoldsUsecaseImpl(this._repository, this._holdOwnerProvider);

  final IBookingRepository _repository;
  final IBookingHoldOwnerProvider _holdOwnerProvider;

  @override
  Future<Either<Failure, Unit>> call({
    required List<SeatHoldReleaseTarget> targets,
  }) async {
    final normalizedResult = _normalizeTargets(targets);
    final List<SeatHoldReleaseTarget>? normalizedTargets = normalizedResult
        .fold((_) => null, (t) => t);
    if (normalizedTargets == null) {
      return Left<Failure, Unit>(
        normalizedResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }
    if (normalizedTargets.isEmpty) {
      return const Right<Failure, Unit>(unit);
    }

    final callerOwner = _holdOwnerProvider.resolveOwnerForRead();
    return _repository.releaseSeatHolds(
      targets: normalizedTargets,
      callerOwner: callerOwner,
    );
  }

  @override
  Future<Either<Failure, Unit>> releaseAuthenticatedHoldsOnTransition({
    required List<SeatHoldReleaseTarget> targets,
    required String previousUserId,
  }) async {
    final trimmedUserId = previousUserId.trim();
    if (trimmedUserId.isEmpty) {
      return const Left<Failure, Unit>(
        Failure(type: FailureType.validation, code: 'invalid_user'),
      );
    }

    final currentOwner = _holdOwnerProvider.resolveOwnerForRead();
    if (currentOwner != null &&
        currentOwner.isAuthenticated &&
        currentOwner.userId != trimmedUserId) {
      return const Left<Failure, Unit>(
        Failure(
          type: FailureType.unauthorized,
          code: 'hold_ownership_conflict',
        ),
      );
    }

    final normalizedResult = _normalizeTargets(targets);
    final List<SeatHoldReleaseTarget>? normalizedTargets = normalizedResult
        .fold((_) => null, (t) => t);
    if (normalizedTargets == null) {
      return Left<Failure, Unit>(
        normalizedResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }
    if (normalizedTargets.isEmpty) {
      return const Right<Failure, Unit>(unit);
    }

    return _repository.releaseSeatHolds(
      targets: normalizedTargets,
      callerOwner: SeatHoldOwner.authenticated(trimmedUserId),
    );
  }

  Either<Failure, List<SeatHoldReleaseTarget>> _normalizeTargets(
    List<SeatHoldReleaseTarget> targets,
  ) {
    if (targets.isEmpty) {
      return const Right<Failure, List<SeatHoldReleaseTarget>>(
        <SeatHoldReleaseTarget>[],
      );
    }

    final normalizedTargets = <SeatHoldReleaseTarget>[];
    for (final target in targets) {
      final trimmedTripId = target.tripId.trim();
      if (trimmedTripId.isEmpty) {
        return const Left<Failure, List<SeatHoldReleaseTarget>>(
          Failure(type: FailureType.validation, code: 'invalid_trip'),
        );
      }

      List<String>? normalizedSeatIds;
      if (target.seatIds != null) {
        if (target.seatIds!.isEmpty) {
          continue;
        }
        final trimmedSeats = <String>[];
        for (final seatId in target.seatIds!) {
          final trimmedSeat = seatId.trim();
          if (trimmedSeat.isEmpty) {
            return const Left<Failure, List<SeatHoldReleaseTarget>>(
              Failure(type: FailureType.validation, code: 'invalid_seat'),
            );
          }
          trimmedSeats.add(trimmedSeat);
        }
        normalizedSeatIds = List<String>.unmodifiable(trimmedSeats.toSet());
      }

      normalizedTargets.add(
        SeatHoldReleaseTarget(
          tripId: trimmedTripId,
          seatIds: normalizedSeatIds,
        ),
      );
    }

    return Right<Failure, List<SeatHoldReleaseTarget>>(
      List<SeatHoldReleaseTarget>.unmodifiable(normalizedTargets),
    );
  }
}
