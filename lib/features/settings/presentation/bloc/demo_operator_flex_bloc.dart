import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/bloc_session_helpers.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_decide_demo_operator_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_demo_operator_requests_usecase.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_state.dart';

/// Presentation state manager for the Demo Operator Ticket Flex review workflow
/// (`D6`, `Q-06`).
@injectable
class DemoOperatorFlexBloc
    extends Bloc<DemoOperatorFlexEvent, DemoOperatorFlexState> {
  DemoOperatorFlexBloc(
    this._loadRequestsUsecase,
    this._decideRequestUsecase,
    this._sessionBloc,
  ) : super(const DemoOperatorFlexState.initial()) {
    on<DemoOperatorFlexStarted>(
      _onStarted,
      transformer: concurrentSessionBlocEvents,
    );
    on<DemoOperatorFlexRefreshRequested>(
      _onRefreshRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<DemoOperatorFlexRetryRequested>(
      _onRetryRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<DemoOperatorFlexDecisionSubmitted>(
      _onDecisionSubmitted,
      transformer: concurrentSessionBlocEvents,
    );
    on<DemoOperatorFlexReset>(
      _onReset,
      transformer: concurrentSessionBlocEvents,
    );
    on<DemoOperatorFlexSessionChanged>(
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
      add(DemoOperatorFlexSessionChanged(next));
    });
  }

  final ILoadDemoOperatorRequestsUsecase _loadRequestsUsecase;
  final IDecideDemoOperatorRequestUsecase _decideRequestUsecase;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  String? _lastSessionUserId;
  int _operationGeneration = 0;
  int _loadSequence = 0;
  String? _inFlightLoadKey;
  final Set<String> _decidingRequestIds = <String>{};

  Future<void> _onStarted(
    DemoOperatorFlexStarted event,
    Emitter<DemoOperatorFlexState> emit,
  ) async {
    await _loadPendingRequests(
      emit: emit,
      languageCode: _normalizeLanguage(event.languageCode),
    );
  }

  Future<void> _onRefreshRequested(
    DemoOperatorFlexRefreshRequested event,
    Emitter<DemoOperatorFlexState> emit,
  ) async {
    await _loadPendingRequests(
      emit: emit,
      languageCode: _normalizeLanguage(
        event.languageCode ?? state.languageCode,
      ),
    );
  }

  Future<void> _onRetryRequested(
    DemoOperatorFlexRetryRequested event,
    Emitter<DemoOperatorFlexState> emit,
  ) async {
    await _loadPendingRequests(
      emit: emit,
      languageCode: _normalizeLanguage(
        event.languageCode ?? state.languageCode,
      ),
    );
  }

  Future<void> _loadPendingRequests({
    required Emitter<DemoOperatorFlexState> emit,
    required String languageCode,
  }) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const DemoOperatorFlexState.unauthenticated());
      return;
    }

    final dedupKey = 'op|$expectedUserId|$languageCode';
    if (_inFlightLoadKey == dedupKey) {
      return;
    }

    final generation = _operationGeneration;
    final loadSeq = ++_loadSequence;
    _inFlightLoadKey = dedupKey;

    emit(
      state.copyWith(
        status: DemoOperatorFlexStatus.loading,
        clearLastDecision: true,
        languageCode: languageCode,
        clearFailure: true,
      ),
    );

    final result = await _loadRequestsUsecase(languageCode: languageCode);

    if (_isStale(generation, expectedUserId)) {
      return;
    }
    if (_inFlightLoadKey == dedupKey) {
      _inFlightLoadKey = null;
    }
    if (loadSeq != _loadSequence) {
      return;
    }

    result.fold(
      (Failure failure) => _emitFailure(emit, failure, languageCode),
      (List<DemoOperatorFlexRequestEntity> requests) {
        final immutableList = List<DemoOperatorFlexRequestEntity>.unmodifiable(
          requests,
        );
        emit(
          state.copyWith(
            status: immutableList.isEmpty
                ? DemoOperatorFlexStatus.empty
                : DemoOperatorFlexStatus.loaded,
            requests: immutableList,
            languageCode: languageCode,
            clearFailure: true,
          ),
        );
      },
    );
  }

  Future<void> _onDecisionSubmitted(
    DemoOperatorFlexDecisionSubmitted event,
    Emitter<DemoOperatorFlexState> emit,
  ) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const DemoOperatorFlexState.unauthenticated());
      return;
    }

    final languageCode = _normalizeLanguage(
      event.languageCode ?? state.languageCode,
    );
    final requestId = event.requestId.trim();
    if (requestId.isEmpty) {
      emit(
        state.copyWith(
          status: DemoOperatorFlexStatus.failure,
          languageCode: languageCode,
          failureType: FailureType.validation,
          failureCode: 'request_id_required',
        ),
      );
      return;
    }

    if (_decidingRequestIds.contains(requestId)) {
      return;
    }

    final generation = _operationGeneration;
    _decidingRequestIds.add(requestId);

    emit(
      state.copyWith(
        status: DemoOperatorFlexStatus.submittingDecision,
        clearLastDecision: true,
        decidingRequestIds: Set<String>.unmodifiable(_decidingRequestIds),
        languageCode: languageCode,
        clearFailure: true,
      ),
    );

    final result = await _decideRequestUsecase(
      requestId: requestId,
      decision: event.decision,
      languageCode: languageCode,
    );

    if (_isStale(generation, expectedUserId)) {
      return;
    }
    _decidingRequestIds.remove(requestId);

    Failure? mutationFailure;
    DemoOperatorFlexDecisionEntity? decisionOutcome;
    result.fold(
      (Failure failure) => mutationFailure = failure,
      (DemoOperatorFlexDecisionEntity decided) => decisionOutcome = decided,
    );

    if (mutationFailure != null) {
      _emitFailure(emit, mutationFailure!, languageCode);
      return;
    }

    final decided = decisionOutcome!;
    final refreshSeq = ++_loadSequence;
    final refreshResult = await _loadRequestsUsecase(
      languageCode: languageCode,
    );

    if (_isStale(generation, expectedUserId)) {
      return;
    }

    Failure? refreshAuthFailure;
    List<DemoOperatorFlexRequestEntity> nextRequests = state.requests
        .where((DemoOperatorFlexRequestEntity r) => r.requestId != requestId)
        .toList(growable: false);
    refreshResult.fold(
      (Failure failure) {
        if (failure.type == FailureType.unauthorized) {
          refreshAuthFailure = failure;
        }
      },
      (List<DemoOperatorFlexRequestEntity> list) =>
          nextRequests = List<DemoOperatorFlexRequestEntity>.unmodifiable(list),
    );

    if (refreshAuthFailure != null) {
      _invalidateWorkflowState();
      emit(const DemoOperatorFlexState.unauthenticated());
      return;
    }
    if (refreshSeq != _loadSequence) {
      return;
    }

    emit(
      state.copyWith(
        status: DemoOperatorFlexStatus.decisionSucceeded,
        requests: List<DemoOperatorFlexRequestEntity>.unmodifiable(
          nextRequests,
        ),
        lastDecision: decided,
        decidingRequestIds: Set<String>.unmodifiable(_decidingRequestIds),
        languageCode: languageCode,
        clearFailure: true,
      ),
    );
  }

  Future<void> _onReset(
    DemoOperatorFlexReset event,
    Emitter<DemoOperatorFlexState> emit,
  ) async {
    _invalidateWorkflowState();
    emit(const DemoOperatorFlexState.initial());
  }

  Future<void> _onSessionChanged(
    DemoOperatorFlexSessionChanged event,
    Emitter<DemoOperatorFlexState> emit,
  ) async {
    final liveAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    final eventAuthUserId = normalizeAuthenticatedSessionUserId(event.session);

    _invalidateWorkflowState();

    if (liveAuthUserId == null || eventAuthUserId == null) {
      emit(const DemoOperatorFlexState.unauthenticated());
      return;
    }

    emit(const DemoOperatorFlexState.initial());
  }

  void _emitFailure(
    Emitter<DemoOperatorFlexState> emit,
    Failure failure,
    String languageCode,
  ) {
    if (failure.type == FailureType.unauthorized) {
      _invalidateWorkflowState();
      emit(const DemoOperatorFlexState.unauthenticated());
      return;
    }
    emit(
      state.copyWith(
        status: DemoOperatorFlexStatus.failure,
        decidingRequestIds: Set<String>.unmodifiable(_decidingRequestIds),
        languageCode: languageCode,
        failureType: failure.type,
        failureCode: failure.code,
      ),
    );
  }

  bool _isStale(int generation, String expectedUserId) =>
      generation != _operationGeneration ||
      isClosed ||
      normalizeAuthenticatedSessionUserId(_sessionBloc.state) != expectedUserId;

  String _normalizeLanguage(String raw) {
    final normalized = raw.trim().toLowerCase();
    return normalized == 'bn' ? 'bn' : 'en';
  }

  void _invalidateWorkflowState() {
    _operationGeneration++;
    _loadSequence++;
    _inFlightLoadKey = null;
    _decidingRequestIds.clear();
  }

  @override
  Future<void> close() async {
    _invalidateWorkflowState();
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    return super.close();
  }
}
