import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/connecting_journey/domain/entities/transit_discovery_entities.dart';
import 'package:jatra_nova/features/connecting_journey/domain/usecases/i_load_transit_overview_usecase.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/bloc/transit_overview_event.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/bloc/transit_overview_state.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';

@injectable
class TransitOverviewBloc
    extends Bloc<TransitOverviewEvent, TransitOverviewState> {
  TransitOverviewBloc(this._loadTransitOverviewUsecase, this._clock)
    : super(const TransitOverviewState()) {
    on<TransitOverviewStarted>(_onStarted);
    on<TransitOverviewRetried>(_onRetried);
    on<TransitOverviewLocaleChanged>(_onLocaleChanged);
    on<TransitOverviewOriginUpdated>(_onOriginUpdated);
    on<TransitOverviewDestinationUpdated>(_onDestinationUpdated);
    on<TransitOverviewLocationsSwapped>(_onLocationsSwapped);
    on<TransitOverviewDateUpdated>(_onDateUpdated);
    on<TransitOverviewPassengersUpdated>(_onPassengersUpdated);
    on<TransitOverviewSearchRequested>(_onSearchRequested);
    on<TransitOverviewValidationCleared>(_onValidationCleared);
    on<TransitOverviewNavigationHandled>(_onNavigationHandled);
  }

  final ILoadTransitOverviewUsecase _loadTransitOverviewUsecase;
  final IBookingClock _clock;
  int _loadGeneration = 0;

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  Future<void> _onStarted(
    TransitOverviewStarted event,
    Emitter<TransitOverviewState> emit,
  ) async {
    await _loadDiscovery(
      languageCode: event.languageCode,
      criteria: event.initialCriteria ?? state.criteria,
      emit: emit,
    );
  }

  Future<void> _onRetried(
    TransitOverviewRetried event,
    Emitter<TransitOverviewState> emit,
  ) async {
    await _loadDiscovery(
      languageCode: event.languageCode,
      criteria: state.criteria,
      emit: emit,
    );
  }

  Future<void> _onLocaleChanged(
    TransitOverviewLocaleChanged event,
    Emitter<TransitOverviewState> emit,
  ) async {
    if (state.status == TransitOverviewStatus.initial ||
        state.languageCode == event.languageCode) {
      return;
    }
    await _loadDiscovery(
      languageCode: event.languageCode,
      criteria: state.criteria,
      emit: emit,
      keepContentWhileLoading: state.status == TransitOverviewStatus.loaded,
    );
  }

  Future<void> _onOriginUpdated(
    TransitOverviewOriginUpdated event,
    Emitter<TransitOverviewState> emit,
  ) async {
    final current = state.criteria;
    if (current == null) {
      return;
    }
    final updated = current.copyWith(originStop: event.originStop);
    await _loadDiscovery(
      languageCode: state.languageCode,
      criteria: updated,
      emit: emit,
      keepContentWhileLoading: state.status == TransitOverviewStatus.loaded,
    );
  }

  Future<void> _onDestinationUpdated(
    TransitOverviewDestinationUpdated event,
    Emitter<TransitOverviewState> emit,
  ) async {
    final current = state.criteria;
    if (current == null) {
      return;
    }
    final updated = current.copyWith(destinationStop: event.destinationStop);
    await _loadDiscovery(
      languageCode: state.languageCode,
      criteria: updated,
      emit: emit,
      keepContentWhileLoading: state.status == TransitOverviewStatus.loaded,
    );
  }

  Future<void> _onLocationsSwapped(
    TransitOverviewLocationsSwapped event,
    Emitter<TransitOverviewState> emit,
  ) async {
    final current = state.criteria;
    if (current == null) {
      return;
    }
    final updated = current.copyWith(
      originStop: current.destinationStop,
      destinationStop: current.originStop,
    );
    await _loadDiscovery(
      languageCode: state.languageCode,
      criteria: updated,
      emit: emit,
      keepContentWhileLoading: state.status == TransitOverviewStatus.loaded,
    );
  }

  Future<void> _onDateUpdated(
    TransitOverviewDateUpdated event,
    Emitter<TransitOverviewState> emit,
  ) async {
    final current = state.criteria;
    if (current == null) {
      return;
    }
    final updated = current.copyWith(journeyDate: _dateOnly(event.journeyDate));
    await _loadDiscovery(
      languageCode: state.languageCode,
      criteria: updated,
      emit: emit,
      keepContentWhileLoading: state.status == TransitOverviewStatus.loaded,
    );
  }

  Future<void> _onPassengersUpdated(
    TransitOverviewPassengersUpdated event,
    Emitter<TransitOverviewState> emit,
  ) async {
    final current = state.criteria;
    if (current == null) {
      return;
    }
    final updated = current.copyWith(passengers: event.passengers);
    await _loadDiscovery(
      languageCode: state.languageCode,
      criteria: updated,
      emit: emit,
      keepContentWhileLoading: state.status == TransitOverviewStatus.loaded,
    );
  }

  Future<void> _loadDiscovery({
    required String languageCode,
    required SearchCriteria? criteria,
    required Emitter<TransitOverviewState> emit,
    bool keepContentWhileLoading = false,
  }) async {
    final generation = ++_loadGeneration;

    if (keepContentWhileLoading) {
      emit(
        state.copyWith(
          languageCode: languageCode,
          criteria: () => criteria,
          isRefreshingPreview: true,
          validationError: () => null,
          failure: () => null,
        ),
      );
    } else {
      emit(
        state.copyWith(
          status: TransitOverviewStatus.loading,
          languageCode: languageCode,
          isRefreshingPreview: false,
          validationError: () => null,
          failure: () => null,
        ),
      );
    }

    final result = await _loadTransitOverviewUsecase(
      languageCode: languageCode,
      criteria: criteria,
    );
    if (generation != _loadGeneration || isClosed) {
      return;
    }

    result.fold(
      (Failure failure) => emit(
        state.copyWith(
          status: TransitOverviewStatus.failure,
          isRefreshingPreview: false,
          failure: () => failure,
        ),
      ),
      (TransitDiscoveryResult discovery) => emit(
        state.copyWith(
          status: TransitOverviewStatus.loaded,
          languageCode: languageCode,
          stops: discovery.stops,
          criteria: () => discovery.criteria,
          connectingJourneys: discovery.connectingJourneys,
          isRefreshingPreview: false,
          validationError: () => null,
          failure: () => null,
        ),
      ),
    );
  }

  void _onSearchRequested(
    TransitOverviewSearchRequested event,
    Emitter<TransitOverviewState> emit,
  ) {
    final criteria = state.criteria;
    if (criteria == null) {
      return;
    }
    if (criteria.originStop.id == criteria.destinationStop.id) {
      emit(
        state.copyWith(
          validationError: () => TransitValidationError.sameOriginDestination,
        ),
      );
      return;
    }

    final localNow = DateTime.fromMillisecondsSinceEpoch(
      _clock.nowUtcMs(),
      isUtc: true,
    ).toLocal();
    final today = _dateOnly(localNow);
    if (_dateOnly(criteria.journeyDate).isBefore(today)) {
      emit(
        state.copyWith(validationError: () => TransitValidationError.pastDate),
      );
      return;
    }

    if (!criteria.passengers.isValid) {
      emit(
        state.copyWith(
          validationError: () => TransitValidationError.invalidPassengers,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        validationError: () => null,
        submittedArgs: () => SearchResultsArgs(
          criteria: criteria,
          initialFilter: const SearchFilterOptions(
            journeyMode: SearchJourneyMode.connecting,
          ),
        ),
      ),
    );
  }

  void _onValidationCleared(
    TransitOverviewValidationCleared event,
    Emitter<TransitOverviewState> emit,
  ) {
    emit(state.copyWith(validationError: () => null));
  }

  void _onNavigationHandled(
    TransitOverviewNavigationHandled event,
    Emitter<TransitOverviewState> emit,
  ) {
    emit(state.copyWith(submittedArgs: () => null));
  }
}
