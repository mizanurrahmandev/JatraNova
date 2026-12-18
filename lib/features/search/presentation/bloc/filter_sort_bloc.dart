import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/presentation/bloc/filter_sort_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/filter_sort_state.dart';

/// Manages interactive Filter & Sort controls before returning [SearchFilterOptions].
@injectable
class FilterSortBloc extends Bloc<FilterSortEvent, FilterSortState> {
  FilterSortBloc() : super(const FilterSortState()) {
    on<FilterSortStarted>(_onStarted);
    on<FilterSortJourneyModeChanged>(_onJourneyModeChanged);
    on<FilterSortSortByChanged>(_onSortByChanged);
    on<FilterSortBusTypeToggled>(_onBusTypeToggled);
    on<FilterSortTimeSlotChanged>(_onTimeSlotChanged);
    on<FilterSortFareRangeChanged>(_onFareRangeChanged);
    on<FilterSortOperatorChanged>(_onOperatorChanged);
    on<FilterSortResetRequested>(_onResetRequested);
  }

  void _onStarted(FilterSortStarted event, Emitter<FilterSortState> emit) {
    final results = event.results;

    final busTypeSet = <String>{'ac', 'non_ac'};
    final operatorMap = <String, String>{};
    int? minFare;
    int? maxFare;

    for (final item in results) {
      busTypeSet.add(normalizeBusTypeKey(item.busType));
      operatorMap[item.operatorId] = item.operatorName;
      minFare = minFare == null
          ? item.totalFareMinor
          : math.min(minFare, item.totalFareMinor);
      maxFare = maxFare == null
          ? item.totalFareMinor
          : math.max(maxFare, item.totalFareMinor);
    }

    final operators =
        operatorMap.entries
            .map((e) => FilterOperatorOption(id: e.key, name: e.value))
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));

    final boundMin = minFare ?? 0;
    final boundMax = maxFare ?? 0;

    final normalizedBusTypes = event.initialOptions.busTypes
        .map(normalizeBusTypeKey)
        .toSet();

    int? clampedMin = event.initialOptions.minFareMinor;
    int? clampedMax = event.initialOptions.maxFareMinor;
    if (boundMax > boundMin) {
      if (clampedMin != null) {
        clampedMin = clampedMin.clamp(boundMin, boundMax);
      }
      if (clampedMax != null) {
        clampedMax = clampedMax.clamp(boundMin, boundMax);
      }
      if (clampedMin != null && clampedMax != null && clampedMin > clampedMax) {
        clampedMin = clampedMax;
      }
    } else {
      clampedMin = null;
      clampedMax = null;
    }

    emit(
      FilterSortState(
        options: event.initialOptions.copyWith(
          busTypes: normalizedBusTypes,
          minFareMinor: () => clampedMin,
          maxFareMinor: () => clampedMax,
        ),
        availableBusTypes: busTypeSet.toList(growable: false),
        availableOperators: List<FilterOperatorOption>.unmodifiable(operators),
        minFareBoundMinor: boundMin,
        maxFareBoundMinor: boundMax,
        showJourneyModeFilter: event.showJourneyModeFilter,
      ),
    );
  }

  void _onJourneyModeChanged(
    FilterSortJourneyModeChanged event,
    Emitter<FilterSortState> emit,
  ) {
    emit(
      state.copyWith(options: state.options.copyWith(journeyMode: event.mode)),
    );
  }

  void _onSortByChanged(
    FilterSortSortByChanged event,
    Emitter<FilterSortState> emit,
  ) {
    emit(state.copyWith(options: state.options.copyWith(sortBy: event.sortBy)));
  }

  void _onBusTypeToggled(
    FilterSortBusTypeToggled event,
    Emitter<FilterSortState> emit,
  ) {
    final key = normalizeBusTypeKey(event.busTypeKey);
    final updated = Set<String>.from(state.options.busTypes);
    if (updated.contains(key)) {
      updated.remove(key);
    } else {
      updated.add(key);
    }
    emit(state.copyWith(options: state.options.copyWith(busTypes: updated)));
  }

  void _onTimeSlotChanged(
    FilterSortTimeSlotChanged event,
    Emitter<FilterSortState> emit,
  ) {
    final updated = event.timeSlot == null
        ? const <SearchTimeSlot>{}
        : <SearchTimeSlot>{event.timeSlot!};
    emit(state.copyWith(options: state.options.copyWith(timeSlots: updated)));
  }

  void _onFareRangeChanged(
    FilterSortFareRangeChanged event,
    Emitter<FilterSortState> emit,
  ) {
    if (!state.hasFareRange) {
      return;
    }
    final minClamped = event.minFareMinor.clamp(
      state.minFareBoundMinor,
      state.maxFareBoundMinor,
    );
    final maxClamped = event.maxFareMinor.clamp(
      minClamped,
      state.maxFareBoundMinor,
    );

    final isFullRange =
        minClamped == state.minFareBoundMinor &&
        maxClamped == state.maxFareBoundMinor;

    emit(
      state.copyWith(
        options: state.options.copyWith(
          minFareMinor: () => isFullRange ? null : minClamped,
          maxFareMinor: () => isFullRange ? null : maxClamped,
        ),
      ),
    );
  }

  void _onOperatorChanged(
    FilterSortOperatorChanged event,
    Emitter<FilterSortState> emit,
  ) {
    final updated = event.operatorId == null
        ? const <String>{}
        : <String>{event.operatorId!};
    emit(state.copyWith(options: state.options.copyWith(operatorIds: updated)));
  }

  void _onResetRequested(
    FilterSortResetRequested event,
    Emitter<FilterSortState> emit,
  ) {
    emit(
      state.copyWith(
        options: state.showJourneyModeFilter
            ? const SearchFilterOptions()
            : SearchFilterOptions(journeyMode: state.options.journeyMode),
      ),
    );
  }
}
