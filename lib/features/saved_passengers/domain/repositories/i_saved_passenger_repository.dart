import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';

/// Domain repository contract for user-owned Saved Passengers CRUD.
abstract class ISavedPassengerRepository {
  Future<Either<Failure, List<SavedPassengerEntity>>> getSavedPassengers({
    required String userId,
  });

  Future<Either<Failure, SavedPassengerEntity>> getSavedPassengerById({
    required String id,
    required String userId,
  });

  Future<Either<Failure, SavedPassengerEntity>> addSavedPassenger({
    required String userId,
    required String fullName,
    String? displayName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  });

  Future<Either<Failure, SavedPassengerEntity>> updateSavedPassenger({
    required String id,
    required String userId,
    required String fullName,
    String? displayName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  });

  Future<Either<Failure, Unit>> deleteSavedPassenger({
    required String id,
    required String userId,
  });
}
