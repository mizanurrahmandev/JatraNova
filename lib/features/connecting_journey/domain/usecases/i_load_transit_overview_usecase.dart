import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/connecting_journey/domain/entities/transit_discovery_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';

/// Loads stop options and live same-operator connecting (Transit) schedules
/// through existing Search domain contracts.
abstract class ILoadTransitOverviewUsecase {
  Future<Either<Failure, TransitDiscoveryResult>> call({
    required String languageCode,
    SearchCriteria? criteria,
  });
}
