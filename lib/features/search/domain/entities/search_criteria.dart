import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';

/// Search criteria passed between Search Buses, sub-pickers, and Search Results.
class SearchCriteria extends Equatable {
  const SearchCriteria({
    required this.originStop,
    required this.destinationStop,
    required this.journeyDate,
    this.passengers = const PassengerBreakdown(),
  });

  final StopEntity originStop;
  final StopEntity destinationStop;
  final DateTime journeyDate;
  final PassengerBreakdown passengers;

  int get requiredSeats => passengers.seatCount;

  SearchCriteria copyWith({
    StopEntity? originStop,
    StopEntity? destinationStop,
    DateTime? journeyDate,
    PassengerBreakdown? passengers,
  }) {
    return SearchCriteria(
      originStop: originStop ?? this.originStop,
      destinationStop: destinationStop ?? this.destinationStop,
      journeyDate: journeyDate ?? this.journeyDate,
      passengers: passengers ?? this.passengers,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    originStop,
    destinationStop,
    journeyDate,
    passengers,
  ];
}

/// Optional route wrapper allowing navigation callers to pass an initial
/// [SearchFilterOptions] alongside [SearchCriteria] to `RoutePath.searchResults`.
class SearchResultsArgs extends Equatable {
  const SearchResultsArgs({required this.criteria, this.initialFilter});

  final SearchCriteria criteria;
  final SearchFilterOptions? initialFilter;

  @override
  List<Object?> get props => <Object?>[criteria, initialFilter];
}

/// Identifies which stop field is being picked on [SelectLocationPage].
enum SelectLocationField { from, to }

/// Arguments passed when opening the location picker route (`RoutePath.selectLocation`).
class SelectLocationArgs {
  const SelectLocationArgs({
    required this.field,
    this.selectedStop,
    this.oppositeStop,
  });

  final SelectLocationField field;
  final StopEntity? selectedStop;
  final StopEntity? oppositeStop;
}
