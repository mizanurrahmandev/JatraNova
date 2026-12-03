import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_seat_map_usecase.dart';

@Injectable(as: IGetTripSeatMapUsecase)
class GetTripSeatMapUsecaseImpl implements IGetTripSeatMapUsecase {
  GetTripSeatMapUsecaseImpl(this._repository, this._holdOwnerProvider);

  final IBookingRepository _repository;
  final IBookingHoldOwnerProvider _holdOwnerProvider;

  @override
  Future<Either<Failure, TripSeatMapEntity>> call({required String tripId}) {
    final trimmedTripId = tripId.trim();
    if (trimmedTripId.isEmpty) {
      return Future<Either<Failure, TripSeatMapEntity>>.value(
        const Left<Failure, TripSeatMapEntity>(
          Failure(type: FailureType.validation, code: 'invalid_trip'),
        ),
      );
    }

    return _repository.getTripSeatMap(
      tripId: trimmedTripId,
      callerOwner: _holdOwnerProvider.resolveOwnerForRead(),
    );
  }
}
