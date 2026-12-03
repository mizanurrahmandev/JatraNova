import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_verify_seat_holds_usecase.dart';
import 'package:jatra_nova/features/booking/domain/validators/seat_hold_input_validator.dart';

@Injectable(as: IVerifySeatHoldsUsecase)
class VerifySeatHoldsUsecaseImpl implements IVerifySeatHoldsUsecase {
  VerifySeatHoldsUsecaseImpl(this._repository, this._holdOwnerProvider);

  final IBookingRepository _repository;
  final IBookingHoldOwnerProvider _holdOwnerProvider;

  @override
  Future<Either<Failure, DateTime>> call({
    required Map<String, List<String>> seatsByTrip,
  }) async {
    if (seatsByTrip.isEmpty) {
      return const Left<Failure, DateTime>(
        Failure(type: FailureType.validation, code: 'invalid_trip'),
      );
    }

    final normalizedMap = <String, List<String>>{};
    for (final entry in seatsByTrip.entries) {
      final tripId = entry.key.trim();
      if (tripId.isEmpty) {
        return const Left<Failure, DateTime>(
          Failure(type: FailureType.validation, code: 'invalid_trip'),
        );
      }
      final seatsResult = SeatHoldInputValidator.normalizeAndValidateSeatIds(
        entry.value,
      );
      final List<String>? normalizedSeats = seatsResult.fold(
        (_) => null,
        (ids) => ids,
      );
      if (normalizedSeats == null) {
        return Left<Failure, DateTime>(
          seatsResult.fold((f) => f, (_) => throw StateError('Unreachable')),
        );
      }
      normalizedMap[tripId] = normalizedSeats;
    }

    final callerOwner = _holdOwnerProvider.resolveOwnerForRead();
    if (callerOwner == null) {
      return const Left<Failure, DateTime>(
        Failure(type: FailureType.holdExpired, code: 'hold_expired'),
      );
    }

    return _repository.verifyActiveSeatHolds(
      seatsByTrip: Map<String, List<String>>.unmodifiable(normalizedMap),
      owner: callerOwner,
    );
  }
}
