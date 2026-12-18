import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/features/search/domain/repositories/i_search_repository.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_search_buses_usecase.dart';

@Injectable(as: ISearchBusesUsecase)
class SearchBusesUsecaseImpl implements ISearchBusesUsecase {
  SearchBusesUsecaseImpl(this._repository);

  final ISearchRepository _repository;

  @override
  Future<Either<Failure, List<SearchResultItem>>> call({
    required SearchCriteria criteria,
    required String languageCode,
    SearchJourneyMode journeyMode = SearchJourneyMode.all,
  }) {
    return _repository.searchTrips(
      criteria: criteria,
      languageCode: languageCode,
      journeyMode: journeyMode,
    );
  }
}
