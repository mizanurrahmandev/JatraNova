import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_direct_seat_hold_usecase.dart';
import 'package:jatra_nova/features/booking/domain/validators/seat_hold_input_validator.dart';

@Injectable(as: IAcquireDirectSeatHoldUsecase)
class AcquireDirectSeatHoldUsecaseImpl
    implements IAcquireDirectSeatHoldUsecase {
  AcquireDirectSeatHoldUsecaseImpl(this._repository, this._holdOwnerProvider);

  final IBookingRepository _repository;
  final IBookingHoldOwnerProvider _holdOwnerProvider;

  @override
  Future<Either<Failure, TripSeatMapEntity>> call({
    required String tripId,
    required List<String> seatIds,
  }) async {
    final trimmedTripId = tripId.trim();
    if (trimmedTripId.isEmpty) {
      return const Left<Failure, TripSeatMapEntity>(
        Failure(type: FailureType.validation, code: 'invalid_trip'),
      );
    }

    final seatsResult = SeatHoldInputValidator.normalizeAndValidateSeatIds(
      seatIds,
    );
    final List<String>? normalizedSeatIds = seatsResult.fold(
      (_) => null,
      (ids) => ids,
    );
    if (normalizedSeatIds == null) {
      return Left<Failure, TripSeatMapEntity>(
        seatsResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    final ownerResult = await _holdOwnerProvider.resolveOwnerForWrite();
    final SeatHoldOwner? owner = ownerResult.fold((_) => null, (o) => o);
    if (owner == null) {
      return Left<Failure, TripSeatMapEntity>(
        ownerResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    return _repository.acquireDirectSeatHolds(
      tripId: trimmedTripId,
      seatIds: normalizedSeatIds,
      owner: owner,
    );
  }
}
