import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';

sealed class TransitOverviewEvent extends Equatable {
  const TransitOverviewEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

final class TransitOverviewStarted extends TransitOverviewEvent {
  const TransitOverviewStarted({
    required this.languageCode,
    this.initialCriteria,
  });

  final String languageCode;
  final SearchCriteria? initialCriteria;

  @override
  List<Object?> get props => <Object?>[languageCode, initialCriteria];
}

final class TransitOverviewRetried extends TransitOverviewEvent {
  const TransitOverviewRetried({required this.languageCode});

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

final class TransitOverviewLocaleChanged extends TransitOverviewEvent {
  const TransitOverviewLocaleChanged({required this.languageCode});

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

final class TransitOverviewOriginUpdated extends TransitOverviewEvent {
  const TransitOverviewOriginUpdated(this.originStop);

  final StopEntity originStop;

  @override
  List<Object?> get props => <Object?>[originStop];
}

final class TransitOverviewDestinationUpdated extends TransitOverviewEvent {
  const TransitOverviewDestinationUpdated(this.destinationStop);

  final StopEntity destinationStop;

  @override
  List<Object?> get props => <Object?>[destinationStop];
}

final class TransitOverviewLocationsSwapped extends TransitOverviewEvent {
  const TransitOverviewLocationsSwapped();
}

final class TransitOverviewDateUpdated extends TransitOverviewEvent {
  const TransitOverviewDateUpdated(this.journeyDate);

  final DateTime journeyDate;

  @override
  List<Object?> get props => <Object?>[journeyDate];
}

final class TransitOverviewPassengersUpdated extends TransitOverviewEvent {
  const TransitOverviewPassengersUpdated(this.passengers);

  final PassengerBreakdown passengers;

  @override
  List<Object?> get props => <Object?>[passengers];
}

final class TransitOverviewSearchRequested extends TransitOverviewEvent {
  const TransitOverviewSearchRequested();
}

final class TransitOverviewValidationCleared extends TransitOverviewEvent {
  const TransitOverviewValidationCleared();
}

final class TransitOverviewNavigationHandled extends TransitOverviewEvent {
  const TransitOverviewNavigationHandled();
}
