import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';

/// Use case contract for deleting a Saved Passenger owned by the active
/// authenticated user.
abstract class IDeleteSavedPassengerUsecase {
  Future<Either<Failure, Unit>> call(String passengerId);
}
