import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';

enum SearchResultsStatus { initial, loading, loaded, failure }

class SearchResultsState extends Equatable {
  const SearchResultsState({
    this.status = SearchResultsStatus.initial,
    this.criteria,
    this.allResults = const <SearchResultItem>[],
    this.filteredResults = const <SearchResultItem>[],
    this.journeyMode = SearchJourneyMode.direct,
    this.filterOptions = const SearchFilterOptions(
      journeyMode: SearchJourneyMode.direct,
    ),
    this.failure,
  });

  final SearchResultsStatus status;
  final SearchCriteria? criteria;
  final List<SearchResultItem> allResults;
  final List<SearchResultItem> filteredResults;
  final SearchJourneyMode journeyMode;
  final SearchFilterOptions filterOptions;
  final Failure? failure;

  /// True only when a valid Direct search completed with zero direct journeys.
  bool get canShowTransitDiscovery {
    final activeCriteria = criteria;
    if (status != SearchResultsStatus.loaded || failure != null) {
      return false;
    }
    if (activeCriteria == null ||
        activeCriteria.originStop.id.trim().isEmpty ||
        activeCriteria.destinationStop.id.trim().isEmpty ||
        activeCriteria.originStop.id == activeCriteria.destinationStop.id ||
        !activeCriteria.passengers.isValid) {
      return false;
    }
    if (journeyMode != SearchJourneyMode.direct) {
      return false;
    }
    return allResults.where((SearchResultItem item) => !item.isConnecting).isEmpty &&
        filteredResults.isEmpty;
  }

  SearchResultsState copyWith({
    SearchResultsStatus? status,
    SearchCriteria? criteria,
    List<SearchResultItem>? allResults,
    List<SearchResultItem>? filteredResults,
    SearchJourneyMode? journeyMode,
    SearchFilterOptions? filterOptions,
    Failure? Function()? failure,
  }) {
    return SearchResultsState(
      status: status ?? this.status,
      criteria: criteria ?? this.criteria,
      allResults: allResults ?? this.allResults,
      filteredResults: filteredResults ?? this.filteredResults,
      journeyMode: journeyMode ?? this.journeyMode,
      filterOptions: filterOptions ?? this.filterOptions,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    criteria,
    allResults,
    filteredResults,
    journeyMode,
    filterOptions,
    failure,
  ];
}
