import 'dart:async';
import 'dart:math' as math;

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/domain/services/i_bus_layout_catalog.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_connecting_seat_hold_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_acquire_direct_seat_hold_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_connection_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_seat_map_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_release_seat_holds_usecase.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_state.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

@injectable
class SeatSelectionBloc extends Bloc<SeatSelectionEvent, SeatSelectionState> {
  SeatSelectionBloc(
    this._getTripDetailsUsecase,
    this._getConnectionDetailsUsecase,
    this._getTripSeatMapUsecase,
    this._acquireDirectSeatHoldUsecase,
    this._acquireConnectingSeatHoldUsecase,
    this._releaseSeatHoldsUsecase,
    this._busLayoutCatalog,
    this._clock,
  ) : super(const SeatSelectionState()) {
    on<SeatSelectionStarted>(_onStarted);
    on<SeatSelectionRefreshRequested>(_onRefreshRequested);
    on<SeatSelectionSeatToggled>(_onSeatToggled);
    on<SeatSelectionLegSwitched>(_onLegSwitched);
    on<SeatSelectionDeckSwitched>(_onDeckSwitched);
    on<SeatSelectionConfirmHoldRequested>(_onConfirmHoldRequested);
    on<SeatSelectionReleaseHoldRequested>(_onReleaseHoldRequested);
    on<SeatSelectionHoldTicked>(_onHoldTicked);
    on<SeatSelectionHoldExpired>(_onHoldExpired);
  }

  final IGetTripDetailsUsecase _getTripDetailsUsecase;
  final IGetConnectionDetailsUsecase _getConnectionDetailsUsecase;
  final IGetTripSeatMapUsecase _getTripSeatMapUsecase;
  final IAcquireDirectSeatHoldUsecase _acquireDirectSeatHoldUsecase;
  final IAcquireConnectingSeatHoldUsecase _acquireConnectingSeatHoldUsecase;
  final IReleaseSeatHoldsUsecase _releaseSeatHoldsUsecase;
  final IBusLayoutCatalog _busLayoutCatalog;
  final IBookingClock _clock;

  Timer? _countdownTimer;
  int _loadGeneration = 0;

  Future<void> _onStarted(
    SeatSelectionStarted event,
    Emitter<SeatSelectionState> emit,
  ) async {
    final generation = ++_loadGeneration;
    _stopCountdown();
    final bd = event.passengerBreakdown;
    final breakdownValid =
        bd == null ||
        (bd.isValid &&
            bd.seatCount == event.requiredSeatCount &&
            bd.infants == event.infantCount);

    if (event.requiredSeatCount < PassengerSeatPolicy.minAdults ||
        event.requiredSeatCount >
            PassengerSeatPolicy.maxSeatOccupyingPassengers ||
        !breakdownValid ||
        (event.isConnecting &&
            (event.leg2TripId == null || event.leg2TripId!.trim().isEmpty))) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.failure,
          fatalFailure: () => const Failure(
            type: FailureType.validation,
            code: 'invalid_seat_selection_args',
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: SeatSelectionStatus.loading,
        isConnecting: event.isConnecting,
        leg1TripId: event.leg1TripId,
        leg2TripId: () => event.leg2TripId,
        requiredSeatCount: event.requiredSeatCount,
        infantCount: event.infantCount,
        passengerBreakdown: () => event.passengerBreakdown,
        languageCode: event.languageCode,
        fatalFailure: () => null,
        bannerFailure: () => null,
        inlineNoticeCode: () => null,
        holdReleasedNotice: false,
      ),
    );

    if (event.isConnecting) {
      await _loadConnecting(event, emit, generation: generation);
    } else {
      await _loadDirect(event, emit, generation: generation);
    }
  }

  Future<void> _loadDirect(
    SeatSelectionStarted event,
    Emitter<SeatSelectionState> emit, {
    required int generation,
  }) async {
    final tripResult = await _getTripDetailsUsecase(
      tripId: event.leg1TripId,
      languageCode: event.languageCode,
    );
    if (generation != _loadGeneration || isClosed) return;
    final TripDetailsEntity? trip = tripResult.fold((_) => null, (t) => t);
    if (trip == null) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.failure,
          fatalFailure: () => tripResult.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    final seatMapResult = await _getTripSeatMapUsecase(
      tripId: event.leg1TripId,
    );
    if (generation != _loadGeneration || isClosed) return;
    final TripSeatMapEntity? seatMap = seatMapResult.fold(
      (_) => null,
      (m) => m,
    );
    if (seatMap == null) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.failure,
          fatalFailure: () => seatMapResult.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    final layoutResult = await _busLayoutCatalog.resolveLayoutForCoachType(
      trip.busType,
    );
    if (generation != _loadGeneration || isClosed) return;
    final BusLayout? layout = layoutResult.fold((_) => null, (l) => l);
    if (layout == null) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.failure,
          fatalFailure: () => layoutResult.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    final mappingResult = BusLayoutValidator.mapSeatsToTrip(
      layout: layout,
      tripSeats: seatMap.seats,
    );
    final Map<String, TripSeatEntity>? mapped = mappingResult.fold(
      (_) => null,
      (m) => m,
    );
    if (mapped == null) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.failure,
          fatalFailure: () => mappingResult.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    // BK-04: Resume active caller holds if navigating back within hold window.
    final preHeldIds = _extractActiveSelfHeldIds(
      seatMap,
    ).take(event.requiredSeatCount).toList(growable: false);
    final resumedExpiry = preHeldIds.isNotEmpty
        ? seatMap.activeHoldExpiry
        : null;
    final remaining = _computeRemainingSeconds(resumedExpiry);
    if (resumedExpiry != null && remaining > 0) {
      _startCountdown();
    }

    emit(
      state.copyWith(
        status: SeatSelectionStatus.loaded,
        leg1Trip: () => trip,
        leg1Layout: () => layout,
        leg1SeatMap: () => seatMap,
        leg1SeatByCode: mapped,
        selectedLeg1SeatIds: preHeldIds,
        activeHoldExpiry: () => remaining > 0 ? resumedExpiry : null,
        remainingHoldSeconds: remaining,
        fatalFailure: () => null,
      ),
    );
  }

  Future<void> _loadConnecting(
    SeatSelectionStarted event,
    Emitter<SeatSelectionState> emit, {
    required int generation,
  }) async {
    final leg2Id = event.leg2TripId!;
    final connResult = await _getConnectionDetailsUsecase(
      leg1TripId: event.leg1TripId,
      leg2TripId: leg2Id,
      languageCode: event.languageCode,
    );
    if (generation != _loadGeneration || isClosed) return;
    final ConnectionDetailsEntity? conn = connResult.fold(
      (_) => null,
      (c) => c,
    );
    if (conn == null) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.failure,
          fatalFailure: () => connResult.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    final leg1MapRes = await _getTripSeatMapUsecase(tripId: event.leg1TripId);
    if (generation != _loadGeneration || isClosed) return;
    final leg2MapRes = await _getTripSeatMapUsecase(tripId: leg2Id);
    if (generation != _loadGeneration || isClosed) return;
    final TripSeatMapEntity? leg1Map = leg1MapRes.fold((_) => null, (m) => m);
    final TripSeatMapEntity? leg2Map = leg2MapRes.fold((_) => null, (m) => m);
    if (leg1Map == null || leg2Map == null) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.failure,
          fatalFailure: () => leg1Map == null
              ? leg1MapRes.fold((f) => f, (_) => null)
              : leg2MapRes.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    final layoutResults = await Future.wait<Either<Failure, BusLayout>>(
      <Future<Either<Failure, BusLayout>>>[
        _busLayoutCatalog.resolveLayoutForCoachType(conn.leg1.busType),
        _busLayoutCatalog.resolveLayoutForCoachType(conn.leg2.busType),
      ],
    );
    if (generation != _loadGeneration || isClosed) return;
    final leg1LayoutRes = layoutResults[0];
    final leg2LayoutRes = layoutResults[1];
    final BusLayout? leg1Layout = leg1LayoutRes.fold((_) => null, (l) => l);
    final BusLayout? leg2Layout = leg2LayoutRes.fold((_) => null, (l) => l);
    if (leg1Layout == null || leg2Layout == null) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.failure,
          fatalFailure: () => leg1Layout == null
              ? leg1LayoutRes.fold((f) => f, (_) => null)
              : leg2LayoutRes.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    final leg1MapValid = BusLayoutValidator.mapSeatsToTrip(
      layout: leg1Layout,
      tripSeats: leg1Map.seats,
    );
    final leg2MapValid = BusLayoutValidator.mapSeatsToTrip(
      layout: leg2Layout,
      tripSeats: leg2Map.seats,
    );
    final Map<String, TripSeatEntity>? map1 = leg1MapValid.fold(
      (_) => null,
      (m) => m,
    );
    final Map<String, TripSeatEntity>? map2 = leg2MapValid.fold(
      (_) => null,
      (m) => m,
    );
    if (map1 == null || map2 == null) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.failure,
          fatalFailure: () => map1 == null
              ? leg1MapValid.fold((f) => f, (_) => null)
              : leg2MapValid.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    final preHeld1 = _extractActiveSelfHeldIds(
      leg1Map,
    ).take(event.requiredSeatCount).toList(growable: false);
    final preHeld2 = _extractActiveSelfHeldIds(
      leg2Map,
    ).take(event.requiredSeatCount).toList(growable: false);
    final resumedExpiry = _earliestDateTime(
      preHeld1.isNotEmpty ? leg1Map.activeHoldExpiry : null,
      preHeld2.isNotEmpty ? leg2Map.activeHoldExpiry : null,
    );
    final remaining = _computeRemainingSeconds(resumedExpiry);
    if (resumedExpiry != null && remaining > 0) {
      _startCountdown();
    }

    emit(
      state.copyWith(
        status: SeatSelectionStatus.loaded,
        connectionDetails: () => conn,
        leg1Trip: () => conn.leg1,
        leg2Trip: () => conn.leg2,
        leg1Layout: () => leg1Layout,
        leg2Layout: () => leg2Layout,
        leg1SeatMap: () => leg1Map,
        leg2SeatMap: () => leg2Map,
        leg1SeatByCode: map1,
        leg2SeatByCode: map2,
        selectedLeg1SeatIds: preHeld1,
        selectedLeg2SeatIds: preHeld2,
        activeHoldExpiry: () => remaining > 0 ? resumedExpiry : null,
        remainingHoldSeconds: remaining,
        fatalFailure: () => null,
      ),
    );
  }

  Future<void> _onRefreshRequested(
    SeatSelectionRefreshRequested event,
    Emitter<SeatSelectionState> emit,
  ) async {
    if (state.leg1TripId.isEmpty ||
        state.isInitialLoading ||
        state.isRefreshing) {
      return;
    }

    emit(
      state.copyWith(
        isRefreshing: true,
        bannerFailure: () => null,
        inlineNoticeCode: () => null,
        holdReleasedNotice: false,
      ),
    );
    await _refreshMapsOnly(emit: emit, pruneUnavailableSelections: true);
    emit(state.copyWith(isRefreshing: false));
  }

  void _onSeatToggled(
    SeatSelectionSeatToggled event,
    Emitter<SeatSelectionState> emit,
  ) {
    if (state.isInitialLoading || state.isSubmitting) {
      return;
    }
    if (event.legIndex != 0 && (!state.isConnecting || event.legIndex != 1)) {
      return;
    }

    final map = event.legIndex == 0 ? state.leg1SeatMap : state.leg2SeatMap;
    if (map == null) {
      return;
    }

    TripSeatEntity? targetSeat;
    for (final s in map.seats) {
      if (s.id == event.seatId) {
        targetSeat = s;
        break;
      }
    }
    if (targetSeat == null || !targetSeat.isSelectable) {
      return;
    }

    final currentList = event.legIndex == 0
        ? state.selectedLeg1SeatIds
        : state.selectedLeg2SeatIds;

    if (currentList.contains(event.seatId)) {
      final updated = List<String>.unmodifiable(
        currentList.where((String id) => id != event.seatId),
      );
      emit(
        state.copyWith(
          status: SeatSelectionStatus.loaded,
          selectedLeg1SeatIds: event.legIndex == 0 ? updated : null,
          selectedLeg2SeatIds: event.legIndex == 1 ? updated : null,
          inlineNoticeCode: () => null,
          holdReleasedNotice: false,
          bannerFailure: () => null,
        ),
      );
      return;
    }

    if (currentList.length >= state.requiredSeatCount) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.loaded,
          inlineNoticeCode: () => 'seat_count_exceeded',
          holdReleasedNotice: false,
          bannerFailure: () => null,
        ),
      );
      return;
    }

    final updated = List<String>.unmodifiable(<String>[
      ...currentList,
      event.seatId,
    ]);
    emit(
      state.copyWith(
        status: SeatSelectionStatus.loaded,
        selectedLeg1SeatIds: event.legIndex == 0 ? updated : null,
        selectedLeg2SeatIds: event.legIndex == 1 ? updated : null,
        inlineNoticeCode: () => null,
        holdReleasedNotice: false,
        bannerFailure: () => null,
      ),
    );
  }

  void _onLegSwitched(
    SeatSelectionLegSwitched event,
    Emitter<SeatSelectionState> emit,
  ) {
    if (!state.isConnecting || (event.legIndex != 0 && event.legIndex != 1)) {
      return;
    }
    emit(
      state.copyWith(
        activeLegIndex: event.legIndex,
        inlineNoticeCode: () => null,
      ),
    );
  }

  void _onDeckSwitched(
    SeatSelectionDeckSwitched event,
    Emitter<SeatSelectionState> emit,
  ) {
    if (event.legIndex == 0) {
      emit(state.copyWith(leg1ActiveDeckIndex: event.deckIndex));
    } else if (event.legIndex == 1 && state.isConnecting) {
      emit(state.copyWith(leg2ActiveDeckIndex: event.deckIndex));
    }
  }

  Future<void> _onConfirmHoldRequested(
    SeatSelectionConfirmHoldRequested event,
    Emitter<SeatSelectionState> emit,
  ) async {
    if (state.isInitialLoading || state.isSubmitting) {
      return;
    }

    if (!state.isSelectionComplete) {
      emit(
        state.copyWith(
          status: SeatSelectionStatus.loaded,
          inlineNoticeCode: () => 'seat_selection_incomplete',
          holdReleasedNotice: false,
          bannerFailure: () => null,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isSubmitting: true,
        inlineNoticeCode: () => null,
        holdReleasedNotice: false,
        bannerFailure: () => null,
      ),
    );

    if (!state.isConnecting) {
      final previousHeldIds = _extractActiveSelfHeldIds(state.leg1SeatMap);
      final holdResult = await _acquireDirectSeatHoldUsecase(
        tripId: state.leg1TripId,
        seatIds: state.selectedLeg1SeatIds,
      );

      await holdResult.fold(
        (Failure failure) async {
          await _refreshMapsOnly(emit: emit, pruneUnavailableSelections: true);
          emit(
            state.copyWith(
              status: SeatSelectionStatus.loaded,
              isSubmitting: false,
              bannerFailure: () => failure,
            ),
          );
        },
        (TripSeatMapEntity updatedMap) async {
          final deselectedHeld = previousHeldIds
              .where((String id) => !state.selectedLeg1SeatIds.contains(id))
              .toList(growable: false);
          TripSeatMapEntity finalMap = updatedMap;
          if (deselectedHeld.isNotEmpty) {
            await _releaseSeatHoldsUsecase(
              targets: <SeatHoldReleaseTarget>[
                SeatHoldReleaseTarget(
                  tripId: state.leg1TripId,
                  seatIds: deselectedHeld,
                ),
              ],
            );
            final refreshed = await _getTripSeatMapUsecase(
              tripId: state.leg1TripId,
            );
            finalMap = refreshed.getOrElse(() => updatedMap);
          }

          final mapped = BusLayoutValidator.mapSeatsToTrip(
            layout: state.leg1Layout!,
            tripSeats: finalMap.seats,
          ).getOrElse(() => state.leg1SeatByCode);

          final expiry = finalMap.activeHoldExpiry;
          final remaining = _computeRemainingSeconds(expiry);
          if (expiry != null && remaining > 0) {
            _startCountdown();
          }

          emit(
            state.copyWith(
              status: SeatSelectionStatus.holdConfirmed,
              leg1SeatMap: () => finalMap,
              leg1SeatByCode: mapped,
              isSubmitting: false,
              activeHoldExpiry: () => remaining > 0 ? expiry : null,
              remainingHoldSeconds: remaining,
              bannerFailure: () => null,
              inlineNoticeCode: () => null,
            ),
          );
        },
      );
      return;
    }

    // Connecting Journey atomic hold acquisition across both legs.
    final leg2Id = state.leg2TripId!;
    final previousHeld1 = _extractActiveSelfHeldIds(state.leg1SeatMap);
    final previousHeld2 = _extractActiveSelfHeldIds(state.leg2SeatMap);

    final holdResult = await _acquireConnectingSeatHoldUsecase(
      leg1TripId: state.leg1TripId,
      leg1SeatIds: state.selectedLeg1SeatIds,
      leg2TripId: leg2Id,
      leg2SeatIds: state.selectedLeg2SeatIds,
    );

    await holdResult.fold(
      (Failure failure) async {
        // Refresh BOTH legs after atomic rollback; never claim partial leg hold.
        await _refreshMapsOnly(emit: emit, pruneUnavailableSelections: true);
        emit(
          state.copyWith(
            status: SeatSelectionStatus.loaded,
            isSubmitting: false,
            bannerFailure: () => failure,
          ),
        );
      },
      (ConnectingSeatHoldResultEntity result) async {
        final deselected1 = previousHeld1
            .where((String id) => !state.selectedLeg1SeatIds.contains(id))
            .toList(growable: false);
        final deselected2 = previousHeld2
            .where((String id) => !state.selectedLeg2SeatIds.contains(id))
            .toList(growable: false);

        var finalLeg1Map = result.leg1SeatMap;
        var finalLeg2Map = result.leg2SeatMap;

        if (deselected1.isNotEmpty || deselected2.isNotEmpty) {
          await _releaseSeatHoldsUsecase(
            targets: <SeatHoldReleaseTarget>[
              if (deselected1.isNotEmpty)
                SeatHoldReleaseTarget(
                  tripId: state.leg1TripId,
                  seatIds: deselected1,
                ),
              if (deselected2.isNotEmpty)
                SeatHoldReleaseTarget(tripId: leg2Id, seatIds: deselected2),
            ],
          );
          final r1 = await _getTripSeatMapUsecase(tripId: state.leg1TripId);
          final r2 = await _getTripSeatMapUsecase(tripId: leg2Id);
          finalLeg1Map = r1.getOrElse(() => result.leg1SeatMap);
          finalLeg2Map = r2.getOrElse(() => result.leg2SeatMap);
        }

        final mapped1 = BusLayoutValidator.mapSeatsToTrip(
          layout: state.leg1Layout!,
          tripSeats: finalLeg1Map.seats,
        ).getOrElse(() => state.leg1SeatByCode);
        final mapped2 = BusLayoutValidator.mapSeatsToTrip(
          layout: state.leg2Layout!,
          tripSeats: finalLeg2Map.seats,
        ).getOrElse(() => state.leg2SeatByCode);

        final expiry = result.sharedHoldExpiry;
        final remaining = _computeRemainingSeconds(expiry);
        if (remaining > 0) {
          _startCountdown();
        }

        emit(
          state.copyWith(
            status: SeatSelectionStatus.holdConfirmed,
            leg1SeatMap: () => finalLeg1Map,
            leg2SeatMap: () => finalLeg2Map,
            leg1SeatByCode: mapped1,
            leg2SeatByCode: mapped2,
            isSubmitting: false,
            activeHoldExpiry: () => remaining > 0 ? expiry : null,
            remainingHoldSeconds: remaining,
            bannerFailure: () => null,
            inlineNoticeCode: () => null,
          ),
        );
      },
    );
  }

  Future<void> _onReleaseHoldRequested(
    SeatSelectionReleaseHoldRequested event,
    Emitter<SeatSelectionState> emit,
  ) async {
    if (state.leg1TripId.isEmpty || state.isSubmitting) {
      return;
    }

    emit(
      state.copyWith(
        isSubmitting: true,
        bannerFailure: () => null,
        inlineNoticeCode: () => null,
      ),
    );

    final targets = <SeatHoldReleaseTarget>[
      SeatHoldReleaseTarget(tripId: state.leg1TripId),
      if (state.isConnecting && state.leg2TripId != null)
        SeatHoldReleaseTarget(tripId: state.leg2TripId!),
    ];
    final releaseResult = await _releaseSeatHoldsUsecase(targets: targets);

    await releaseResult.fold(
      (Failure failure) async {
        await _refreshMapsOnly(emit: emit, pruneUnavailableSelections: false);
        emit(
          state.copyWith(
            status: SeatSelectionStatus.loaded,
            isSubmitting: false,
            bannerFailure: () => failure,
          ),
        );
      },
      (_) async {
        _stopCountdown();
        await _refreshMapsOnly(emit: emit, pruneUnavailableSelections: true);
        emit(
          state.copyWith(
            status: SeatSelectionStatus.loaded,
            selectedLeg1SeatIds: const <String>[],
            selectedLeg2SeatIds: const <String>[],
            activeHoldExpiry: () => null,
            remainingHoldSeconds: 0,
            holdReleasedNotice: true,
            isSubmitting: false,
            bannerFailure: () => null,
          ),
        );
      },
    );
  }

  void _onHoldTicked(
    SeatSelectionHoldTicked event,
    Emitter<SeatSelectionState> emit,
  ) {
    final expiry = state.activeHoldExpiry;
    if (expiry == null) {
      _stopCountdown();
      return;
    }

    final remaining = _computeRemainingSeconds(expiry);
    if (remaining <= 0) {
      add(const SeatSelectionHoldExpired());
      return;
    }

    if (remaining != state.remainingHoldSeconds) {
      emit(state.copyWith(remainingHoldSeconds: remaining));
    }
  }

  Future<void> _onHoldExpired(
    SeatSelectionHoldExpired event,
    Emitter<SeatSelectionState> emit,
  ) async {
    _stopCountdown();
    await _refreshMapsOnly(emit: emit, pruneUnavailableSelections: true);
    emit(
      state.copyWith(
        status: SeatSelectionStatus.loaded,
        selectedLeg1SeatIds: const <String>[],
        selectedLeg2SeatIds: const <String>[],
        activeHoldExpiry: () => null,
        remainingHoldSeconds: 0,
        inlineNoticeCode: () => 'hold_expired',
        holdReleasedNotice: false,
        bannerFailure: () =>
            const Failure(type: FailureType.holdExpired, code: 'hold_expired'),
      ),
    );
  }

  Future<void> _refreshMapsOnly({
    required Emitter<SeatSelectionState> emit,
    required bool pruneUnavailableSelections,
  }) async {
    final generation = _loadGeneration;
    final leg1MapRes = await _getTripSeatMapUsecase(tripId: state.leg1TripId);
    if (generation != _loadGeneration || isClosed) return;
    final TripSeatMapEntity? leg1Map = leg1MapRes.fold((_) => null, (m) => m);
    if (leg1Map == null) {
      emit(
        state.copyWith(
          bannerFailure: () => leg1MapRes.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    final mapped1 = state.leg1Layout != null
        ? BusLayoutValidator.mapSeatsToTrip(
            layout: state.leg1Layout!,
            tripSeats: leg1Map.seats,
          ).getOrElse(() => state.leg1SeatByCode)
        : state.leg1SeatByCode;

    final prunedLeg1 = pruneUnavailableSelections
        ? _pruneUnavailable(state.selectedLeg1SeatIds, leg1Map)
        : state.selectedLeg1SeatIds;

    TripSeatMapEntity? leg2Map = state.leg2SeatMap;
    Map<String, TripSeatEntity> mapped2 = state.leg2SeatByCode;
    List<String> prunedLeg2 = state.selectedLeg2SeatIds;

    if (state.isConnecting && state.leg2TripId != null) {
      final leg2MapRes = await _getTripSeatMapUsecase(
        tripId: state.leg2TripId!,
      );
      final fetched2 = leg2MapRes.fold((_) => null, (m) => m);
      if (fetched2 != null) {
        leg2Map = fetched2;
        if (state.leg2Layout != null) {
          mapped2 = BusLayoutValidator.mapSeatsToTrip(
            layout: state.leg2Layout!,
            tripSeats: fetched2.seats,
          ).getOrElse(() => state.leg2SeatByCode);
        }
        if (pruneUnavailableSelections) {
          prunedLeg2 = _pruneUnavailable(state.selectedLeg2SeatIds, fetched2);
        }
      }
    }

    final nextExpiry = state.isConnecting
        ? _earliestDateTime(leg1Map.activeHoldExpiry, leg2Map?.activeHoldExpiry)
        : leg1Map.activeHoldExpiry;
    final remaining = _computeRemainingSeconds(nextExpiry);
    if (nextExpiry == null || remaining <= 0) {
      _stopCountdown();
    }

    emit(
      state.copyWith(
        leg1SeatMap: () => leg1Map,
        leg2SeatMap: () => leg2Map,
        leg1SeatByCode: mapped1,
        leg2SeatByCode: mapped2,
        selectedLeg1SeatIds: prunedLeg1,
        selectedLeg2SeatIds: prunedLeg2,
        activeHoldExpiry: () => remaining > 0 ? nextExpiry : null,
        remainingHoldSeconds: remaining,
      ),
    );
  }

  List<String> _pruneUnavailable(
    List<String> selectedIds,
    TripSeatMapEntity map,
  ) {
    final selectableIds = map.seats
        .where((TripSeatEntity s) => s.isSelectable)
        .map((TripSeatEntity s) => s.id)
        .toSet();
    return List<String>.unmodifiable(selectedIds.where(selectableIds.contains));
  }

  List<String> _extractActiveSelfHeldIds(TripSeatMapEntity? map) {
    if (map == null) {
      return const <String>[];
    }
    return map.seats
        .where(
          (TripSeatEntity s) => s.status == SeatAvailabilityStatus.heldBySelf,
        )
        .map((TripSeatEntity s) => s.id)
        .toList(growable: false);
  }

  DateTime? _earliestDateTime(DateTime? a, DateTime? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a.isBefore(b) ? a : b;
  }

  int _computeRemainingSeconds(DateTime? expiry) {
    if (expiry == null) {
      return 0;
    }
    final diffMs = expiry.toUtc().millisecondsSinceEpoch - _clock.nowUtcMs();
    if (diffMs <= 0) {
      return 0;
    }
    return math.max(1, (diffMs / 1000).ceil());
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => add(const SeatSelectionHoldTicked()),
    );
  }

  void _stopCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  @override
  Future<void> close() async {
    _stopCountdown();
    return super.close();
  }
}
