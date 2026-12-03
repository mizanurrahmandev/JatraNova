import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_connection_details_usecase.dart';

@Injectable(as: IGetConnectionDetailsUsecase)
class GetConnectionDetailsUsecaseImpl implements IGetConnectionDetailsUsecase {
  GetConnectionDetailsUsecaseImpl(this._repository);

  final IBookingRepository _repository;

  @override
  Future<Either<Failure, ConnectionDetailsEntity>> call({
    required String leg1TripId,
    required String leg2TripId,
    required String languageCode,
  }) {
    final trimmedLeg1 = leg1TripId.trim();
    final trimmedLeg2 = leg2TripId.trim();
    if (trimmedLeg1.isEmpty ||
        trimmedLeg2.isEmpty ||
        trimmedLeg1 == trimmedLeg2) {
      return Future<Either<Failure, ConnectionDetailsEntity>>.value(
        const Left<Failure, ConnectionDetailsEntity>(
          Failure(
            type: FailureType.validation,
            code: 'invalid_connecting_journey',
          ),
        ),
      );
    }

    return _repository.getConnectionDetails(
      leg1TripId: trimmedLeg1,
      leg2TripId: trimmedLeg2,
      languageCode: languageCode,
    );
  }
}
