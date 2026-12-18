import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';

enum SearchSortBy { departureTime, arrivalTime, lowestFare, highestFare }

enum SearchJourneyMode { all, direct, connecting }

enum SearchTimeSlot {
  morning, // 05:00 - 11:59
  afternoon, // 12:00 - 16:59
  evening, // 17:00 - 20:59
  night, // 21:00 - 04:59
}

/// Normalizes raw database/model bus type strings (e.g. `non_ac`, `Non-AC`)
/// into stable lowercase keys (`ac`, `non_ac`, etc.).
String normalizeBusTypeKey(String raw) {
  final cleaned = raw.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
  if (cleaned == 'non_ac' || cleaned == 'nonac') {
    return 'non_ac';
  }
  if (cleaned == 'ac') {
    return 'ac';
  }
  return cleaned;
}

/// Filter and sort options applied to Search Results.
class SearchFilterOptions extends Equatable {
  const SearchFilterOptions({
    this.journeyMode = SearchJourneyMode.all,
    this.sortBy = SearchSortBy.departureTime,
    this.busTypes = const <String>{},
    this.timeSlots = const <SearchTimeSlot>{},
    this.minFareMinor,
    this.maxFareMinor,
    this.operatorIds = const <String>{},
  });

  final SearchJourneyMode journeyMode;
  final SearchSortBy sortBy;
  final Set<String> busTypes;
  final Set<SearchTimeSlot> timeSlots;
  final int? minFareMinor;
  final int? maxFareMinor;
  final Set<String> operatorIds;

  bool get hasActiveFilters =>
      journeyMode != SearchJourneyMode.all ||
      sortBy != SearchSortBy.departureTime ||
      busTypes.isNotEmpty ||
      timeSlots.isNotEmpty ||
      minFareMinor != null ||
      maxFareMinor != null ||
      operatorIds.isNotEmpty;

  bool hasActiveFiltersExcludingMode() =>
      sortBy != SearchSortBy.departureTime ||
      busTypes.isNotEmpty ||
      timeSlots.isNotEmpty ||
      minFareMinor != null ||
      maxFareMinor != null ||
      operatorIds.isNotEmpty;

  SearchFilterOptions copyWith({
    SearchJourneyMode? journeyMode,
    SearchSortBy? sortBy,
    Set<String>? busTypes,
    Set<SearchTimeSlot>? timeSlots,
    int? Function()? minFareMinor,
    int? Function()? maxFareMinor,
    Set<String>? operatorIds,
  }) {
    return SearchFilterOptions(
      journeyMode: journeyMode ?? this.journeyMode,
      sortBy: sortBy ?? this.sortBy,
      busTypes: busTypes ?? this.busTypes,
      timeSlots: timeSlots ?? this.timeSlots,
      minFareMinor: minFareMinor != null ? minFareMinor() : this.minFareMinor,
      maxFareMinor: maxFareMinor != null ? maxFareMinor() : this.maxFareMinor,
      operatorIds: operatorIds ?? this.operatorIds,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    journeyMode,
    sortBy,
    busTypes,
    timeSlots,
    minFareMinor,
    maxFareMinor,
    operatorIds,
  ];
}

/// Arguments passed when opening the Filter & Sort screen from Search Results.
class SearchFilterArgs extends Equatable {
  const SearchFilterArgs({
    required this.options,
    this.results = const <SearchResultItem>[],
    this.showJourneyModeFilter = true,
  });

  final SearchFilterOptions options;
  final List<SearchResultItem> results;
  final bool showJourneyModeFilter;

  @override
  List<Object?> get props => <Object?>[options, results, showJourneyModeFilter];
}

/// Applies journey mode, [SearchFilterOptions], and sorting deterministically.
List<SearchResultItem> applySearchFiltersAndSort({
  required List<SearchResultItem> items,
  required SearchJourneyMode journeyMode,
  required SearchFilterOptions options,
}) {
  final filtered = items.where((item) {
    switch (journeyMode) {
      case SearchJourneyMode.all:
        break;
      case SearchJourneyMode.direct:
        if (item.isConnecting) {
          return false;
        }
      case SearchJourneyMode.connecting:
        if (!item.isConnecting) {
          return false;
        }
    }

    if (options.busTypes.isNotEmpty) {
      final normalizedSelected = options.busTypes
          .map(normalizeBusTypeKey)
          .toSet();
      final matchesBusType =
          normalizedSelected.contains(normalizeBusTypeKey(item.busType)) ||
          item.legs.any(
            (leg) =>
                normalizedSelected.contains(normalizeBusTypeKey(leg.busType)),
          );
      if (!matchesBusType) {
        return false;
      }
    }

    if (options.operatorIds.isNotEmpty &&
        !options.operatorIds.contains(item.operatorId)) {
      return false;
    }

    if (options.minFareMinor != null &&
        item.totalFareMinor < options.minFareMinor!) {
      return false;
    }

    if (options.maxFareMinor != null &&
        item.totalFareMinor > options.maxFareMinor!) {
      return false;
    }

    if (options.timeSlots.isNotEmpty) {
      final hour = item.departureAt.hour;
      final slot = _timeSlotForHour(hour);
      if (!options.timeSlots.contains(slot)) {
        return false;
      }
    }

    return true;
  }).toList();

  filtered.sort((a, b) {
    switch (options.sortBy) {
      case SearchSortBy.departureTime:
        if (a.isConnecting != b.isConnecting) {
          return a.isConnecting ? 1 : -1;
        }
        return a.departureAt.compareTo(b.departureAt);
      case SearchSortBy.arrivalTime:
        return a.arrivalAt.compareTo(b.arrivalAt);
      case SearchSortBy.lowestFare:
        final fareCmp = a.totalFareMinor.compareTo(b.totalFareMinor);
        return fareCmp != 0 ? fareCmp : a.departureAt.compareTo(b.departureAt);
      case SearchSortBy.highestFare:
        final fareCmp = b.totalFareMinor.compareTo(a.totalFareMinor);
        return fareCmp != 0 ? fareCmp : a.departureAt.compareTo(b.departureAt);
    }
  });

  return List<SearchResultItem>.unmodifiable(filtered);
}

SearchTimeSlot _timeSlotForHour(int hour) {
  if (hour >= 5 && hour < 12) {
    return SearchTimeSlot.morning;
  }
  if (hour >= 12 && hour < 17) {
    return SearchTimeSlot.afternoon;
  }
  if (hour >= 17 && hour < 21) {
    return SearchTimeSlot.evening;
  }
  return SearchTimeSlot.night;
}
