import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_fare_summary.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_draft_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_connection_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_seat_map_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_handle_booking_auth_to_guest_transition_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_save_booking_draft_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_verify_seat_holds_usecase.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_args.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/payment/domain/usecases/i_execute_demo_payment_usecase.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_event.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_state.dart';
import 'package:uuid/uuid.dart';

/// State management for Demo Payment, Processing Simulation, and Booking
/// Confirmation (`Phase 2.4E Step 5`).
@injectable
class DemoPaymentBloc extends Bloc<DemoPaymentEvent, DemoPaymentState> {
  DemoPaymentBloc(
    this._sessionBloc,
    this._executeDemoPaymentUsecase,
    this._getTripDetailsUsecase,
    this._getConnectionDetailsUsecase,
    this._getTripSeatMapUsecase,
    this._verifySeatHoldsUsecase,
    this._bookingDraftRepository,
    this._saveBookingDraftUsecase,
    this._authToGuestTransitionUsecase,
    this._bookingClock,
  ) : _uuid = const Uuid(),
      super(const DemoPaymentState()) {
    on<DemoPaymentStarted>(_onStarted);
    on<DemoPaymentMethodSelected>(_onMethodSelected);
    on<DemoPaymentOutcomeSelected>(_onOutcomeSelected);
    on<DemoPaymentConfirmed>(_onConfirmed);
    on<DemoPaymentCancelled>(_onCancelled);
    on<DemoPaymentRetryRequested>(_onRetryRequested);
    on<DemoPaymentHoldTicked>(_onHoldTicked);
    on<DemoPaymentHoldRefreshRequested>(_onHoldRefreshRequested);
    on<DemoPaymentHoldExpired>(_onHoldExpired);
    on<DemoPaymentSessionChanged>(_onSessionChanged);

    _lastSessionIsAuth = _isSessionAuthenticated(_sessionBloc.state);
    _lastSessionUserId = _sessionBloc.state.userId?.trim();
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextIsAuth = _isSessionAuthenticated(next);
      final nextUserId = next.userId?.trim();
      if (nextIsAuth == _lastSessionIsAuth && nextUserId == _lastSessionUserId) {
        return;
      }
      _lastSessionIsAuth = nextIsAuth;
      _lastSessionUserId = nextUserId;
      if (!isClosed) {
        add(DemoPaymentSessionChanged(next));
      }
    });
  }

  final SessionBloc _sessionBloc;
  final IExecuteDemoPaymentUsecase _executeDemoPaymentUsecase;
  final IGetTripDetailsUsecase _getTripDetailsUsecase;
  final IGetConnectionDetailsUsecase _getConnectionDetailsUsecase;
  final IGetTripSeatMapUsecase _getTripSeatMapUsecase;
  final IVerifySeatHoldsUsecase _verifySeatHoldsUsecase;
  final IBookingDraftRepository _bookingDraftRepository;
  final ISaveBookingDraftUsecase _saveBookingDraftUsecase;
  final IHandleBookingAuthToGuestTransitionUsecase _authToGuestTransitionUsecase;
  final IBookingClock _bookingClock;
  final Uuid _uuid;

  StreamSubscription<SessionState>? _sessionSubscription;
  Timer? _countdownTimer;
  int _loadGeneration = 0;
  bool _isRefreshingHold = false;
  late bool _lastSessionIsAuth;
  String? _lastSessionUserId;

  Future<void> _onStarted(
    DemoPaymentStarted event,
    Emitter<DemoPaymentState> emit,
  ) async {
    final generation = ++_loadGeneration;
    _isRefreshingHold = false;
    _stopCountdown();

    final argsValidation = event.args.validate();
    final Failure? argsFailure = argsValidation.fold((f) => f, (_) => null);
    if (argsFailure != null) {
      emit(
        DemoPaymentState(
          status: DemoPaymentViewStatus.failure,
          args: event.args,
          languageCode: event.languageCode,
          fatalFailure: argsFailure,
        ),
      );
      return;
    }

    final currentSession = _sessionBloc.state;
    final sessionIsAuth = _isSessionAuthenticated(currentSession);
    _lastSessionIsAuth = sessionIsAuth;
    _lastSessionUserId = currentSession.userId?.trim();

    if (event.args.isAuthenticatedCheckout != sessionIsAuth) {
      emit(
        DemoPaymentState(
          status: DemoPaymentViewStatus.requiresSeatSelection,
          args: event.args,
          languageCode: event.languageCode,
          isConnecting: event.args.isConnecting,
          passengerBreakdown: event.args.passengerBreakdown,
          isAuthenticated: sessionIsAuth,
          bannerFailure: const Failure(
            type: FailureType.conflict,
            code: 'hold_ownership_conflict',
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: DemoPaymentViewStatus.loading,
        args: () => event.args,
        languageCode: event.languageCode,
        bookingId: () => state.bookingId ?? _uuid.v4(),
        currentIdempotencyKey: () => state.currentIdempotencyKey ?? _uuid.v4(),
        isConnecting: event.args.isConnecting,
        isAuthenticated: sessionIsAuth,
        passengerBreakdown: () => event.args.passengerBreakdown,
        bannerFailure: () => null,
        fatalFailure: () => null,
      ),
    );

    final seatsByTrip = _seatsByTrip(event.args);
    final verifyRes = await _verifySeatHoldsUsecase(seatsByTrip: seatsByTrip);
    if (generation != _loadGeneration || isClosed) return;

    final DateTime? authoritativeExpiry = verifyRes.fold(
      (_) => null,
      (DateTime e) => e.toUtc(),
    );
    if (authoritativeExpiry == null) {
      final holdFailure = verifyRes.fold(
        (f) => f,
        (_) => const Failure(
          type: FailureType.holdExpired,
          code: 'hold_expired',
        ),
      );
      final isHoldOrConflict =
          holdFailure.type == FailureType.holdExpired ||
          holdFailure.type == FailureType.conflict;
      emit(
        state.copyWith(
          status: isHoldOrConflict
              ? DemoPaymentViewStatus.holdExpired
              : DemoPaymentViewStatus.failure,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          bannerFailure: () => isHoldOrConflict ? holdFailure : null,
          fatalFailure: () => isHoldOrConflict ? null : holdFailure,
        ),
      );
      return;
    }

    final initialRemaining = _computeRemainingSeconds(authoritativeExpiry);
    if (initialRemaining <= 0) {
      emit(
        state.copyWith(
          status: DemoPaymentViewStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          bannerFailure: () => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        ),
      );
      return;
    }

    TripDetailsEntity? leg1Trip;
    TripDetailsEntity? leg2Trip;
    ConnectionDetailsEntity? connectionDetails;
    Failure? loadFailure;

    if (event.args.isConnecting) {
      final connRes = await _getConnectionDetailsUsecase(
        leg1TripId: event.args.leg1TripId.trim(),
        leg2TripId: event.args.leg2TripId!.trim(),
        languageCode: event.languageCode,
      );
      connRes.fold(
        (f) => loadFailure = f,
        (ConnectionDetailsEntity c) {
          connectionDetails = c;
          leg1Trip = c.leg1;
          leg2Trip = c.leg2;
        },
      );
    } else {
      final tripRes = await _getTripDetailsUsecase(
        tripId: event.args.leg1TripId.trim(),
        languageCode: event.languageCode,
      );
      tripRes.fold((f) => loadFailure = f, (t) => leg1Trip = t);
    }

    if (generation != _loadGeneration || isClosed) return;

    if (loadFailure != null || leg1Trip == null) {
      emit(
        state.copyWith(
          status: DemoPaymentViewStatus.failure,
          activeHoldExpiry: () => authoritativeExpiry,
          remainingHoldSeconds: initialRemaining,
          fatalFailure: () =>
              loadFailure ??
              const Failure(type: FailureType.notFound, code: 'trip_not_found'),
        ),
      );
      return;
    }

    final fareSummary = event.args.isConnecting
        ? BookingFareSummary.forConnecting(
            connection: connectionDetails!,
            passengerBreakdown: event.args.passengerBreakdown,
          )
        : BookingFareSummary.forDirect(
            trip: leg1Trip!,
            passengerBreakdown: event.args.passengerBreakdown,
          );

    if (fareSummary.totalPayableMinor != event.args.expectedTotalAmountMinor) {
      emit(
        state.copyWith(
          status: DemoPaymentViewStatus.failure,
          leg1Trip: () => leg1Trip,
          leg2Trip: () => leg2Trip,
          connectionDetails: () => connectionDetails,
          fareSummary: () => fareSummary,
          activeHoldExpiry: () => authoritativeExpiry,
          remainingHoldSeconds: initialRemaining,
          fatalFailure: () => const Failure(
            type: FailureType.conflict,
            code: 'payment_amount_mismatch',
          ),
        ),
      );
      return;
    }

    final leg1MapRes = await _getTripSeatMapUsecase(
      tripId: event.args.leg1TripId.trim(),
    );
    if (generation != _loadGeneration || isClosed) return;
    final Failure? leg1MapFailure = leg1MapRes.fold((f) => f, (_) => null);
    if (leg1MapFailure != null) {
      emit(
        state.copyWith(
          status: DemoPaymentViewStatus.failure,
          leg1Trip: () => leg1Trip,
          leg2Trip: () => leg2Trip,
          connectionDetails: () => connectionDetails,
          fareSummary: () => fareSummary,
          activeHoldExpiry: () => authoritativeExpiry,
          remainingHoldSeconds: initialRemaining,
          fatalFailure: () => leg1MapFailure,
        ),
      );
      return;
    }
    final leg1Map = leg1MapRes.fold((_) => null, (m) => m)!;
    final leg1SeatNumbers = _resolveSeatNumbers(
      leg1Map,
      event.args.leg1SelectedSeatIds,
    );
    if (leg1SeatNumbers == null) {
      emit(
        state.copyWith(
          status: DemoPaymentViewStatus.failure,
          leg1Trip: () => leg1Trip,
          leg2Trip: () => leg2Trip,
          connectionDetails: () => connectionDetails,
          fareSummary: () => fareSummary,
          activeHoldExpiry: () => authoritativeExpiry,
          remainingHoldSeconds: initialRemaining,
          fatalFailure: () => const Failure(
            type: FailureType.notFound,
            code: 'payment_missing_seat_data',
          ),
        ),
      );
      return;
    }

    List<String> leg2SeatNumbers = const <String>[];
    if (event.args.isConnecting) {
      final leg2MapRes = await _getTripSeatMapUsecase(
        tripId: event.args.leg2TripId!.trim(),
      );
      if (generation != _loadGeneration || isClosed) return;
      final Failure? leg2MapFailure = leg2MapRes.fold((f) => f, (_) => null);
      if (leg2MapFailure != null) {
        emit(
          state.copyWith(
            status: DemoPaymentViewStatus.failure,
            leg1Trip: () => leg1Trip,
            leg2Trip: () => leg2Trip,
            connectionDetails: () => connectionDetails,
            fareSummary: () => fareSummary,
            activeHoldExpiry: () => authoritativeExpiry,
            remainingHoldSeconds: initialRemaining,
            fatalFailure: () => leg2MapFailure,
          ),
        );
        return;
      }
      final leg2Map = leg2MapRes.fold((_) => null, (m) => m)!;
      final resolved2 = _resolveSeatNumbers(
        leg2Map,
        event.args.leg2SelectedSeatIds,
      );
      if (resolved2 == null) {
        emit(
          state.copyWith(
            status: DemoPaymentViewStatus.failure,
            leg1Trip: () => leg1Trip,
            leg2Trip: () => leg2Trip,
            connectionDetails: () => connectionDetails,
            fareSummary: () => fareSummary,
            activeHoldExpiry: () => authoritativeExpiry,
            remainingHoldSeconds: initialRemaining,
            fatalFailure: () => const Failure(
              type: FailureType.notFound,
              code: 'payment_missing_seat_data',
            ),
          ),
        );
        return;
      }
      leg2SeatNumbers = resolved2;
    }

    _startCountdown();
    emit(
      state.copyWith(
        status: DemoPaymentViewStatus.ready,
        leg1Trip: () => leg1Trip,
        leg2Trip: () => leg2Trip,
        connectionDetails: () => connectionDetails,
        leg1SeatNumbers: List<String>.unmodifiable(leg1SeatNumbers),
        leg2SeatNumbers: List<String>.unmodifiable(leg2SeatNumbers),
        fareSummary: () => fareSummary,
        activeHoldExpiry: () => authoritativeExpiry,
        remainingHoldSeconds: initialRemaining,
        bannerFailure: () => null,
        fatalFailure: () => null,
      ),
    );
  }

  void _onMethodSelected(
    DemoPaymentMethodSelected event,
    Emitter<DemoPaymentState> emit,
  ) {
    if (state.status != DemoPaymentViewStatus.ready) return;
    emit(state.copyWith(selectedMethod: event.method, bannerFailure: () => null));
  }

  void _onOutcomeSelected(
    DemoPaymentOutcomeSelected event,
    Emitter<DemoPaymentState> emit,
  ) {
    if (state.status != DemoPaymentViewStatus.ready) return;
    emit(
      state.copyWith(selectedOutcome: event.outcome, bannerFailure: () => null),
    );
  }

  Future<void> _onConfirmed(
    DemoPaymentConfirmed event,
    Emitter<DemoPaymentState> emit,
  ) async {
    await _submitPaymentAttempt(
      emit: emit,
      outcome: state.selectedOutcome,
    );
  }

  Future<void> _onCancelled(
    DemoPaymentCancelled event,
    Emitter<DemoPaymentState> emit,
  ) async {
    await _submitPaymentAttempt(
      emit: emit,
      outcome: DemoPaymentOutcome.cancelled,
    );
  }

  Future<void> _submitPaymentAttempt({
    required Emitter<DemoPaymentState> emit,
    required DemoPaymentOutcome outcome,
  }) async {
    if (state.isProcessing || state.status != DemoPaymentViewStatus.ready) {
      return;
    }

    final args = state.args;
    final fareSummary = state.fareSummary;
    final bookingId = state.bookingId;
    final idempotencyKey = state.currentIdempotencyKey;
    if (args == null ||
        fareSummary == null ||
        bookingId == null ||
        idempotencyKey == null) {
      emit(
        state.copyWith(
          status: DemoPaymentViewStatus.failure,
          fatalFailure: () => const Failure(
            type: FailureType.validation,
            code: 'demo_payment_invalid_args',
          ),
        ),
      );
      return;
    }

    final remaining = _computeRemainingSeconds(state.activeHoldExpiry);
    if (remaining <= 0) {
      _stopCountdown();
      emit(
        state.copyWith(
          status: DemoPaymentViewStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          bannerFailure: () => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        ),
      );
      return;
    }

    final currentGeneration = _loadGeneration;
    emit(
      state.copyWith(
        status: DemoPaymentViewStatus.processing,
        bannerFailure: () => null,
        fatalFailure: () => null,
      ),
    );

    final request = DemoPaymentAttemptRequest(
      bookingId: bookingId,
      bookingNumber: state.bookingNumber ?? '',
      idempotencyKey: idempotencyKey,
      isConnecting: args.isConnecting,
      leg1TripId: args.leg1TripId.trim(),
      leg2TripId: args.isConnecting ? args.leg2TripId?.trim() : null,
      leg1SelectedSeatIds: List<String>.unmodifiable(args.leg1SelectedSeatIds),
      leg2SelectedSeatIds: args.isConnecting
          ? List<String>.unmodifiable(args.leg2SelectedSeatIds)
          : const <String>[],
      passengerBreakdown: args.passengerBreakdown,
      passengers: List<BookingDraftPassengerEntity>.unmodifiable(
        args.passengers,
      ),
      expectedTotalAmountMinor: fareSummary.totalPayableMinor,
      method: state.selectedMethod,
      simulatedOutcome: outcome,
    );

    final response = await _executeDemoPaymentUsecase(
      request: request,
      languageCode: state.languageCode,
    );

    if (currentGeneration != _loadGeneration || isClosed) return;

    response.fold(
      (Failure failure) {
        if (failure.type == FailureType.holdExpired) {
          _stopCountdown();
          emit(
            state.copyWith(
              status: DemoPaymentViewStatus.holdExpired,
              activeHoldExpiry: () => null,
              remainingHoldSeconds: 0,
              bannerFailure: () => failure,
            ),
          );
          return;
        }
        if (failure.code == 'hold_ownership_conflict' ||
            failure.code == 'booking_ownership_conflict') {
          _stopCountdown();
          emit(
            state.copyWith(
              status: DemoPaymentViewStatus.requiresSeatSelection,
              activeHoldExpiry: () => null,
              remainingHoldSeconds: 0,
              bannerFailure: () => failure,
            ),
          );
          return;
        }
        emit(
          state.copyWith(
            status: DemoPaymentViewStatus.failed,
            bannerFailure: () => failure,
          ),
        );
      },
      (DemoPaymentResult paymentResult) {
        if (paymentResult.isConfirmed) {
          _stopCountdown();
          emit(
            state.copyWith(
              status: DemoPaymentViewStatus.confirmed,
              bookingNumber: () => paymentResult.bookingNumber,
              result: () => paymentResult,
              activeHoldExpiry: () => null,
              remainingHoldSeconds: 0,
              bannerFailure: () => null,
              fatalFailure: () => null,
            ),
          );
          return;
        }

        final targetStatus =
            paymentResult.outcome == DemoPaymentOutcome.cancelled
            ? DemoPaymentViewStatus.cancelled
            : DemoPaymentViewStatus.failed;
        emit(
          state.copyWith(
            status: targetStatus,
            bookingNumber: () => paymentResult.bookingNumber,
            result: () => paymentResult,
            bannerFailure: () => null,
          ),
        );
      },
    );
  }

  Future<void> _onRetryRequested(
    DemoPaymentRetryRequested event,
    Emitter<DemoPaymentState> emit,
  ) async {
    if (state.isProcessing ||
        state.status == DemoPaymentViewStatus.confirmed ||
        state.args == null) {
      return;
    }

    final generation = ++_loadGeneration;
    final args = state.args!;

    final verifyRes = await _verifySeatHoldsUsecase(
      seatsByTrip: _seatsByTrip(args),
    );
    if (generation != _loadGeneration || isClosed) return;

    final DateTime? freshExpiry = verifyRes.fold(
      (_) => null,
      (DateTime e) => e.toUtc(),
    );
    if (freshExpiry == null) {
      _stopCountdown();
      final holdFailure = verifyRes.fold(
        (f) => f,
        (_) => const Failure(
          type: FailureType.holdExpired,
          code: 'hold_expired',
        ),
      );
      final isOwnershipConflict =
          holdFailure.code == 'hold_ownership_conflict';
      emit(
        state.copyWith(
          status: isOwnershipConflict
              ? DemoPaymentViewStatus.requiresSeatSelection
              : DemoPaymentViewStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          bannerFailure: () => holdFailure,
        ),
      );
      return;
    }

    final remaining = _computeRemainingSeconds(freshExpiry);
    if (remaining <= 0) {
      _stopCountdown();
      emit(
        state.copyWith(
          status: DemoPaymentViewStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          bannerFailure: () => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        ),
      );
      return;
    }

    _startCountdown();
    emit(
      state.copyWith(
        status: DemoPaymentViewStatus.ready,
        currentIdempotencyKey: () => _uuid.v4(),
        selectedOutcome: DemoPaymentOutcome.success,
        activeHoldExpiry: () => freshExpiry,
        remainingHoldSeconds: remaining,
        bannerFailure: () => null,
        fatalFailure: () => null,
      ),
    );
  }

  void _onHoldTicked(
    DemoPaymentHoldTicked event,
    Emitter<DemoPaymentState> emit,
  ) {
    final expiry = state.activeHoldExpiry;
    if (expiry == null ||
        state.status == DemoPaymentViewStatus.confirmed ||
        state.status == DemoPaymentViewStatus.processing) {
      return;
    }

    final remaining = _computeRemainingSeconds(expiry);
    if (remaining <= 0) {
      add(const DemoPaymentHoldExpired());
      return;
    }
    if (remaining != state.remainingHoldSeconds) {
      emit(state.copyWith(remainingHoldSeconds: remaining));
    }
  }

  Future<void> _onHoldRefreshRequested(
    DemoPaymentHoldRefreshRequested event,
    Emitter<DemoPaymentState> emit,
  ) async {
    if (_isRefreshingHold ||
        state.args == null ||
        state.status == DemoPaymentViewStatus.confirmed ||
        state.status == DemoPaymentViewStatus.processing ||
        state.status == DemoPaymentViewStatus.loading ||
        state.status == DemoPaymentViewStatus.holdExpired ||
        state.status == DemoPaymentViewStatus.requiresSeatSelection ||
        state.status == DemoPaymentViewStatus.failure) {
      return;
    }

    _isRefreshingHold = true;
    final generation = _loadGeneration;
    try {
      final verifyRes = await _verifySeatHoldsUsecase(
        seatsByTrip: _seatsByTrip(state.args!),
      );
      if (generation != _loadGeneration || isClosed) return;

      final DateTime? freshExpiry = verifyRes.fold(
        (_) => null,
        (DateTime e) => e.toUtc(),
      );
      if (freshExpiry == null) {
        _stopCountdown();
        final failure = verifyRes.fold(
          (f) => f,
          (_) => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        );
        emit(
          state.copyWith(
            status: DemoPaymentViewStatus.holdExpired,
            activeHoldExpiry: () => null,
            remainingHoldSeconds: 0,
            bannerFailure: () => failure,
          ),
        );
        return;
      }

      final remaining = _computeRemainingSeconds(freshExpiry);
      if (remaining <= 0) {
        add(const DemoPaymentHoldExpired());
        return;
      }

      emit(
        state.copyWith(
          activeHoldExpiry: () => freshExpiry,
          remainingHoldSeconds: remaining,
        ),
      );
    } finally {
      _isRefreshingHold = false;
    }
  }

  void _onHoldExpired(
    DemoPaymentHoldExpired event,
    Emitter<DemoPaymentState> emit,
  ) {
    if (state.status == DemoPaymentViewStatus.confirmed) return;
    _stopCountdown();
    emit(
      state.copyWith(
        status: DemoPaymentViewStatus.holdExpired,
        activeHoldExpiry: () => null,
        remainingHoldSeconds: 0,
        bannerFailure: () => const Failure(
          type: FailureType.holdExpired,
          code: 'hold_expired',
        ),
      ),
    );
  }

  Future<void> _onSessionChanged(
    DemoPaymentSessionChanged event,
    Emitter<DemoPaymentState> emit,
  ) async {
    if (state.status == DemoPaymentViewStatus.confirmed) {
      return;
    }

    final generation = ++_loadGeneration;
    _stopCountdown();
    final nextIsAuth = _isSessionAuthenticated(event.session);

    final draftRes = await _bookingDraftRepository.getDraft();
    if (generation != _loadGeneration || isClosed) return;

    final existingDraft = draftRes.fold((_) => null, (d) => d);
    if (existingDraft != null && !nextIsAuth) {
      final transition = await _authToGuestTransitionUsecase(
        draft: existingDraft,
        previousAuthenticatedUserId: existingDraft.ownerContext?.userId,
      );
      if (generation != _loadGeneration || isClosed) return;
      await transition.fold((_) async {}, (result) async {
        final withoutAuthP1 = result.draft.copyWith(
          passengers: result.draft.passengers
              .where((p) => p.passengerGroupIndex != 1)
              .map((p) => p.copyWith(savedPassengerId: () => null))
              .toList(growable: false),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(
            _bookingClock.nowUtcMs(),
            isUtc: true,
          ),
        );
        await _saveBookingDraftUsecase(withoutAuthP1);
      });
      if (generation != _loadGeneration || isClosed) return;
    }

    emit(
      state.copyWith(
        status: DemoPaymentViewStatus.requiresSeatSelection,
        isAuthenticated: nextIsAuth,
        activeHoldExpiry: () => null,
        remainingHoldSeconds: 0,
        bannerFailure: () => const Failure(
          type: FailureType.conflict,
          code: 'hold_ownership_conflict',
        ),
      ),
    );
  }

  Map<String, List<String>> _seatsByTrip(DemoPaymentArgs args) {
    final leg1Id = args.leg1TripId.trim();
    final leg2Id = args.isConnecting ? args.leg2TripId?.trim() : null;
    return <String, List<String>>{
      leg1Id: List<String>.unmodifiable(args.leg1SelectedSeatIds),
      if (args.isConnecting && leg2Id != null && leg2Id.isNotEmpty)
        leg2Id: List<String>.unmodifiable(args.leg2SelectedSeatIds),
    };
  }

  List<String>? _resolveSeatNumbers(
    TripSeatMapEntity seatMap,
    List<String> requestedSeatIds,
  ) {
    final byId = <String, String>{
      for (final seat in seatMap.seats) seat.id: seat.seatNumber,
    };
    final result = <String>[];
    for (final id in requestedSeatIds) {
      final seatNumber = byId[id];
      if (seatNumber == null || seatNumber.trim().isEmpty) {
        return null;
      }
      result.add(seatNumber);
    }
    return result;
  }

  bool _isSessionAuthenticated(SessionState session) {
    final userId = session.userId?.trim();
    return session.isAuthenticated && userId != null && userId.isNotEmpty;
  }

  int _computeRemainingSeconds(DateTime? expiryUtc) {
    if (expiryUtc == null) return 0;
    final diffMs = expiryUtc.millisecondsSinceEpoch - _bookingClock.nowUtcMs();
    if (diffMs <= 0) return 0;
    return (diffMs / 1000).ceil();
  }

  void _startCountdown() {
    _stopCountdown();
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (!isClosed) {
          add(const DemoPaymentHoldTicked());
        }
      },
    );
  }

  void _stopCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  @override
  Future<void> close() async {
    _stopCountdown();
    await _sessionSubscription?.cancel();
    return super.close();
  }
}
