import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';

/// Use case contract for loading a single Saved Passenger owned by the active
/// authenticated user.
abstract class IGetSavedPassengerByIdUsecase {
  Future<Either<Failure, SavedPassengerEntity>> call(String passengerId);
}
