import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';

abstract class ISearchRepository {
  Future<Either<Failure, List<StopEntity>>> getStops({
    required String languageCode,
  });

  Future<Either<Failure, List<SearchResultItem>>> searchTrips({
    required SearchCriteria criteria,
    required String languageCode,
    SearchJourneyMode journeyMode = SearchJourneyMode.all,
  });
}
