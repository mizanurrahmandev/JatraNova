import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';

/// Contract for loading validated two-leg same-operator Connecting Journey
/// details and transfer instructions.
abstract class IGetConnectionDetailsUsecase {
  Future<Either<Failure, ConnectionDetailsEntity>> call({
    required String leg1TripId,
    required String leg2TripId,
    required String languageCode,
  });
}
