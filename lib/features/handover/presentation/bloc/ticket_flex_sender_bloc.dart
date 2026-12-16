import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/bloc_session_helpers.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_cancel_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_create_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_sender_ticket_flex_requests_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_ticket_flex_eligibility_usecase.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_state.dart';

/// Authenticated sender BLoC for Ticket Flex eligibility checks, request
/// creation, outgoing history listing, and sender-side cancellation (`D4`, `D5`,
/// `D7A`).
@injectable
class TicketFlexSenderBloc
    extends Bloc<TicketFlexSenderEvent, TicketFlexSenderState> {
  TicketFlexSenderBloc(
    this._loadEligibilityUsecase,
    this._createRequestUsecase,
    this._cancelRequestUsecase,
    this._loadSenderRequestsUsecase,
    this._sessionBloc,
  ) : super(const TicketFlexSenderState.initial()) {
    on<TicketFlexSenderStarted>(
      _onStarted,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexSenderEligibilityRequested>(
      _onEligibilityRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexSenderRequestsRequested>(
      _onRequestsRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexSenderCreateSubmitted>(
      _onCreateSubmitted,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexSenderCancelSubmitted>(
      _onCancelSubmitted,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexSenderRefreshRequested>(
      _onRefreshRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexSenderReset>(
      _onReset,
      transformer: concurrentSessionBlocEvents,
    );
    on<TicketFlexSenderSessionChanged>(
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
      add(TicketFlexSenderSessionChanged(next));
    });
  }

  final ILoadTicketFlexEligibilityUsecase _loadEligibilityUsecase;
  final ICreateTicketFlexRequestUsecase _createRequestUsecase;
  final ICancelTicketFlexRequestUsecase _cancelRequestUsecase;
  final ILoadSenderTicketFlexRequestsUsecase _loadSenderRequestsUsecase;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  String? _lastSessionUserId;
  int _operationGeneration = 0;
  int _loadSequence = 0;
  String? _activeTicketNumber;
  String? _inFlightLoadKey;
  bool _isCreating = false;
  final Set<String> _cancellingRequestIds = <String>{};

  Future<void> _onStarted(
    TicketFlexSenderStarted event,
    Emitter<TicketFlexSenderState> emit,
  ) async {
    final trimmedTicket = _normalizeNullable(event.ticketNumber);
    final languageCode = _normalizeLanguage(event.languageCode);
    await _loadSnapshot(
      emit: emit,
      ticketNumber: trimmedTicket,
      languageCode: languageCode,
      clearTicketWhenNull: true,
    );
  }

  Future<void> _onEligibilityRequested(
    TicketFlexSenderEligibilityRequested event,
    Emitter<TicketFlexSenderState> emit,
  ) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const TicketFlexSenderState.unauthenticated());
      return;
    }

    final ticketNumber = event.ticketNumber.trim();
    final languageCode = _normalizeLanguage(event.languageCode);
    if (ticketNumber.isEmpty) {
      emit(
        state.copyWith(
          status: TicketFlexSenderStatus.failure,
          languageCode: languageCode,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    final dedupKey = 'elig|$expectedUserId|$ticketNumber|$languageCode';
    if (_inFlightLoadKey == dedupKey) {
      return;
    }

    final switchingTicket =
        _activeTicketNumber != null && _activeTicketNumber != ticketNumber;
    _activeTicketNumber = ticketNumber;
    _inFlightLoadKey = dedupKey;
    final generation = _operationGeneration;
    final loadSeq = ++_loadSequence;

    emit(
      state.copyWith(
        status: TicketFlexSenderStatus.loading,
        activeTicketNumber: ticketNumber,
        clearEligibility: switchingTicket,
        clearLastUpdatedRequest: true,
        languageCode: languageCode,
        clearFailure: true,
      ),
    );

    final result = await _loadEligibilityUsecase(
      ticketNumber: ticketNumber,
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
      (TicketFlexEligibilityEntity eligibility) {
        emit(
          state.copyWith(
            status: TicketFlexSenderStatus.loaded,
            activeTicketNumber: eligibility.ticketNumber,
            eligibility: eligibility,
            languageCode: languageCode,
            clearFailure: true,
          ),
        );
      },
    );
  }

  Future<void> _onRequestsRequested(
    TicketFlexSenderRequestsRequested event,
    Emitter<TicketFlexSenderState> emit,
  ) async {
    await _loadSnapshot(
      emit: emit,
      ticketNumber: _activeTicketNumber,
      languageCode: _normalizeLanguage(event.languageCode),
      loadEligibility: false,
    );
  }

  Future<void> _onRefreshRequested(
    TicketFlexSenderRefreshRequested event,
    Emitter<TicketFlexSenderState> emit,
  ) async {
    final nextTicket =
        _normalizeNullable(event.ticketNumber) ?? _activeTicketNumber;
    final languageCode = _normalizeLanguage(
      event.languageCode ?? state.languageCode,
    );
    await _loadSnapshot(
      emit: emit,
      ticketNumber: nextTicket,
      languageCode: languageCode,
    );
  }

  Future<void> _loadSnapshot({
    required Emitter<TicketFlexSenderState> emit,
    required String? ticketNumber,
    required String languageCode,
    bool loadEligibility = true,
    bool clearTicketWhenNull = false,
  }) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const TicketFlexSenderState.unauthenticated());
      return;
    }

    final shouldLoadEligibility = loadEligibility && ticketNumber != null;
    final dedupKey =
        'snap|$expectedUserId|${shouldLoadEligibility ? ticketNumber : ''}|$languageCode';
    if (_inFlightLoadKey == dedupKey) {
      return;
    }

    final switchingTicket =
        (ticketNumber != null && _activeTicketNumber != ticketNumber) ||
        (clearTicketWhenNull && ticketNumber == null);
    if (ticketNumber != null) {
      _activeTicketNumber = ticketNumber;
    } else if (clearTicketWhenNull) {
      _activeTicketNumber = null;
    }

    _inFlightLoadKey = dedupKey;
    final generation = _operationGeneration;
    final loadSeq = ++_loadSequence;

    emit(
      state.copyWith(
        status: TicketFlexSenderStatus.loading,
        activeTicketNumber: _activeTicketNumber,
        clearActiveTicketNumber: _activeTicketNumber == null,
        clearEligibility: switchingTicket,
        clearLastUpdatedRequest: true,
        languageCode: languageCode,
        clearFailure: true,
      ),
    );

    Either<Failure, TicketFlexEligibilityEntity>? eligibilityResult;
    late final Either<Failure, List<SenderTicketFlexRequestEntity>>
    requestsResult;

    if (shouldLoadEligibility) {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        _loadSenderRequestsUsecase(languageCode: languageCode),
        _loadEligibilityUsecase(
          ticketNumber: ticketNumber,
          languageCode: languageCode,
        ),
      ]);
      requestsResult =
          results[0] as Either<Failure, List<SenderTicketFlexRequestEntity>>;
      eligibilityResult =
          results[1] as Either<Failure, TicketFlexEligibilityEntity>;
    } else {
      requestsResult = await _loadSenderRequestsUsecase(
        languageCode: languageCode,
      );
    }

    if (_isStale(generation, expectedUserId)) {
      return;
    }
    if (_inFlightLoadKey == dedupKey) {
      _inFlightLoadKey = null;
    }
    if (loadSeq != _loadSequence) {
      return;
    }

    Failure? firstFailure;
    List<SenderTicketFlexRequestEntity> nextRequests = state.requests;
    TicketFlexEligibilityEntity? nextEligibility =
        clearTicketWhenNull && ticketNumber == null ? null : state.eligibility;

    requestsResult.fold(
      (Failure failure) => firstFailure ??= failure,
      (List<SenderTicketFlexRequestEntity> list) =>
          nextRequests = List<SenderTicketFlexRequestEntity>.unmodifiable(list),
    );
    eligibilityResult?.fold(
      (Failure failure) => firstFailure ??= failure,
      (TicketFlexEligibilityEntity entity) => nextEligibility = entity,
    );

    if (firstFailure != null) {
      _emitFailure(emit, firstFailure!, languageCode);
      return;
    }

    final resolvedStatus = nextRequests.isEmpty && nextEligibility == null
        ? TicketFlexSenderStatus.empty
        : TicketFlexSenderStatus.loaded;

    emit(
      state.copyWith(
        status: resolvedStatus,
        activeTicketNumber:
            nextEligibility?.ticketNumber ?? _activeTicketNumber,
        clearActiveTicketNumber:
            (nextEligibility?.ticketNumber ?? _activeTicketNumber) == null,
        eligibility: nextEligibility,
        clearEligibility: nextEligibility == null,
        requests: nextRequests,
        languageCode: languageCode,
        clearFailure: true,
      ),
    );
  }

  Future<void> _onCreateSubmitted(
    TicketFlexSenderCreateSubmitted event,
    Emitter<TicketFlexSenderState> emit,
  ) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const TicketFlexSenderState.unauthenticated());
      return;
    }

    final languageCode = _normalizeLanguage(event.languageCode);
    final ticketNumber = event.ticketNumber.trim();
    if (ticketNumber.isEmpty) {
      emit(
        state.copyWith(
          status: TicketFlexSenderStatus.failure,
          languageCode: languageCode,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    if (_isCreating) {
      return;
    }

    final generation = _operationGeneration;
    _isCreating = true;
    _activeTicketNumber = ticketNumber;

    emit(
      state.copyWith(
        status: TicketFlexSenderStatus.submittingCreate,
        activeTicketNumber: ticketNumber,
        isCreating: true,
        clearLastUpdatedRequest: true,
        languageCode: languageCode,
        clearFailure: true,
      ),
    );

    final result = await _createRequestUsecase(
      ticketNumber: ticketNumber,
      receiverFullName: event.receiverFullName,
      receiverMobile: event.receiverMobile,
      optionalMessage: event.optionalMessage,
      languageCode: languageCode,
    );

    if (_isStale(generation, expectedUserId)) {
      return;
    }
    _isCreating = false;

    Failure? mutationFailure;
    SenderTicketFlexRequestEntity? createdRequest;
    result.fold(
      (Failure failure) => mutationFailure = failure,
      (SenderTicketFlexRequestEntity created) => createdRequest = created,
    );

    if (mutationFailure != null) {
      _emitFailure(emit, mutationFailure!, languageCode);
      return;
    }

    final created = createdRequest!;
    final refreshSeq = ++_loadSequence;
    final refreshResults = await Future.wait<dynamic>(<Future<dynamic>>[
      _loadSenderRequestsUsecase(languageCode: languageCode),
      _loadEligibilityUsecase(
        ticketNumber: ticketNumber,
        languageCode: languageCode,
      ),
    ]);

    if (_isStale(generation, expectedUserId)) {
      return;
    }

    final refreshedRequestsResult =
        refreshResults[0]
            as Either<Failure, List<SenderTicketFlexRequestEntity>>;
    final refreshedEligibilityResult =
        refreshResults[1] as Either<Failure, TicketFlexEligibilityEntity>;

    if (_hasUnauthorized(refreshedRequestsResult) ||
        _hasUnauthorized(refreshedEligibilityResult)) {
      _invalidateWorkflowState();
      emit(const TicketFlexSenderState.unauthenticated());
      return;
    }

    if (refreshSeq != _loadSequence) {
      return;
    }

    final nextRequests = refreshedRequestsResult.fold(
      (_) => _upsertRequest(state.requests, created),
      (List<SenderTicketFlexRequestEntity> list) =>
          List<SenderTicketFlexRequestEntity>.unmodifiable(list),
    );
    final nextEligibility = refreshedEligibilityResult.fold(
      (_) => state.eligibility,
      (TicketFlexEligibilityEntity entity) => entity,
    );

    emit(
      state.copyWith(
        status: TicketFlexSenderStatus.createSucceeded,
        activeTicketNumber: nextEligibility?.ticketNumber ?? ticketNumber,
        eligibility: nextEligibility,
        requests: nextRequests,
        lastUpdatedRequest: created,
        isCreating: false,
        languageCode: languageCode,
        clearFailure: true,
      ),
    );
  }

  Future<void> _onCancelSubmitted(
    TicketFlexSenderCancelSubmitted event,
    Emitter<TicketFlexSenderState> emit,
  ) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const TicketFlexSenderState.unauthenticated());
      return;
    }

    final languageCode = _normalizeLanguage(
      event.languageCode ?? state.languageCode,
    );
    final requestId = event.requestId.trim();
    if (requestId.isEmpty) {
      emit(
        state.copyWith(
          status: TicketFlexSenderStatus.failure,
          languageCode: languageCode,
          failureType: FailureType.validation,
          failureCode: 'request_id_required',
        ),
      );
      return;
    }

    if (_cancellingRequestIds.contains(requestId)) {
      return;
    }

    final generation = _operationGeneration;
    _cancellingRequestIds.add(requestId);

    emit(
      state.copyWith(
        status: TicketFlexSenderStatus.submittingCancel,
        cancellingRequestIds: Set<String>.unmodifiable(_cancellingRequestIds),
        clearLastUpdatedRequest: true,
        languageCode: languageCode,
        clearFailure: true,
      ),
    );

    final result = await _cancelRequestUsecase(
      requestId: requestId,
      languageCode: languageCode,
    );

    if (_isStale(generation, expectedUserId)) {
      return;
    }
    _cancellingRequestIds.remove(requestId);

    Failure? mutationFailure;
    SenderTicketFlexRequestEntity? cancelledRequest;
    result.fold(
      (Failure failure) => mutationFailure = failure,
      (SenderTicketFlexRequestEntity cancelled) => cancelledRequest = cancelled,
    );

    if (mutationFailure != null) {
      _emitFailure(emit, mutationFailure!, languageCode);
      return;
    }

    final cancelled = cancelledRequest!;
    final eligibilityTicket =
        _activeTicketNumber ?? cancelled.originalTicketNumber;
    final refreshSeq = ++_loadSequence;
    final refreshResults = await Future.wait<dynamic>(<Future<dynamic>>[
      _loadSenderRequestsUsecase(languageCode: languageCode),
      _loadEligibilityUsecase(
        ticketNumber: eligibilityTicket,
        languageCode: languageCode,
      ),
    ]);

    if (_isStale(generation, expectedUserId)) {
      return;
    }

    final refreshedRequestsResult =
        refreshResults[0]
            as Either<Failure, List<SenderTicketFlexRequestEntity>>;
    final refreshedEligibilityResult =
        refreshResults[1] as Either<Failure, TicketFlexEligibilityEntity>;

    if (_hasUnauthorized(refreshedRequestsResult) ||
        _hasUnauthorized(refreshedEligibilityResult)) {
      _invalidateWorkflowState();
      emit(const TicketFlexSenderState.unauthenticated());
      return;
    }

    if (refreshSeq != _loadSequence) {
      return;
    }

    final nextRequests = refreshedRequestsResult.fold(
      (_) => _upsertRequest(state.requests, cancelled),
      (List<SenderTicketFlexRequestEntity> list) =>
          List<SenderTicketFlexRequestEntity>.unmodifiable(list),
    );
    final nextEligibility = _activeTicketNumber != null
        ? refreshedEligibilityResult.fold(
            (_) => state.eligibility,
            (TicketFlexEligibilityEntity entity) => entity,
          )
        : state.eligibility;

    emit(
      state.copyWith(
        status: TicketFlexSenderStatus.cancelSucceeded,
        eligibility: nextEligibility,
        requests: nextRequests,
        lastUpdatedRequest: cancelled,
        cancellingRequestIds: Set<String>.unmodifiable(_cancellingRequestIds),
        languageCode: languageCode,
        clearFailure: true,
      ),
    );
  }

  Future<void> _onReset(
    TicketFlexSenderReset event,
    Emitter<TicketFlexSenderState> emit,
  ) async {
    _invalidateWorkflowState();
    emit(const TicketFlexSenderState.initial());
  }

  Future<void> _onSessionChanged(
    TicketFlexSenderSessionChanged event,
    Emitter<TicketFlexSenderState> emit,
  ) async {
    final liveAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    final eventAuthUserId = normalizeAuthenticatedSessionUserId(event.session);

    _invalidateWorkflowState();

    if (liveAuthUserId == null || eventAuthUserId == null) {
      emit(const TicketFlexSenderState.unauthenticated());
      return;
    }

    emit(const TicketFlexSenderState.initial());
  }

  void _emitFailure(
    Emitter<TicketFlexSenderState> emit,
    Failure failure,
    String languageCode,
  ) {
    if (failure.type == FailureType.unauthorized) {
      _invalidateWorkflowState();
      emit(const TicketFlexSenderState.unauthenticated());
      return;
    }
    emit(
      state.copyWith(
        status: TicketFlexSenderStatus.failure,
        isCreating: _isCreating,
        cancellingRequestIds: Set<String>.unmodifiable(_cancellingRequestIds),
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

  bool _hasUnauthorized<T>(Either<Failure, T> result) => result.fold(
    (Failure failure) => failure.type == FailureType.unauthorized,
    (_) => false,
  );

  List<SenderTicketFlexRequestEntity> _upsertRequest(
    List<SenderTicketFlexRequestEntity> existing,
    SenderTicketFlexRequestEntity updated,
  ) {
    final index = existing.indexWhere(
      (SenderTicketFlexRequestEntity item) =>
          item.requestId == updated.requestId,
    );
    if (index == -1) {
      return List<SenderTicketFlexRequestEntity>.unmodifiable(
        <SenderTicketFlexRequestEntity>[updated, ...existing],
      );
    }
    final next = List<SenderTicketFlexRequestEntity>.of(existing);
    next[index] = updated;
    return List<SenderTicketFlexRequestEntity>.unmodifiable(next);
  }

  String _normalizeLanguage(String raw) {
    final normalized = raw.trim().toLowerCase();
    return normalized == 'bn' ? 'bn' : 'en';
  }

  String? _normalizeNullable(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  void _invalidateWorkflowState() {
    _operationGeneration++;
    _loadSequence++;
    _activeTicketNumber = null;
    _inFlightLoadKey = null;
    _isCreating = false;
    _cancellingRequestIds.clear();
  }

  @override
  Future<void> close() async {
    _invalidateWorkflowState();
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    return super.close();
  }
}
