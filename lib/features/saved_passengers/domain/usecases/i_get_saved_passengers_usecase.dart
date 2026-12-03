import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';

/// Use case contract for retrieving all Saved Passengers owned by the active
/// authenticated user.
abstract class IGetSavedPassengersUsecase {
  Future<Either<Failure, List<SavedPassengerEntity>>> call();
}
