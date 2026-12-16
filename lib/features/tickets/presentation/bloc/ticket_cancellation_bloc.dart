import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_cancel_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_cancellation_preview_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_state.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_bloc_session_helpers.dart';

/// Presentation BLoC for authenticated Ticket Cancellation (`Phase 2.6A Step 4`).
///
/// Delegates preview eligibility and atomic cancellation strictly to
/// [ILoadCancellationPreviewUsecase] and [ICancelTicketUsecase], subscribes to
/// [SessionBloc] once to purge private data on logout/account switch, and guards
/// against stale async completions and duplicate submissions.
@injectable
class TicketCancellationBloc
    extends Bloc<TicketCancellationEvent, TicketCancellationState> {
  TicketCancellationBloc(
    this._loadPreviewUsecase,
    this._cancelTicketUsecase,
    this._sessionBloc,
  ) : super(const TicketCancellationState.initial()) {
    on<TicketCancellationStarted>(
      _onStarted,
      transformer: concurrentTicketBlocEvents,
    );
    on<TicketCancellationSubmitted>(
      _onSubmitted,
      transformer: concurrentTicketBlocEvents,
    );
    on<TicketCancellationReset>(
      _onReset,
      transformer: concurrentTicketBlocEvents,
    );
    on<TicketCancellationSessionChanged>(
      _onSessionChanged,
      transformer: concurrentTicketBlocEvents,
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
        add(TicketCancellationSessionChanged(next));
      }
    });
  }

  final ILoadCancellationPreviewUsecase _loadPreviewUsecase;
  final ICancelTicketUsecase _cancelTicketUsecase;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  int _operationGeneration = 0;
  String? _inFlightPreviewKey;
  bool _isSubmitting = false;
  String? _lastSessionUserId;
  String? _activeTicketNumber;

  Future<void> _onStarted(
    TicketCancellationStarted event,
    Emitter<TicketCancellationState> emit,
  ) async {
    final expectedAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedAuthUserId == null) {
      _invalidateWorkflowState();
      emit(const TicketCancellationState.unauthenticated());
      return;
    }

    final trimmedTicket = event.ticketNumber.trim();
    if (trimmedTicket.isEmpty) {
      _invalidateWorkflowState();
      emit(
        const TicketCancellationState(
          status: TicketCancellationStatus.failure,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    final previewKey = '$expectedAuthUserId|$trimmedTicket';
    if (!event.forceRefresh &&
        state.isLoadingPreview &&
        _inFlightPreviewKey == previewKey) {
      return;
    }

    final generation = ++_operationGeneration;
    _activeTicketNumber = trimmedTicket;
    _inFlightPreviewKey = previewKey;
    _isSubmitting = false;

    emit(
      TicketCancellationState(
        status: TicketCancellationStatus.loadingPreview,
        ticketNumber: trimmedTicket,
      ),
    );

    final result = await _loadPreviewUsecase(ticketNumber: trimmedTicket);

    if (generation != _operationGeneration ||
        isClosed ||
        normalizeAuthenticatedSessionUserId(_sessionBloc.state) !=
            expectedAuthUserId) {
      return;
    }
    if (_inFlightPreviewKey == previewKey) {
      _inFlightPreviewKey = null;
    }

    result.fold(
      (Failure failure) {
        if (failure.type == FailureType.unauthorized) {
          _invalidateWorkflowState();
          emit(const TicketCancellationState.unauthenticated());
          return;
        }
        emit(
          TicketCancellationState(
            status: TicketCancellationStatus.failure,
            ticketNumber: trimmedTicket,
            failureType: failure.type,
            failureCode: failure.code,
          ),
        );
      },
      (CancellationPreviewEntity preview) {
        emit(
          TicketCancellationState(
            status: TicketCancellationStatus.previewLoaded,
            ticketNumber: preview.ticketNumber,
            preview: preview,
          ),
        );
      },
    );
  }

  Future<void> _onSubmitted(
    TicketCancellationSubmitted event,
    Emitter<TicketCancellationState> emit,
  ) async {
    if (_isSubmitting || state.isSubmitting) {
      return;
    }

    final expectedAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedAuthUserId == null) {
      _invalidateWorkflowState();
      emit(const TicketCancellationState.unauthenticated());
      return;
    }

    final activeTicket = _activeTicketNumber?.trim();
    if (activeTicket == null || activeTicket.isEmpty) {
      emit(
        const TicketCancellationState(
          status: TicketCancellationStatus.failure,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    final generation = ++_operationGeneration;
    _inFlightPreviewKey = null;
    _isSubmitting = true;

    final currentPreview =
        state.preview?.ticketNumber == activeTicket ? state.preview : null;

    emit(
      TicketCancellationState(
        status: TicketCancellationStatus.submitting,
        ticketNumber: activeTicket,
        preview: currentPreview,
      ),
    );

    final result = await _cancelTicketUsecase(
      ticketNumber: activeTicket,
      reason: event.reason,
      languageCode: event.languageCode,
    );

    if (generation != _operationGeneration ||
        isClosed ||
        normalizeAuthenticatedSessionUserId(_sessionBloc.state) !=
            expectedAuthUserId) {
      return;
    }
    _isSubmitting = false;

    result.fold(
      (Failure failure) {
        if (failure.type == FailureType.unauthorized) {
          _invalidateWorkflowState();
          emit(const TicketCancellationState.unauthenticated());
          return;
        }
        emit(
          TicketCancellationState(
            status: TicketCancellationStatus.failure,
            ticketNumber: activeTicket,
            preview: currentPreview,
            failureType: failure.type,
            failureCode: failure.code,
          ),
        );
      },
      (CancelTicketResultEntity cancelled) {
        emit(
          TicketCancellationState(
            status: TicketCancellationStatus.success,
            ticketNumber: cancelled.ticketNumber,
            result: cancelled,
          ),
        );
      },
    );
  }

  Future<void> _onReset(
    TicketCancellationReset event,
    Emitter<TicketCancellationState> emit,
  ) async {
    _invalidateWorkflowState();
    emit(const TicketCancellationState.initial());
  }

  Future<void> _onSessionChanged(
    TicketCancellationSessionChanged event,
    Emitter<TicketCancellationState> emit,
  ) async {
    final liveAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    final eventAuthUserId = normalizeAuthenticatedSessionUserId(event.session);

    _invalidateWorkflowState();

    if (liveAuthUserId == null || eventAuthUserId == null) {
      emit(const TicketCancellationState.unauthenticated());
      return;
    }

    emit(const TicketCancellationState.initial());
  }

  void _invalidateWorkflowState() {
    _operationGeneration++;
    _inFlightPreviewKey = null;
    _isSubmitting = false;
    _activeTicketNumber = null;
  }

  @override
  Future<void> close() async {
    _invalidateWorkflowState();
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    return super.close();
  }
}
