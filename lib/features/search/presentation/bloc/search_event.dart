import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';

abstract class SearchEvent extends Equatable {
  const SearchEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class SearchStarted extends SearchEvent {
  const SearchStarted({required this.languageCode, this.initialCriteria});

  final String languageCode;
  final SearchCriteria? initialCriteria;

  @override
  List<Object?> get props => <Object?>[languageCode, initialCriteria];
}

class SearchOriginUpdated extends SearchEvent {
  const SearchOriginUpdated(this.stop);

  final StopEntity stop;

  @override
  List<Object?> get props => <Object?>[stop];
}

class SearchDestinationUpdated extends SearchEvent {
  const SearchDestinationUpdated(this.stop);

  final StopEntity stop;

  @override
  List<Object?> get props => <Object?>[stop];
}

class SearchRouteSelected extends SearchEvent {
  const SearchRouteSelected({
    required this.originStop,
    required this.destinationStop,
  });

  final StopEntity originStop;
  final StopEntity destinationStop;

  @override
  List<Object?> get props => <Object?>[originStop, destinationStop];
}

class SearchLocationsSwapped extends SearchEvent {
  const SearchLocationsSwapped();
}

class SearchDateUpdated extends SearchEvent {
  const SearchDateUpdated(this.date);

  final DateTime date;

  @override
  List<Object?> get props => <Object?>[date];
}

class SearchPassengersUpdated extends SearchEvent {
  const SearchPassengersUpdated(this.passengers);

  final PassengerBreakdown passengers;

  @override
  List<Object?> get props => <Object?>[passengers];
}

class SearchSubmitted extends SearchEvent {
  const SearchSubmitted();
}

class SearchValidationCleared extends SearchEvent {
  const SearchValidationCleared();
}

class SearchNavigationHandled extends SearchEvent {
  const SearchNavigationHandled();
}
