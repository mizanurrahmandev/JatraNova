import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';

enum SearchStatus { initial, loading, loaded, failure }

enum SearchValidationError {
  sameOriginDestination,
  pastDate,
  invalidPassengers,
}

class SearchState extends Equatable {
  const SearchState({
    this.status = SearchStatus.initial,
    this.languageCode,
    this.stops = const <StopEntity>[],
    this.originStop,
    this.destinationStop,
    this.journeyDate,
    this.passengers = const PassengerBreakdown(),
    this.failure,
    this.validationError,
    this.submittedCriteria,
  });

  final SearchStatus status;
  final String? languageCode;
  final List<StopEntity> stops;
  final StopEntity? originStop;
  final StopEntity? destinationStop;
  final DateTime? journeyDate;
  final PassengerBreakdown passengers;
  final Failure? failure;
  final SearchValidationError? validationError;
  final SearchCriteria? submittedCriteria;

  SearchState copyWith({
    SearchStatus? status,
    String? languageCode,
    List<StopEntity>? stops,
    StopEntity? Function()? originStop,
    StopEntity? Function()? destinationStop,
    DateTime? journeyDate,
    PassengerBreakdown? passengers,
    Failure? Function()? failure,
    SearchValidationError? Function()? validationError,
    SearchCriteria? Function()? submittedCriteria,
  }) {
    return SearchState(
      status: status ?? this.status,
      languageCode: languageCode ?? this.languageCode,
      stops: stops ?? this.stops,
      originStop: originStop != null ? originStop() : this.originStop,
      destinationStop: destinationStop != null
          ? destinationStop()
          : this.destinationStop,
      journeyDate: journeyDate ?? this.journeyDate,
      passengers: passengers ?? this.passengers,
      failure: failure != null ? failure() : this.failure,
      validationError: validationError != null
          ? validationError()
          : this.validationError,
      submittedCriteria: submittedCriteria != null
          ? submittedCriteria()
          : this.submittedCriteria,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    languageCode,
    stops,
    originStop,
    destinationStop,
    journeyDate,
    passengers,
    failure,
    validationError,
    submittedCriteria,
  ];
}
