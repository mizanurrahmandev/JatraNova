import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';

abstract class FilterSortEvent extends Equatable {
  const FilterSortEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class FilterSortStarted extends FilterSortEvent {
  const FilterSortStarted({
    required this.initialOptions,
    required this.results,
    this.showJourneyModeFilter = true,
  });

  final SearchFilterOptions initialOptions;
  final List<SearchResultItem> results;
  final bool showJourneyModeFilter;

  @override
  List<Object?> get props => <Object?>[
    initialOptions,
    results,
    showJourneyModeFilter,
  ];
}

class FilterSortJourneyModeChanged extends FilterSortEvent {
  const FilterSortJourneyModeChanged(this.mode);

  final SearchJourneyMode mode;

  @override
  List<Object?> get props => <Object?>[mode];
}

class FilterSortSortByChanged extends FilterSortEvent {
  const FilterSortSortByChanged(this.sortBy);

  final SearchSortBy sortBy;

  @override
  List<Object?> get props => <Object?>[sortBy];
}

class FilterSortBusTypeToggled extends FilterSortEvent {
  const FilterSortBusTypeToggled(this.busTypeKey);

  final String busTypeKey;

  @override
  List<Object?> get props => <Object?>[busTypeKey];
}

class FilterSortTimeSlotChanged extends FilterSortEvent {
  const FilterSortTimeSlotChanged(this.timeSlot);

  final SearchTimeSlot? timeSlot;

  @override
  List<Object?> get props => <Object?>[timeSlot];
}

class FilterSortFareRangeChanged extends FilterSortEvent {
  const FilterSortFareRangeChanged({
    required this.minFareMinor,
    required this.maxFareMinor,
  });

  final int minFareMinor;
  final int maxFareMinor;

  @override
  List<Object?> get props => <Object?>[minFareMinor, maxFareMinor];
}

class FilterSortOperatorChanged extends FilterSortEvent {
  const FilterSortOperatorChanged(this.operatorId);

  final String? operatorId;

  @override
  List<Object?> get props => <Object?>[operatorId];
}

class FilterSortResetRequested extends FilterSortEvent {
  const FilterSortResetRequested();
}
