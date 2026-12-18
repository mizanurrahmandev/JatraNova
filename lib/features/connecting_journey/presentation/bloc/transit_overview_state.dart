import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';

enum TransitOverviewStatus { initial, loading, loaded, failure }

enum TransitValidationError {
  sameOriginDestination,
  pastDate,
  invalidPassengers,
}

class TransitOverviewState extends Equatable {
  const TransitOverviewState({
    this.status = TransitOverviewStatus.initial,
    this.languageCode = 'en',
    this.stops = const <StopEntity>[],
    this.criteria,
    this.connectingJourneys = const <SearchResultItem>[],
    this.isRefreshingPreview = false,
    this.validationError,
    this.submittedArgs,
    this.failure,
  });

  final TransitOverviewStatus status;
  final String languageCode;
  final List<StopEntity> stops;
  final SearchCriteria? criteria;
  final List<SearchResultItem> connectingJourneys;
  final bool isRefreshingPreview;
  final TransitValidationError? validationError;
  final SearchResultsArgs? submittedArgs;
  final Failure? failure;

  TransitOverviewState copyWith({
    TransitOverviewStatus? status,
    String? languageCode,
    List<StopEntity>? stops,
    SearchCriteria? Function()? criteria,
    List<SearchResultItem>? connectingJourneys,
    bool? isRefreshingPreview,
    TransitValidationError? Function()? validationError,
    SearchResultsArgs? Function()? submittedArgs,
    Failure? Function()? failure,
  }) {
    return TransitOverviewState(
      status: status ?? this.status,
      languageCode: languageCode ?? this.languageCode,
      stops: stops ?? this.stops,
      criteria: criteria != null ? criteria() : this.criteria,
      connectingJourneys: connectingJourneys ?? this.connectingJourneys,
      isRefreshingPreview: isRefreshingPreview ?? this.isRefreshingPreview,
      validationError: validationError != null
          ? validationError()
          : this.validationError,
      submittedArgs: submittedArgs != null
          ? submittedArgs()
          : this.submittedArgs,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    languageCode,
    stops,
    criteria,
    connectingJourneys,
    isRefreshingPreview,
    validationError,
    submittedArgs,
    failure,
  ];
}
