import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_details_usecase.dart';

@Injectable(as: IGetTripDetailsUsecase)
class GetTripDetailsUsecaseImpl implements IGetTripDetailsUsecase {
  GetTripDetailsUsecaseImpl(this._repository);

  final IBookingRepository _repository;

  @override
  Future<Either<Failure, TripDetailsEntity>> call({
    required String tripId,
    required String languageCode,
  }) {
    final trimmedTripId = tripId.trim();
    if (trimmedTripId.isEmpty) {
      return Future<Either<Failure, TripDetailsEntity>>.value(
        const Left<Failure, TripDetailsEntity>(
          Failure(type: FailureType.validation, code: 'invalid_trip'),
        ),
      );
    }
    return _repository.getTripDetails(
      tripId: trimmedTripId,
      languageCode: languageCode,
    );
  }
}
