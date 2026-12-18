import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_search_buses_usecase.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_results_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_results_state.dart';

/// Manages bus search results, journey mode filtering, and Filter & Sort options.
@injectable
class SearchResultsBloc extends Bloc<SearchResultsEvent, SearchResultsState> {
  SearchResultsBloc(this._searchBusesUsecase)
    : super(const SearchResultsState()) {
    on<SearchResultsStarted>(_onStarted);
    on<SearchResultsRetried>(_onRetried);
    on<SearchResultsModeChanged>(_onModeChanged);
    on<SearchResultsFilterUpdated>(_onFilterUpdated);
  }

  final ISearchBusesUsecase _searchBusesUsecase;
  int _loadGeneration = 0;

  bool _isCriteriaStructurallyValid(SearchCriteria criteria) {
    return criteria.originStop.id.trim().isNotEmpty &&
        criteria.destinationStop.id.trim().isNotEmpty &&
        criteria.originStop.id != criteria.destinationStop.id &&
        criteria.passengers.isValid;
  }

  Future<void> _onStarted(
    SearchResultsStarted event,
    Emitter<SearchResultsState> emit,
  ) async {
    final filter =
        event.initialFilter ??
        const SearchFilterOptions(journeyMode: SearchJourneyMode.direct);
    await _loadResults(
      criteria: event.criteria,
      languageCode: event.languageCode,
      filterOptions: filter,
      emit: emit,
    );
  }

  Future<void> _onRetried(
    SearchResultsRetried event,
    Emitter<SearchResultsState> emit,
  ) async {
    final criteria = state.criteria;
    if (criteria == null) {
      return;
    }
    await _loadResults(
      criteria: criteria,
      languageCode: event.languageCode,
      filterOptions: state.filterOptions,
      emit: emit,
    );
  }

  Future<void> _loadResults({
    required SearchCriteria criteria,
    required String languageCode,
    required SearchFilterOptions filterOptions,
    required Emitter<SearchResultsState> emit,
  }) async {
    final generation = ++_loadGeneration;

    if (!_isCriteriaStructurallyValid(criteria)) {
      emit(
        state.copyWith(
          status: SearchResultsStatus.failure,
          criteria: criteria,
          allResults: const <SearchResultItem>[],
          filteredResults: const <SearchResultItem>[],
          journeyMode: filterOptions.journeyMode,
          filterOptions: filterOptions,
          failure: () => const Failure(
            type: FailureType.validation,
            code: 'invalid_search_criteria',
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: SearchResultsStatus.loading,
        criteria: criteria,
        allResults: const <SearchResultItem>[],
        filteredResults: const <SearchResultItem>[],
        journeyMode: filterOptions.journeyMode,
        filterOptions: filterOptions,
        failure: () => null,
      ),
    );

    final result = await _searchBusesUsecase(
      criteria: criteria,
      languageCode: languageCode,
      journeyMode: filterOptions.journeyMode,
    );
    if (generation != _loadGeneration || isClosed) {
      return;
    }

    result.fold(
      (failure) => emit(
        state.copyWith(
          status: SearchResultsStatus.failure,
          allResults: const <SearchResultItem>[],
          filteredResults: const <SearchResultItem>[],
          failure: () => failure,
        ),
      ),
      (items) => emit(
        state.copyWith(
          status: SearchResultsStatus.loaded,
          allResults: items,
          filteredResults: applySearchFiltersAndSort(
            items: items,
            journeyMode: filterOptions.journeyMode,
            options: filterOptions,
          ),
          failure: () => null,
        ),
      ),
    );
  }

  void _onModeChanged(
    SearchResultsModeChanged event,
    Emitter<SearchResultsState> emit,
  ) {
    final updatedOptions = state.filterOptions.copyWith(
      journeyMode: event.mode,
    );
    emit(
      state.copyWith(
        journeyMode: event.mode,
        filterOptions: updatedOptions,
        filteredResults: applySearchFiltersAndSort(
          items: state.allResults,
          journeyMode: event.mode,
          options: updatedOptions,
        ),
      ),
    );
  }

  void _onFilterUpdated(
    SearchResultsFilterUpdated event,
    Emitter<SearchResultsState> emit,
  ) {
    emit(
      state.copyWith(
        journeyMode: event.filterOptions.journeyMode,
        filterOptions: event.filterOptions,
        filteredResults: applySearchFiltersAndSort(
          items: state.allResults,
          journeyMode: event.filterOptions.journeyMode,
          options: event.filterOptions,
        ),
      ),
    );
  }
}
