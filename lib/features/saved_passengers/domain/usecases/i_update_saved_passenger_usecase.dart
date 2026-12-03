import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';

/// Use case contract for updating an existing Saved Passenger owned by the
/// active authenticated user.
abstract class IUpdateSavedPassengerUsecase {
  Future<Either<Failure, SavedPassengerEntity>> call({
    required String id,
    required String fullName,
    String? displayName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  });
}
