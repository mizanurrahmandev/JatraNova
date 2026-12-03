import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';

/// Contract for loading full point-to-point trip and operator policy details.
abstract class IGetTripDetailsUsecase {
  Future<Either<Failure, TripDetailsEntity>> call({
    required String tripId,
    required String languageCode,
  });
}
