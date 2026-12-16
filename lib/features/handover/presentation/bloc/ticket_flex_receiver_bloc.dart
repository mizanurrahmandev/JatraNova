import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/bloc_session_helpers.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_accept_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_decline_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_receiver_ticket_flex_requests_usecase.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_state.dart';

/// Authenticated receiver BLoC for incoming Ticket Flex requests (`D6`, `D7B`).
@injectable
class TicketFlexReceiverBloc
    extends Bloc<TicketFlexReceiverEvent, TicketFlexReceiverState> {
  TicketFlexReceiverBloc(
    this._loadReceiverRequestsUsecase,
    this._acceptRequestUsecase,
    this._declineRequestUsecase,
    this._sessionBloc,
  ) : super(const TicketFlexReceiverState.initial()) {
    on<TicketFlexReceiverStarted>(
      _onStarted,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexReceiverRefreshRequested>(
      _onRefreshRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexReceiverRetryRequested>(
      _onRetryRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexReceiverAcceptSubmitted>(
      _onAcceptSubmitted,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexReceiverDeclineSubmitted>(
      _onDeclineSubmitted,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexReceiverReset>(
      _onReset,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexReceiverSessionChanged>(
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
      add(TicketFlexReceiverSessionChanged(next));
    });
  }

  final ILoadReceiverTicketFlexRequestsUsecase _loadReceiverRequestsUsecase;
  final IAcceptTicketFlexRequestUsecase _acceptRequestUsecase;
  final IDeclineTicketFlexRequestUsecase _declineRequestUsecase;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  String? _lastSessionUserId;
  int _operationGeneration = 0;
  int _loadSequence = 0;
  String? _inFlightLoadKey;
  final Set<String> _activeMutatingRequestIds = <String>{};

  Future<void> _onStarted(
    TicketFlexReceiverStarted event,
    Emitter<TicketFlexReceiverState> emit,
  ) async {
    await _loadRequests(
      emit: emit,
      languageCode: _normalizeLanguage(event.languageCode),
    );
  }

  Future<void> _onRefreshRequested(
    TicketFlexReceiverRefreshRequested event,
    Emitter<TicketFlexReceiverState> emit,
  ) async {
    await _loadRequests(
      emit: emit,
      languageCode: _normalizeLanguage(
        event.languageCode ?? state.languageCode,
      ),
    );
  }

  Future<void> _onRetryRequested(
    TicketFlexReceiverRetryRequested event,
    Emitter<TicketFlexReceiverState> emit,
  ) async {
    await _loadRequests(
      emit: emit,
      languageCode: _normalizeLanguage(
        event.languageCode ?? state.languageCode,
      ),
    );
  }

  Future<void> _loadRequests({
    required Emitter<TicketFlexReceiverState> emit,
    required String languageCode,
  }) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const TicketFlexReceiverState.unauthenticated());
      return;
    }

    final dedupKey = 'recv|$expectedUserId|$languageCode';
    if (_inFlightLoadKey == dedupKey) {
      return;
    }

    final generation = _operationGeneration;
    final loadSeq = ++_loadSequence;
    _inFlightLoadKey = dedupKey;

    emit(
      state.copyWith(
        status: TicketFlexReceiverStatus.loading,
        clearAcceptResult: true,
        clearDeclineResult: true,
        languageCode: languageCode,
        clearFailure: true,
      ),
    );

    final result = await _loadReceiverRequestsUsecase(
      languageCode: languageCode,
    );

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
      (List<ReceiverTicketFlexRequestEntity> requests) {
        final immutableList =
            List<ReceiverTicketFlexRequestEntity>.unmodifiable(requests);
        emit(
          state.copyWith(
            status: immutableList.isEmpty
                ? TicketFlexReceiverStatus.empty
                : TicketFlexReceiverStatus.loaded,
            requests: immutableList,
            languageCode: languageCode,
            clearFailure: true,
          ),
        );
      },
    );
  }

  Future<void> _onAcceptSubmitted(
    TicketFlexReceiverAcceptSubmitted event,
    Emitter<TicketFlexReceiverState> emit,
  ) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const TicketFlexReceiverState.unauthenticated());
      return;
    }

    final languageCode = _normalizeLanguage(
      event.languageCode ?? state.languageCode,
    );
    final requestId = event.requestId.trim();
    if (requestId.isEmpty) {
      emit(
        state.copyWith(
          status: TicketFlexReceiverStatus.failure,
          languageCode: languageCode,
          failureType: FailureType.validation,
          failureCode: 'request_id_required',
        ),
      );
      return;
    }

    if (_activeMutatingRequestIds.contains(requestId)) {
      return;
    }

    final generation = _operationGeneration;
    _activeMutatingRequestIds.add(requestId);

    emit(
      state.copyWith(
        status: TicketFlexReceiverStatus.submittingAccept,
        clearAcceptResult: true,
        clearDeclineResult: true,
        activeMutatingRequestIds: Set<String>.unmodifiable(
          _activeMutatingRequestIds,
        ),
        languageCode: languageCode,
        clearFailure: true,
      ),
    );

    final result = await _acceptRequestUsecase(
      requestId: requestId,
      languageCode: languageCode,
    );

    if (_isStale(generation, expectedUserId)) {
      return;
    }
    _activeMutatingRequestIds.remove(requestId);

    Failure? mutationFailure;
    ReceiverAcceptTicketFlexResultEntity? acceptedResult;
    result.fold(
      (Failure failure) => mutationFailure = failure,
      (ReceiverAcceptTicketFlexResultEntity accepted) =>
          acceptedResult = accepted,
    );

    if (mutationFailure != null) {
      _emitFailure(emit, mutationFailure!, languageCode);
      return;
    }

    final accepted = acceptedResult!;
    final refreshSeq = ++_loadSequence;
    final refreshResult = await _loadReceiverRequestsUsecase(
      languageCode: languageCode,
    );

    if (_isStale(generation, expectedUserId)) {
      return;
    }

    Failure? refreshAuthFailure;
    List<ReceiverTicketFlexRequestEntity> nextRequests = state.requests;
    refreshResult.fold(
      (Failure failure) {
        if (failure.type == FailureType.unauthorized) {
          refreshAuthFailure = failure;
        }
      },
      (List<ReceiverTicketFlexRequestEntity> list) => nextRequests =
          List<ReceiverTicketFlexRequestEntity>.unmodifiable(list),
    );

    if (refreshAuthFailure != null) {
      _invalidateWorkflowState();
      emit(const TicketFlexReceiverState.unauthenticated());
      return;
    }
    if (refreshSeq != _loadSequence) {
      return;
    }

    emit(
      state.copyWith(
        status: TicketFlexReceiverStatus.acceptSucceeded,
        requests: nextRequests,
        acceptResult: accepted,
        clearDeclineResult: true,
        activeMutatingRequestIds: Set<String>.unmodifiable(
          _activeMutatingRequestIds,
        ),
        languageCode: languageCode,
        clearFailure: true,
      ),
    );
  }

  Future<void> _onDeclineSubmitted(
    TicketFlexReceiverDeclineSubmitted event,
    Emitter<TicketFlexReceiverState> emit,
  ) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const TicketFlexReceiverState.unauthenticated());
      return;
    }

    final languageCode = _normalizeLanguage(
      event.languageCode ?? state.languageCode,
    );
    final requestId = event.requestId.trim();
    if (requestId.isEmpty) {
      emit(
        state.copyWith(
          status: TicketFlexReceiverStatus.failure,
          languageCode: languageCode,
          failureType: FailureType.validation,
          failureCode: 'request_id_required',
        ),
      );
      return;
    }

    if (_activeMutatingRequestIds.contains(requestId)) {
      return;
    }

    final generation = _operationGeneration;
    _activeMutatingRequestIds.add(requestId);

    emit(
      state.copyWith(
        status: TicketFlexReceiverStatus.submittingDecline,
        clearAcceptResult: true,
        clearDeclineResult: true,
        activeMutatingRequestIds: Set<String>.unmodifiable(
          _activeMutatingRequestIds,
        ),
        languageCode: languageCode,
        clearFailure: true,
      ),
    );

    final result = await _declineRequestUsecase(
      requestId: requestId,
      languageCode: languageCode,
    );

    if (_isStale(generation, expectedUserId)) {
      return;
    }
    _activeMutatingRequestIds.remove(requestId);

    Failure? mutationFailure;
    ReceiverDeclineTicketFlexResultEntity? declinedResult;
    result.fold(
      (Failure failure) => mutationFailure = failure,
      (ReceiverDeclineTicketFlexResultEntity declined) =>
          declinedResult = declined,
    );

    if (mutationFailure != null) {
      _emitFailure(emit, mutationFailure!, languageCode);
      return;
    }

    final declined = declinedResult!;
    final refreshSeq = ++_loadSequence;
    final refreshResult = await _loadReceiverRequestsUsecase(
      languageCode: languageCode,
    );

    if (_isStale(generation, expectedUserId)) {
      return;
    }

    Failure? refreshAuthFailure;
    List<ReceiverTicketFlexRequestEntity> nextRequests = state.requests;
    refreshResult.fold(
      (Failure failure) {
        if (failure.type == FailureType.unauthorized) {
          refreshAuthFailure = failure;
        }
      },
      (List<ReceiverTicketFlexRequestEntity> list) => nextRequests =
          List<ReceiverTicketFlexRequestEntity>.unmodifiable(list),
    );

    if (refreshAuthFailure != null) {
      _invalidateWorkflowState();
      emit(const TicketFlexReceiverState.unauthenticated());
      return;
    }
    if (refreshSeq != _loadSequence) {
      return;
    }

    emit(
      state.copyWith(
        status: TicketFlexReceiverStatus.declineSucceeded,
        requests: nextRequests,
        declineResult: declined,
        clearAcceptResult: true,
        activeMutatingRequestIds: Set<String>.unmodifiable(
          _activeMutatingRequestIds,
        ),
        languageCode: languageCode,
        clearFailure: true,
      ),
    );
  }

  Future<void> _onReset(
    TicketFlexReceiverReset event,
    Emitter<TicketFlexReceiverState> emit,
  ) async {
    _invalidateWorkflowState();
    emit(const TicketFlexReceiverState.initial());
  }

  Future<void> _onSessionChanged(
    TicketFlexReceiverSessionChanged event,
    Emitter<TicketFlexReceiverState> emit,
  ) async {
    final liveAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    final eventAuthUserId = normalizeAuthenticatedSessionUserId(event.session);

    _invalidateWorkflowState();

    if (liveAuthUserId == null || eventAuthUserId == null) {
      emit(const TicketFlexReceiverState.unauthenticated());
      return;
    }

    emit(const TicketFlexReceiverState.initial());
  }

  void _emitFailure(
    Emitter<TicketFlexReceiverState> emit,
    Failure failure,
    String languageCode,
  ) {
    if (failure.type == FailureType.unauthorized) {
      _invalidateWorkflowState();
      emit(const TicketFlexReceiverState.unauthenticated());
      return;
    }
    emit(
      state.copyWith(
        status: TicketFlexReceiverStatus.failure,
        activeMutatingRequestIds: Set<String>.unmodifiable(
          _activeMutatingRequestIds,
        ),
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
    _activeMutatingRequestIds.clear();
  }

  @override
  Future<void> close() async {
    _invalidateWorkflowState();
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    return super.close();
  }
}
