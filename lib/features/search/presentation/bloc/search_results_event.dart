import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';

abstract class SearchResultsEvent extends Equatable {
  const SearchResultsEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class SearchResultsStarted extends SearchResultsEvent {
  const SearchResultsStarted({
    required this.criteria,
    required this.languageCode,
    this.initialFilter,
  });

  final SearchCriteria criteria;
  final String languageCode;
  final SearchFilterOptions? initialFilter;

  @override
  List<Object?> get props => <Object?>[criteria, languageCode, initialFilter];
}

class SearchResultsRetried extends SearchResultsEvent {
  const SearchResultsRetried({required this.languageCode});

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

class SearchResultsModeChanged extends SearchResultsEvent {
  const SearchResultsModeChanged(this.mode);

  final SearchJourneyMode mode;

  @override
  List<Object?> get props => <Object?>[mode];
}

class SearchResultsFilterUpdated extends SearchResultsEvent {
  const SearchResultsFilterUpdated(this.filterOptions);

  final SearchFilterOptions filterOptions;

  @override
  List<Object?> get props => <Object?>[filterOptions];
}
