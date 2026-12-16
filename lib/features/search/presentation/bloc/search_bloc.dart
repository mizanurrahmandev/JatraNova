import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_get_search_stops_usecase.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_state.dart';

/// Manages the shared Search Buses form state and criteria validation
/// across Home and the dedicated Search screens.
@lazySingleton
class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc(this._getSearchStopsUsecase, [this._clock])
    : super(const SearchState()) {
    on<SearchStarted>(_onStarted);
    on<SearchOriginUpdated>(_onOriginUpdated);
    on<SearchDestinationUpdated>(_onDestinationUpdated);
    on<SearchRouteSelected>(_onRouteSelected);
    on<SearchLocationsSwapped>(_onLocationsSwapped);
    on<SearchDateUpdated>(_onDateUpdated);
    on<SearchPassengersUpdated>(_onPassengersUpdated);
    on<SearchSubmitted>(_onSubmitted);
    on<SearchValidationCleared>(_onValidationCleared);
    on<SearchNavigationHandled>(_onNavigationHandled);
  }

  final IGetSearchStopsUsecase _getSearchStopsUsecase;
  final IBookingClock? _clock;

  DateTime get _localNow {
    final clock = _clock;
    if (clock == null) {
      return DateTime.now();
    }
    return DateTime.fromMillisecondsSinceEpoch(
      clock.nowUtcMs(),
      isUtc: true,
    ).toLocal();
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  Future<void> _onStarted(
    SearchStarted event,
    Emitter<SearchState> emit,
  ) async {
    final initial = event.initialCriteria;
    if (state.status == SearchStatus.loaded &&
        state.stops.isNotEmpty &&
        state.languageCode == event.languageCode &&
        initial == null) {
      return;
    }

    if (state.status != SearchStatus.loaded || state.stops.isEmpty) {
      emit(
        state.copyWith(
          status: SearchStatus.loading,
          failure: () => null,
          validationError: () => null,
        ),
      );
    }

    final result = await _getSearchStopsUsecase(
      languageCode: event.languageCode,
    );

    result.fold(
      (failure) => emit(
        state.copyWith(status: SearchStatus.failure, failure: () => failure),
      ),
      (stops) {
        final defaultOrigin = _pickStop(
          stops,
          preferredId: initial?.originStop.id ?? 'stop_dac',
          fallbackIndex: 0,
        );
        final defaultDest = _pickStop(
          stops,
          preferredId: initial?.destinationStop.id ?? 'stop_cgp',
          fallbackIndex: stops.length > 1 ? 1 : 0,
        );
        final today = _dateOnly(_localNow);
        final defaultDate = initial != null
            ? _dateOnly(initial.journeyDate)
            : (state.journeyDate ?? today.add(const Duration(days: 1)));

        emit(
          state.copyWith(
            status: SearchStatus.loaded,
            languageCode: event.languageCode,
            stops: stops,
            originStop: () => initial != null
                ? (_matchUpdatedStop(stops, initial.originStop) ??
                      defaultOrigin)
                : (_matchUpdatedStop(stops, state.originStop) ?? defaultOrigin),
            destinationStop: () => initial != null
                ? (_matchUpdatedStop(stops, initial.destinationStop) ??
                      defaultDest)
                : (_matchUpdatedStop(stops, state.destinationStop) ??
                      defaultDest),
            journeyDate: defaultDate,
            passengers: initial?.passengers ?? state.passengers,
            failure: () => null,
            validationError: () => null,
          ),
        );
      },
    );
  }

  StopEntity? _pickStop(
    List<StopEntity> stops, {
    required String preferredId,
    required int fallbackIndex,
  }) {
    if (stops.isEmpty) {
      return null;
    }
    for (final stop in stops) {
      if (stop.id == preferredId) {
        return stop;
      }
    }
    return stops[fallbackIndex.clamp(0, stops.length - 1)];
  }

  StopEntity? _matchUpdatedStop(List<StopEntity> stops, StopEntity? current) {
    if (current == null) {
      return null;
    }
    for (final stop in stops) {
      if (stop.id == current.id) {
        return stop;
      }
    }
    return null;
  }

  void _onOriginUpdated(SearchOriginUpdated event, Emitter<SearchState> emit) {
    emit(
      state.copyWith(originStop: () => event.stop, validationError: () => null),
    );
  }

  void _onDestinationUpdated(
    SearchDestinationUpdated event,
    Emitter<SearchState> emit,
  ) {
    emit(
      state.copyWith(
        destinationStop: () => event.stop,
        validationError: () => null,
      ),
    );
  }

  void _onRouteSelected(SearchRouteSelected event, Emitter<SearchState> emit) {
    emit(
      state.copyWith(
        originStop: () =>
            _matchUpdatedStop(state.stops, event.originStop) ??
            event.originStop,
        destinationStop: () =>
            _matchUpdatedStop(state.stops, event.destinationStop) ??
            event.destinationStop,
        validationError: () => null,
      ),
    );
  }

  void _onLocationsSwapped(
    SearchLocationsSwapped event,
    Emitter<SearchState> emit,
  ) {
    emit(
      state.copyWith(
        originStop: () => state.destinationStop,
        destinationStop: () => state.originStop,
        validationError: () => null,
      ),
    );
  }

  void _onDateUpdated(SearchDateUpdated event, Emitter<SearchState> emit) {
    final selected = _dateOnly(event.date);
    final today = _dateOnly(_localNow);
    if (selected.isBefore(today)) {
      emit(
        state.copyWith(validationError: () => SearchValidationError.pastDate),
      );
      return;
    }
    emit(state.copyWith(journeyDate: selected, validationError: () => null));
  }

  void _onPassengersUpdated(
    SearchPassengersUpdated event,
    Emitter<SearchState> emit,
  ) {
    if (!event.passengers.isValid) {
      emit(
        state.copyWith(
          validationError: () => SearchValidationError.invalidPassengers,
        ),
      );
      return;
    }
    emit(
      state.copyWith(passengers: event.passengers, validationError: () => null),
    );
  }

  void _onSubmitted(SearchSubmitted event, Emitter<SearchState> emit) {
    final origin = state.originStop;
    final dest = state.destinationStop;
    final today = _dateOnly(_localNow);
    final date = state.journeyDate ?? today;

    if (origin == null || dest == null || origin.id == dest.id) {
      emit(
        state.copyWith(
          validationError: () => SearchValidationError.sameOriginDestination,
        ),
      );
      return;
    }
    if (date.isBefore(today)) {
      emit(
        state.copyWith(validationError: () => SearchValidationError.pastDate),
      );
      return;
    }
    if (!state.passengers.isValid) {
      emit(
        state.copyWith(
          validationError: () => SearchValidationError.invalidPassengers,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        validationError: () => null,
        submittedCriteria: () => SearchCriteria(
          originStop: origin,
          destinationStop: dest,
          journeyDate: date,
          passengers: state.passengers,
        ),
      ),
    );
  }

  void _onValidationCleared(
    SearchValidationCleared event,
    Emitter<SearchState> emit,
  ) {
    emit(state.copyWith(validationError: () => null));
  }

  void _onNavigationHandled(
    SearchNavigationHandled event,
    Emitter<SearchState> emit,
  ) {
    emit(state.copyWith(submittedCriteria: () => null));
  }
}
