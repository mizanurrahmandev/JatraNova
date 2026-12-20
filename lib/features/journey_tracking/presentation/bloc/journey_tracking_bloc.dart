import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/bloc_session_helpers.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_advance_demo_tracking_stage_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_load_journey_tracking_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_reset_demo_tracking_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_simulate_tracking_delay_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/journey_tracking_auth_guard.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_event.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_state.dart';

/// Presentation BLoC for Journey Tracking (`Step 2`).
///
/// Delegates eligibility verification, booking-level Direct/Transit tracking
/// loading, stage advancement, +15m delay simulation, and reset exclusively to
/// Step 1/1.1 domain use cases, while enforcing strict [SessionBloc] isolation
/// and monotonic generation guards.
@injectable
class JourneyTrackingBloc
    extends Bloc<JourneyTrackingEvent, JourneyTrackingState> {
  JourneyTrackingBloc(
    this._loadJourneyTrackingUsecase,
    this._advanceDemoTrackingStageUsecase,
    this._simulateTrackingDelayUsecase,
    this._resetDemoTrackingUsecase,
    this._sessionBloc,
  ) : super(const JourneyTrackingState.initial()) {
    on<JourneyTrackingStarted>(
      _onStarted,
      transformer: concurrentSessionBlocEvents,
    );
    on<JourneyTrackingRefreshRequested>(
      _onRefreshRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<JourneyTrackingAdvanceStageRequested>(
      _onAdvanceStageRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<JourneyTrackingDelaySimulated>(
      _onDelaySimulated,
      transformer: concurrentSessionBlocEvents,
    );
    on<JourneyTrackingResetRequested>(
      _onResetRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<JourneyTrackingSessionChanged>(
      _onSessionChanged,
      transformer: concurrentSessionBlocEvents,
    );

    _lastSessionUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextUserId = normalizeAuthenticatedSessionUserId(next);
      if (nextUserId == _lastSessionUserId) {
        return;
      }
      _lastSessionUserId = nextUserId;
      if (!isClosed) {
        add(JourneyTrackingSessionChanged(next));
      }
    });
  }

  final ILoadJourneyTrackingUsecase _loadJourneyTrackingUsecase;
  final IAdvanceDemoTrackingStageUsecase _advanceDemoTrackingStageUsecase;
  final ISimulateTrackingDelayUsecase _simulateTrackingDelayUsecase;
  final IResetDemoTrackingUsecase _resetDemoTrackingUsecase;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  int _operationGeneration = 0;
  String? _inFlightLoadKey;
  String? _lastSessionUserId;
  bool _isMutating = false;

  String? _activeTicketNumber;
  String? _activeGuestMobile;

  Future<void> _onStarted(
    JourneyTrackingStarted event,
    Emitter<JourneyTrackingState> emit,
  ) async {
    final trimmedTicket = event.ticketNumber.trim();
    final languageCode = normalizeJourneyTrackingLanguageCode(
      event.languageCode,
    );
    if (trimmedTicket.isEmpty) {
      _invalidateContext();
      emit(
        JourneyTrackingState(
          status: JourneyTrackingStatus.error,
          languageCode: languageCode,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    final authUserId = normalizeAuthenticatedSessionUserId(_sessionBloc.state);
    final guestMobile = authUserId == null ? event.guestMobile : null;

    await _load(
      emit: emit,
      ticketNumber: trimmedTicket,
      guestMobile: guestMobile,
      languageCode: languageCode,
      forceReload: event.forceRefresh,
    );
  }

  Future<void> _onRefreshRequested(
    JourneyTrackingRefreshRequested event,
    Emitter<JourneyTrackingState> emit,
  ) async {
    final authUserId = normalizeAuthenticatedSessionUserId(_sessionBloc.state);
    final targetTicket =
        event.ticketNumber?.trim() ?? _activeTicketNumber?.trim() ?? '';
    final languageCode = normalizeJourneyTrackingLanguageCode(
      event.languageCode ?? state.languageCode,
    );

    if (targetTicket.isEmpty) {
      if (authUserId == null &&
          event.guestMobile == null &&
          _activeGuestMobile == null) {
        emit(JourneyTrackingState.unauthorized(languageCode: languageCode));
        return;
      }
      emit(
        JourneyTrackingState(
          status: JourneyTrackingStatus.error,
          languageCode: languageCode,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    final nextGuestMobile = authUserId == null
        ? (event.guestMobile ?? _activeGuestMobile)
        : null;

    await _load(
      emit: emit,
      ticketNumber: targetTicket,
      guestMobile: nextGuestMobile,
      languageCode: languageCode,
      forceReload: true,
    );
  }

  Future<void> _onAdvanceStageRequested(
    JourneyTrackingAdvanceStageRequested event,
    Emitter<JourneyTrackingState> emit,
  ) => _executeMutation(
    emit: emit,
    mutationType: JourneyTrackingMutationType.advanceStage,
    eventTicketNumber: event.ticketNumber,
    expectedStage: event.expectedStage,
    languageCode: event.languageCode,
  );

  Future<void> _onDelaySimulated(
    JourneyTrackingDelaySimulated event,
    Emitter<JourneyTrackingState> emit,
  ) => _executeMutation(
    emit: emit,
    mutationType: JourneyTrackingMutationType.simulateDelay,
    eventTicketNumber: event.ticketNumber,
    expectedStage: event.expectedStage,
    expectedTotalDelayMinutes: event.expectedTotalDelayMinutes,
    languageCode: event.languageCode,
  );

  Future<void> _onResetRequested(
    JourneyTrackingResetRequested event,
    Emitter<JourneyTrackingState> emit,
  ) => _executeMutation(
    emit: emit,
    mutationType: JourneyTrackingMutationType.resetTracking,
    eventTicketNumber: event.ticketNumber,
    languageCode: event.languageCode,
  );

  Future<void> _onSessionChanged(
    JourneyTrackingSessionChanged event,
    Emitter<JourneyTrackingState> emit,
  ) async {
    final liveAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    final eventAuthUserId = normalizeAuthenticatedSessionUserId(event.session);

    // Immediately invalidate any in-flight load/mutation and purge prior user
    // or guest tracking state so previous user data can never leak across turns.
    _operationGeneration++;
    _inFlightLoadKey = null;
    _isMutating = false;
    _activeGuestMobile = null;

    if (liveAuthUserId == null || eventAuthUserId == null) {
      if (event.session.status != SessionStatus.initial) {
        _activeTicketNumber = null;
      }
      emit(
        JourneyTrackingState.unauthorized(languageCode: state.languageCode),
      );
      return;
    }

    final currentTicket = _activeTicketNumber?.trim();
    if (currentTicket == null || currentTicket.isEmpty) {
      emit(JourneyTrackingState.initial(languageCode: state.languageCode));
      return;
    }

    await _load(
      emit: emit,
      ticketNumber: currentTicket,
      guestMobile: null,
      languageCode: state.languageCode,
      forceReload: true,
      clearPreviousTracking: true,
    );
  }

  Future<void> _load({
    required Emitter<JourneyTrackingState> emit,
    required String ticketNumber,
    required String? guestMobile,
    required String languageCode,
    required bool forceReload,
    bool clearPreviousTracking = false,
  }) async {
    final expectedAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );

    final isSwitchingTicket =
        clearPreviousTracking ||
        (_activeTicketNumber != null && _activeTicketNumber != ticketNumber);
    _activeTicketNumber = ticketNumber;
    _activeGuestMobile = expectedAuthUserId == null ? guestMobile : null;

    if (expectedAuthUserId == null && guestMobile == null) {
      _operationGeneration++;
      _inFlightLoadKey = null;
      _isMutating = false;
      emit(
        JourneyTrackingState.unauthorized(
          languageCode: languageCode,
          ticketNumber: ticketNumber,
        ),
      );
      return;
    }

    final scopeKey = _buildScopeKey(expectedAuthUserId, _activeGuestMobile);
    final requestKey = '$scopeKey|$ticketNumber|$languageCode';
    if (!forceReload && state.isLoading && _inFlightLoadKey == requestKey) {
      return;
    }

    final generation = ++_operationGeneration;
    _inFlightLoadKey = requestKey;
    _isMutating = false;

    final retainedTracking = !isSwitchingTicket && state.tracking?.ticketNumber == ticketNumber
        ? state.tracking
        : null;

    emit(
      JourneyTrackingState(
        status: JourneyTrackingStatus.loading,
        ticketNumber: ticketNumber,
        languageCode: languageCode,
        tracking: clearPreviousTracking ? null : retainedTracking,
      ),
    );

    final result = await _loadJourneyTrackingUsecase(
      ticketNumber: ticketNumber,
      guestMobile: expectedAuthUserId == null ? _activeGuestMobile : null,
      languageCode: languageCode,
    );

    if (_isStaleOperation(generation, expectedAuthUserId)) {
      return;
    }
    if (_inFlightLoadKey == requestKey) {
      _inFlightLoadKey = null;
    }

    result.fold(
      (Failure failure) {
        if (failure.type == FailureType.unauthorized) {
          _activeGuestMobile = null;
          emit(
            JourneyTrackingState.unauthorized(
              languageCode: languageCode,
              ticketNumber: ticketNumber,
              failureCode: failure.code ?? 'auth_required',
            ),
          );
          return;
        }
        emit(
          JourneyTrackingState(
            status: JourneyTrackingStatus.error,
            ticketNumber: ticketNumber,
            languageCode: languageCode,
            failureType: failure.type,
            failureCode: failure.code,
          ),
        );
      },
      (JourneyTrackingLoadResult loadResult) {
        emit(
          _mapLoadResultToState(
            loadResult: loadResult,
            ticketNumber: ticketNumber,
            languageCode: languageCode,
            targetStatus: JourneyTrackingStatus.loaded,
          ),
        );
      },
    );
  }

  Future<void> _executeMutation({
    required Emitter<JourneyTrackingState> emit,
    required JourneyTrackingMutationType mutationType,
    String? eventTicketNumber,
    DemoTrackingStage? expectedStage,
    int? expectedTotalDelayMinutes,
    String? languageCode,
  }) async {
    if (_isMutating || state.isMutating) {
      return;
    }

    final expectedAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    final resolvedLanguage = normalizeJourneyTrackingLanguageCode(
      languageCode ?? state.languageCode,
    );
    final resolvedTicket =
        (eventTicketNumber ?? state.tracking?.ticketNumber ?? _activeTicketNumber)
            ?.trim() ??
        '';

    if (resolvedTicket.isEmpty) {
      emit(
        JourneyTrackingState(
          status: JourneyTrackingStatus.error,
          languageCode: resolvedLanguage,
          activeMutation: mutationType,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    final matchingCurrent =
        state.tracking != null && state.tracking!.ticketNumber == resolvedTicket
        ? state.tracking
        : null;

    if (expectedAuthUserId == null) {
      final hasReadOnlyGuestView =
          matchingCurrent != null && matchingCurrent.isReadOnly;
      emit(
        JourneyTrackingState.unauthorized(
          languageCode: resolvedLanguage,
          ticketNumber: resolvedTicket,
          tracking: hasReadOnlyGuestView ? matchingCurrent : null,
          activeMutation: mutationType,
          failureCode: hasReadOnlyGuestView
              ? 'guest_mutation_forbidden'
              : 'auth_required',
        ),
      );
      return;
    }

    // Reject stale caller expectation immediately against the loaded snapshot
    // and perform an authoritative reload to synchronize UI state.
    if (matchingCurrent != null &&
        expectedStage != null &&
        expectedStage != matchingCurrent.stage) {
      await _reloadAfterMutationFailure(
        emit: emit,
        expectedAuthUserId: expectedAuthUserId,
        ticketNumber: resolvedTicket,
        languageCode: resolvedLanguage,
        mutationType: mutationType,
        mutationFailure: const Failure(
          type: FailureType.conflict,
          code: 'stale_tracking_stage',
        ),
        fallbackTracking: matchingCurrent,
      );
      return;
    }

    final generation = ++_operationGeneration;
    _inFlightLoadKey = null;
    _isMutating = true;
    _activeTicketNumber = resolvedTicket;
    _activeGuestMobile = null;

    emit(
      JourneyTrackingState(
        status: JourneyTrackingStatus.mutating,
        ticketNumber: resolvedTicket,
        languageCode: resolvedLanguage,
        tracking: matchingCurrent,
        activeMutation: mutationType,
      ),
    );

    final effectiveExpectedStage = expectedStage ?? matchingCurrent?.stage;
    final effectiveExpectedDelay =
        expectedTotalDelayMinutes ??
        matchingCurrent?.etaSummary.totalEffectiveDelayMinutes;

    late final Either<Failure, JourneyTrackingEntity> mutationResult;
    switch (mutationType) {
      case JourneyTrackingMutationType.advanceStage:
        mutationResult = await _advanceDemoTrackingStageUsecase(
          ticketNumber: resolvedTicket,
          languageCode: resolvedLanguage,
          expectedStage: effectiveExpectedStage,
        );
      case JourneyTrackingMutationType.simulateDelay:
        mutationResult = await _simulateTrackingDelayUsecase(
          ticketNumber: resolvedTicket,
          languageCode: resolvedLanguage,
          expectedStage: effectiveExpectedStage,
          expectedTotalDelayMinutes: effectiveExpectedDelay,
        );
      case JourneyTrackingMutationType.resetTracking:
        mutationResult = await _resetDemoTrackingUsecase(
          ticketNumber: resolvedTicket,
          languageCode: resolvedLanguage,
        );
    }

    if (_isStaleOperation(generation, expectedAuthUserId)) {
      return;
    }

    await mutationResult.fold<Future<void>>(
      (Failure failure) async {
        _isMutating = false;
        if (failure.type == FailureType.unauthorized) {
          _invalidateContext();
          emit(
            JourneyTrackingState.unauthorized(
              languageCode: resolvedLanguage,
              ticketNumber: resolvedTicket,
              activeMutation: mutationType,
              failureCode: failure.code ?? 'auth_required',
            ),
          );
          return;
        }
        await _reloadAfterMutationFailureWithGeneration(
          emit: emit,
          generation: generation,
          expectedAuthUserId: expectedAuthUserId,
          ticketNumber: resolvedTicket,
          languageCode: resolvedLanguage,
          mutationType: mutationType,
          mutationFailure: failure,
          fallbackTracking: matchingCurrent,
        );
      },
      (JourneyTrackingEntity mutatedEntity) async {
        final reloadResult = await _loadJourneyTrackingUsecase(
          ticketNumber: resolvedTicket,
          languageCode: resolvedLanguage,
        );
        if (_isStaleOperation(generation, expectedAuthUserId)) {
          return;
        }
        _isMutating = false;

        reloadResult.fold(
          (Failure reloadFailure) {
            if (reloadFailure.type == FailureType.unauthorized) {
              _invalidateContext();
              emit(
                JourneyTrackingState.unauthorized(
                  languageCode: resolvedLanguage,
                  ticketNumber: resolvedTicket,
                  activeMutation: mutationType,
                  failureCode: reloadFailure.code ?? 'auth_required',
                ),
              );
              return;
            }
            emit(
              JourneyTrackingState(
                status: JourneyTrackingStatus.error,
                ticketNumber: resolvedTicket,
                languageCode: resolvedLanguage,
                tracking: mutatedEntity.isUnavailable ? null : mutatedEntity,
                activeMutation: mutationType,
                failureType: reloadFailure.type,
                failureCode: reloadFailure.code,
              ),
            );
          },
          (JourneyTrackingLoadResult loadResult) {
            emit(
              _mapLoadResultToState(
                loadResult: loadResult,
                ticketNumber: resolvedTicket,
                languageCode: resolvedLanguage,
                targetStatus: JourneyTrackingStatus.mutationSuccess,
                activeMutation: mutationType,
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _reloadAfterMutationFailure({
    required Emitter<JourneyTrackingState> emit,
    required String expectedAuthUserId,
    required String ticketNumber,
    required String languageCode,
    required JourneyTrackingMutationType mutationType,
    required Failure mutationFailure,
    JourneyTrackingEntity? fallbackTracking,
  }) async {
    final generation = ++_operationGeneration;
    _inFlightLoadKey = null;
    await _reloadAfterMutationFailureWithGeneration(
      emit: emit,
      generation: generation,
      expectedAuthUserId: expectedAuthUserId,
      ticketNumber: ticketNumber,
      languageCode: languageCode,
      mutationType: mutationType,
      mutationFailure: mutationFailure,
      fallbackTracking: fallbackTracking,
    );
  }

  Future<void> _reloadAfterMutationFailureWithGeneration({
    required Emitter<JourneyTrackingState> emit,
    required int generation,
    required String expectedAuthUserId,
    required String ticketNumber,
    required String languageCode,
    required JourneyTrackingMutationType mutationType,
    required Failure mutationFailure,
    JourneyTrackingEntity? fallbackTracking,
  }) async {
    final reloadResult = await _loadJourneyTrackingUsecase(
      ticketNumber: ticketNumber,
      languageCode: languageCode,
    );
    if (_isStaleOperation(generation, expectedAuthUserId)) {
      return;
    }

    reloadResult.fold(
      (Failure reloadFailure) {
        if (reloadFailure.type == FailureType.unauthorized) {
          _invalidateContext();
          emit(
            JourneyTrackingState.unauthorized(
              languageCode: languageCode,
              ticketNumber: ticketNumber,
              activeMutation: mutationType,
              failureCode: reloadFailure.code ?? 'auth_required',
            ),
          );
          return;
        }
        emit(
          JourneyTrackingState(
            status: JourneyTrackingStatus.error,
            ticketNumber: ticketNumber,
            languageCode: languageCode,
            tracking: fallbackTracking,
            activeMutation: mutationType,
            failureType: mutationFailure.type,
            failureCode: mutationFailure.code,
          ),
        );
      },
      (JourneyTrackingLoadResult loadResult) {
        if (loadResult.status == JourneyTrackingLoadStatus.found &&
            loadResult.tracking != null &&
            !loadResult.tracking!.isUnavailable) {
          emit(
            JourneyTrackingState(
              status: JourneyTrackingStatus.error,
              ticketNumber: loadResult.tracking!.ticketNumber,
              languageCode: languageCode,
              tracking: loadResult.tracking,
              loadStatus: loadResult.status,
              activeMutation: mutationType,
              failureType: mutationFailure.type,
              failureCode: mutationFailure.code,
            ),
          );
          return;
        }
        emit(
          _mapLoadResultToState(
            loadResult: loadResult,
            ticketNumber: ticketNumber,
            languageCode: languageCode,
            targetStatus: JourneyTrackingStatus.unavailable,
            activeMutation: mutationType,
            failureType: mutationFailure.type,
            failureCode: mutationFailure.code,
          ),
        );
      },
    );
  }

  JourneyTrackingState _mapLoadResultToState({
    required JourneyTrackingLoadResult loadResult,
    required String ticketNumber,
    required String languageCode,
    required JourneyTrackingStatus targetStatus,
    JourneyTrackingMutationType? activeMutation,
    FailureType? failureType,
    String? failureCode,
  }) {
    switch (loadResult.status) {
      case JourneyTrackingLoadStatus.found:
        final entity = loadResult.tracking;
        if (entity == null || entity.isUnavailable) {
          return JourneyTrackingState(
            status: JourneyTrackingStatus.unavailable,
            ticketNumber: ticketNumber,
            languageCode: languageCode,
            loadStatus: JourneyTrackingLoadStatus.ineligible,
            ineligibilityReason: TrackingIneligibilityReason.invalidJourneyLegs,
            activeMutation: activeMutation,
            failureType: failureType,
            failureCode: failureCode,
          );
        }
        return JourneyTrackingState(
          status: targetStatus,
          ticketNumber: entity.ticketNumber,
          languageCode: languageCode,
          tracking: entity,
          loadStatus: loadResult.status,
          activeMutation: activeMutation,
          failureType: failureType,
          failureCode: failureCode,
        );
      case JourneyTrackingLoadStatus.notFound:
      case JourneyTrackingLoadStatus.revokedExchanged:
      case JourneyTrackingLoadStatus.ineligible:
        return JourneyTrackingState(
          status: JourneyTrackingStatus.unavailable,
          ticketNumber: ticketNumber,
          languageCode: languageCode,
          loadStatus: loadResult.status,
          ineligibilityReason: loadResult.ineligibilityReason,
          activeMutation: activeMutation,
          failureType: failureType,
          failureCode: failureCode,
        );
    }
  }

  bool _isStaleOperation(int generation, String? expectedAuthUserId) {
    if (generation != _operationGeneration || isClosed) {
      return true;
    }
    final liveAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    return liveAuthUserId != expectedAuthUserId;
  }

  void _invalidateContext() {
    _operationGeneration++;
    _inFlightLoadKey = null;
    _isMutating = false;
    _activeTicketNumber = null;
    _activeGuestMobile = null;
  }

  static String _buildScopeKey(String? authUserId, String? guestMobile) {
    if (authUserId != null) {
      return 'auth:$authUserId';
    }
    final trimmedMobile = guestMobile?.trim();
    if (trimmedMobile != null && trimmedMobile.isNotEmpty) {
      return 'guest:${trimmedMobile.hashCode}';
    }
    return 'unauthenticated';
  }

  @override
  Future<void> close() async {
    _invalidateContext();
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    return super.close();
  }
}
