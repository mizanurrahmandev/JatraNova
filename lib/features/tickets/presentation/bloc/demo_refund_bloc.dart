import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_ticket_details_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_simulate_demo_refund_completion_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_state.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_bloc_session_helpers.dart';

/// Presentation BLoC for authenticated Demo Refund Status and manual
/// `Simulate Demo Refund Completion` (`Phase 2.6A Step 4`, `D2`).
///
/// Reads cancellation/refund status through [ILoadTicketDetailsUsecase]
/// (authenticated-only; never passes guest credentials), delegates manual
/// completion strictly to [ISimulateDemoRefundCompletionUsecase], and clears all
/// private refund state on [SessionBloc] identity transitions.
@injectable
class DemoRefundBloc extends Bloc<DemoRefundEvent, DemoRefundState> {
  DemoRefundBloc(
    this._loadTicketDetailsUsecase,
    this._simulateRefundCompletionUsecase,
    this._sessionBloc,
  ) : super(const DemoRefundState.initial()) {
    on<DemoRefundStarted>(_onStarted, transformer: concurrentTicketBlocEvents);
    on<DemoRefundRefreshRequested>(
      _onRefreshRequested,
      transformer: concurrentTicketBlocEvents,
    );
    on<DemoRefundCompletionRequested>(
      _onCompletionRequested,
      transformer: concurrentTicketBlocEvents,
    );
    on<DemoRefundReset>(_onReset, transformer: concurrentTicketBlocEvents);
    on<DemoRefundSessionChanged>(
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
        add(DemoRefundSessionChanged(next));
      }
    });
  }

  final ILoadTicketDetailsUsecase _loadTicketDetailsUsecase;
  final ISimulateDemoRefundCompletionUsecase _simulateRefundCompletionUsecase;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  int _operationGeneration = 0;
  String? _inFlightLoadKey;
  bool _isSubmitting = false;
  String? _lastSessionUserId;
  String? _activeTicketNumber;

  Future<void> _onStarted(
    DemoRefundStarted event,
    Emitter<DemoRefundState> emit,
  ) async {
    await _loadRefundStatus(
      emit: emit,
      ticketNumber: event.ticketNumber,
      languageCode: event.languageCode,
      forceRefresh: event.forceRefresh,
    );
  }

  Future<void> _onRefreshRequested(
    DemoRefundRefreshRequested event,
    Emitter<DemoRefundState> emit,
  ) async {
    final activeTicket = _activeTicketNumber?.trim();
    final targetLanguage = event.languageCode ?? state.languageCode;
    if (activeTicket == null || activeTicket.isEmpty) {
      if (normalizeAuthenticatedSessionUserId(_sessionBloc.state) == null) {
        emit(DemoRefundState.unauthenticated(languageCode: targetLanguage));
        return;
      }
      emit(
        DemoRefundState(
          status: DemoRefundStatus.failure,
          languageCode: targetLanguage,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    await _loadRefundStatus(
      emit: emit,
      ticketNumber: activeTicket,
      languageCode: targetLanguage,
      forceRefresh: true,
    );
  }

  Future<void> _loadRefundStatus({
    required Emitter<DemoRefundState> emit,
    required String ticketNumber,
    required String languageCode,
    required bool forceRefresh,
  }) async {
    final expectedAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedAuthUserId == null) {
      _invalidateWorkflowState();
      emit(DemoRefundState.unauthenticated(languageCode: languageCode));
      return;
    }

    final trimmedTicket = ticketNumber.trim();
    if (trimmedTicket.isEmpty) {
      _invalidateWorkflowState();
      emit(
        DemoRefundState(
          status: DemoRefundStatus.failure,
          languageCode: languageCode,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    final loadKey = '$expectedAuthUserId|$trimmedTicket|$languageCode';
    if (!forceRefresh && state.isLoading && _inFlightLoadKey == loadKey) {
      return;
    }

    final generation = ++_operationGeneration;
    _activeTicketNumber = trimmedTicket;
    _inFlightLoadKey = loadKey;
    _isSubmitting = false;

    emit(
      DemoRefundState(
        status: DemoRefundStatus.loading,
        ticketNumber: trimmedTicket,
        languageCode: languageCode,
      ),
    );

    final result = await _loadTicketDetailsUsecase(
      ticketNumber: trimmedTicket,
      guestMobile: null,
      languageCode: languageCode,
    );

    if (generation != _operationGeneration ||
        isClosed ||
        normalizeAuthenticatedSessionUserId(_sessionBloc.state) !=
            expectedAuthUserId) {
      return;
    }
    if (_inFlightLoadKey == loadKey) {
      _inFlightLoadKey = null;
    }

    result.fold(
      (Failure failure) {
        if (failure.type == FailureType.unauthorized) {
          _invalidateWorkflowState();
          emit(DemoRefundState.unauthenticated(languageCode: languageCode));
          return;
        }
        emit(
          DemoRefundState(
            status: DemoRefundStatus.failure,
            ticketNumber: trimmedTicket,
            languageCode: languageCode,
            failureType: failure.type,
            failureCode: failure.code,
          ),
        );
      },
      (TicketDetailsLoadResult loadResult) {
        switch (loadResult.status) {
          case TicketDetailsLoadStatus.notFound:
            emit(
              DemoRefundState(
                status: DemoRefundStatus.failure,
                ticketNumber: trimmedTicket,
                languageCode: languageCode,
                failureType: FailureType.notFound,
                failureCode: 'ticket_not_found',
              ),
            );
          case TicketDetailsLoadStatus.revokedExchanged:
            emit(
              DemoRefundState(
                status: DemoRefundStatus.failure,
                ticketNumber: trimmedTicket,
                languageCode: languageCode,
                failureType: FailureType.notEligible,
                failureCode: 'ticket_revoked_exchanged',
              ),
            );
          case TicketDetailsLoadStatus.found:
            final details = loadResult.details;
            final summary = details?.cancellationSummary;
            if (details == null || summary == null) {
              emit(
                DemoRefundState(
                  status: DemoRefundStatus.failure,
                  ticketNumber: trimmedTicket,
                  languageCode: languageCode,
                  failureType: FailureType.notFound,
                  failureCode: 'cancellation_not_found',
                ),
              );
              return;
            }
            emit(
              DemoRefundState(
                status: DemoRefundStatus.loaded,
                ticketNumber: details.ticketNumber,
                bookingNumber: details.bookingNumber,
                languageCode: languageCode,
                originalTicketPriceMinor: details.originalTicketPriceMinor,
                bookingPaymentStatus: details.bookingPaymentStatus,
                cancellationSummary: summary,
              ),
            );
        }
      },
    );
  }

  Future<void> _onCompletionRequested(
    DemoRefundCompletionRequested event,
    Emitter<DemoRefundState> emit,
  ) async {
    if (_isSubmitting || state.isSubmitting) {
      return;
    }

    final expectedAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedAuthUserId == null) {
      _invalidateWorkflowState();
      emit(DemoRefundState.unauthenticated(languageCode: event.languageCode));
      return;
    }

    final activeTicket = _activeTicketNumber?.trim();
    if (activeTicket == null || activeTicket.isEmpty) {
      emit(
        DemoRefundState(
          status: DemoRefundStatus.failure,
          languageCode: event.languageCode,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    final generation = ++_operationGeneration;
    _inFlightLoadKey = null;
    _isSubmitting = true;

    final matchesActive = state.ticketNumber == activeTicket;
    final retainedBookingNumber = matchesActive ? state.bookingNumber : null;
    final retainedOriginalPrice = matchesActive
        ? state.originalTicketPriceMinor
        : null;
    final retainedPaymentStatus = matchesActive
        ? state.bookingPaymentStatus
        : null;
    final retainedSummary = matchesActive ? state.cancellationSummary : null;

    emit(
      DemoRefundState(
        status: DemoRefundStatus.submitting,
        ticketNumber: activeTicket,
        bookingNumber: retainedBookingNumber,
        languageCode: event.languageCode,
        originalTicketPriceMinor: retainedOriginalPrice,
        bookingPaymentStatus: retainedPaymentStatus,
        cancellationSummary: retainedSummary,
      ),
    );

    final result = await _simulateRefundCompletionUsecase(
      ticketNumber: activeTicket,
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
          emit(
            DemoRefundState.unauthenticated(languageCode: event.languageCode),
          );
          return;
        }
        final clearTicketContext = failure.type == FailureType.notFound;
        emit(
          DemoRefundState(
            status: DemoRefundStatus.failure,
            ticketNumber: clearTicketContext ? null : activeTicket,
            bookingNumber: clearTicketContext ? null : retainedBookingNumber,
            languageCode: event.languageCode,
            originalTicketPriceMinor: clearTicketContext
                ? null
                : retainedOriginalPrice,
            bookingPaymentStatus: clearTicketContext
                ? null
                : retainedPaymentStatus,
            cancellationSummary: clearTicketContext ? null : retainedSummary,
            failureType: failure.type,
            failureCode: failure.code,
          ),
        );
      },
      (DemoRefundCompletionResultEntity completed) {
        emit(
          DemoRefundState(
            status: DemoRefundStatus.success,
            ticketNumber: completed.ticketNumber,
            bookingNumber: completed.bookingNumber,
            languageCode: event.languageCode,
            originalTicketPriceMinor: retainedOriginalPrice,
            bookingPaymentStatus: completed.bookingPaymentStatus,
            cancellationSummary: TicketCancellationSummaryEntity(
              refundPercentage: completed.refundPercentage,
              refundAmountMinor: completed.refundAmountMinor,
              refundStatus: completed.refundStatus,
              cancelledAt: completed.cancelledAt,
              reason: retainedSummary?.reason,
            ),
            completionResult: completed,
          ),
        );
      },
    );
  }

  Future<void> _onReset(
    DemoRefundReset event,
    Emitter<DemoRefundState> emit,
  ) async {
    _invalidateWorkflowState();
    emit(DemoRefundState.initial(languageCode: state.languageCode));
  }

  Future<void> _onSessionChanged(
    DemoRefundSessionChanged event,
    Emitter<DemoRefundState> emit,
  ) async {
    final liveAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    final eventAuthUserId = normalizeAuthenticatedSessionUserId(event.session);

    _invalidateWorkflowState();

    if (liveAuthUserId == null || eventAuthUserId == null) {
      emit(DemoRefundState.unauthenticated(languageCode: state.languageCode));
      return;
    }

    emit(DemoRefundState.initial(languageCode: state.languageCode));
  }

  void _invalidateWorkflowState() {
    _operationGeneration++;
    _inFlightLoadKey = null;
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
