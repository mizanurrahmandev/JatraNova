import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_connecting_seat_hold_usecase.dart';
import 'package:jatra_nova/features/booking/domain/validators/seat_hold_input_validator.dart';

@Injectable(as: IAcquireConnectingSeatHoldUsecase)
class AcquireConnectingSeatHoldUsecaseImpl
    implements IAcquireConnectingSeatHoldUsecase {
  AcquireConnectingSeatHoldUsecaseImpl(
    this._repository,
    this._holdOwnerProvider,
  );

  final IBookingRepository _repository;
  final IBookingHoldOwnerProvider _holdOwnerProvider;

  @override
  Future<Either<Failure, ConnectingSeatHoldResultEntity>> call({
    required String leg1TripId,
    required List<String> leg1SeatIds,
    required String leg2TripId,
    required List<String> leg2SeatIds,
  }) async {
    final trimmedLeg1Trip = leg1TripId.trim();
    final trimmedLeg2Trip = leg2TripId.trim();
    if (trimmedLeg1Trip.isEmpty ||
        trimmedLeg2Trip.isEmpty ||
        trimmedLeg1Trip == trimmedLeg2Trip) {
      return const Left<Failure, ConnectingSeatHoldResultEntity>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    final leg1SeatsResult = SeatHoldInputValidator.normalizeAndValidateSeatIds(
      leg1SeatIds,
    );
    final List<String>? normalizedLeg1 = leg1SeatsResult.fold(
      (_) => null,
      (ids) => ids,
    );
    if (normalizedLeg1 == null) {
      return Left<Failure, ConnectingSeatHoldResultEntity>(
        leg1SeatsResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    final leg2SeatsResult = SeatHoldInputValidator.normalizeAndValidateSeatIds(
      leg2SeatIds,
    );
    final List<String>? normalizedLeg2 = leg2SeatsResult.fold(
      (_) => null,
      (ids) => ids,
    );
    if (normalizedLeg2 == null) {
      return Left<Failure, ConnectingSeatHoldResultEntity>(
        leg2SeatsResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    if (normalizedLeg1.length != normalizedLeg2.length) {
      return const Left<Failure, ConnectingSeatHoldResultEntity>(
        Failure(
          type: FailureType.validation,
          code: 'connecting_seat_count_mismatch',
        ),
      );
    }

    final ownerResult = await _holdOwnerProvider.resolveOwnerForWrite();
    final SeatHoldOwner? owner = ownerResult.fold((_) => null, (o) => o);
    if (owner == null) {
      return Left<Failure, ConnectingSeatHoldResultEntity>(
        ownerResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    return _repository.acquireConnectingSeatHolds(
      leg1TripId: trimmedLeg1Trip,
      leg1SeatIds: normalizedLeg1,
      leg2TripId: trimmedLeg2Trip,
      leg2SeatIds: normalizedLeg2,
      owner: owner,
    );
  }
}
