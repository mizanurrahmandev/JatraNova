import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';

abstract class IResetDemoTrackingUsecase {
  Future<Either<Failure, JourneyTrackingEntity>> call({
    required String ticketNumber,
    required String languageCode,
  });
}
