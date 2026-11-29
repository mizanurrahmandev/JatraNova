import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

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
