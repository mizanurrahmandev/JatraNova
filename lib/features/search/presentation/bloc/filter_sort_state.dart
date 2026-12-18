import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';

class FilterOperatorOption extends Equatable {
  const FilterOperatorOption({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => <Object?>[id, name];
}

class FilterSortState extends Equatable {
  const FilterSortState({
    this.options = const SearchFilterOptions(),
    this.availableBusTypes = const <String>['ac', 'non_ac'],
    this.availableOperators = const <FilterOperatorOption>[],
    this.minFareBoundMinor = 0,
    this.maxFareBoundMinor = 0,
    this.showJourneyModeFilter = true,
  });

  final SearchFilterOptions options;
  final List<String> availableBusTypes;
  final List<FilterOperatorOption> availableOperators;
  final int minFareBoundMinor;
  final int maxFareBoundMinor;
  final bool showJourneyModeFilter;

  bool get hasFareRange =>
      maxFareBoundMinor > minFareBoundMinor && minFareBoundMinor >= 0;

  int get effectiveMinFareMinor => options.minFareMinor ?? minFareBoundMinor;
  int get effectiveMaxFareMinor => options.maxFareMinor ?? maxFareBoundMinor;

  FilterSortState copyWith({
    SearchFilterOptions? options,
    List<String>? availableBusTypes,
    List<FilterOperatorOption>? availableOperators,
    int? minFareBoundMinor,
    int? maxFareBoundMinor,
    bool? showJourneyModeFilter,
  }) {
    return FilterSortState(
      options: options ?? this.options,
      availableBusTypes: availableBusTypes ?? this.availableBusTypes,
      availableOperators: availableOperators ?? this.availableOperators,
      minFareBoundMinor: minFareBoundMinor ?? this.minFareBoundMinor,
      maxFareBoundMinor: maxFareBoundMinor ?? this.maxFareBoundMinor,
      showJourneyModeFilter:
          showJourneyModeFilter ?? this.showJourneyModeFilter,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    options,
    availableBusTypes,
    availableOperators,
    minFareBoundMinor,
    maxFareBoundMinor,
    showJourneyModeFilter,
  ];
}
