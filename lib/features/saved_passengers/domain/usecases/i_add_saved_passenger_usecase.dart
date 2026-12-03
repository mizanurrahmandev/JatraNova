import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';

/// Use case contract for creating a Saved Passenger owned by the active
/// authenticated user.
abstract class IAddSavedPassengerUsecase {
  Future<Either<Failure, SavedPassengerEntity>> call({
    required String fullName,
    String? displayName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  });
}
