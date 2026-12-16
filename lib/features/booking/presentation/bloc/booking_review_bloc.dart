import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_fare_summary.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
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
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_state.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';

/// State management for the Booking Review screen (`Phase 2.4E Step 4`).
///
/// Revalidates authoritative SQLite seat holds and loads authoritative trip,
/// connection, seat-number, and fare data while strictly preserving the
/// captured passenger snapshots without resetting the 5-minute hold expiry or
/// replacing snapshot fields with edited Saved Passenger profiles.
@injectable
class BookingReviewBloc extends Bloc<BookingReviewEvent, BookingReviewState> {
  BookingReviewBloc(
    this._sessionBloc,
    this._getTripDetailsUsecase,
    this._getConnectionDetailsUsecase,
    this._getTripSeatMapUsecase,
    this._verifySeatHoldsUsecase,
    this._bookingDraftRepository,
    this._saveBookingDraftUsecase,
    this._authToGuestTransitionUsecase,
    this._bookingClock,
  ) : super(const BookingReviewState()) {
    on<BookingReviewStarted>(_onStarted);
    on<BookingReviewHoldTicked>(_onHoldTicked);
    on<BookingReviewHoldRefreshRequested>(_onHoldRefreshRequested);
    on<BookingReviewHoldExpired>(_onHoldExpired);
    on<BookingReviewProceedRequested>(_onProceedRequested);
    on<BookingReviewAcknowledgedPaymentBoundary>(
      _onAcknowledgedPaymentBoundary,
    );
    on<BookingReviewSessionChanged>(_onSessionChanged);

    _lastSessionIsAuth = _sessionBloc.state.isAuthenticated;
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
        add(BookingReviewSessionChanged(next));
      }
    });
  }

  final SessionBloc _sessionBloc;
  final IGetTripDetailsUsecase _getTripDetailsUsecase;
  final IGetConnectionDetailsUsecase _getConnectionDetailsUsecase;
  final IGetTripSeatMapUsecase _getTripSeatMapUsecase;
  final IVerifySeatHoldsUsecase _verifySeatHoldsUsecase;
  final IBookingDraftRepository _bookingDraftRepository;
  final ISaveBookingDraftUsecase _saveBookingDraftUsecase;
  final IHandleBookingAuthToGuestTransitionUsecase _authToGuestTransitionUsecase;
  final IBookingClock _bookingClock;

  StreamSubscription<SessionState>? _sessionSubscription;
  Timer? _countdownTimer;
  int _loadGeneration = 0;
  bool _isRefreshingHold = false;
  late bool _lastSessionIsAuth;
  String? _lastSessionUserId;

  Future<void> _onStarted(
    BookingReviewStarted event,
    Emitter<BookingReviewState> emit,
  ) async {
    final generation = ++_loadGeneration;
    _isRefreshingHold = false;
    _stopCountdown();

    final argsValidation = event.args.validate();
    final Failure? argsFailure = argsValidation.fold(
      (f) => f,
      (_) => null,
    );
    if (argsFailure != null) {
      emit(
        BookingReviewState(
          status: BookingReviewStatus.failure,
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
        BookingReviewState(
          status: BookingReviewStatus.requiresSeatSelection,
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
        status: BookingReviewStatus.loading,
        args: () => event.args,
        languageCode: event.languageCode,
        isConnecting: event.args.isConnecting,
        passengerBreakdown: event.args.passengerBreakdown,
        isAuthenticated: sessionIsAuth,
        bannerFailure: () => null,
        fatalFailure: () => null,
      ),
    );

    final leg1Id = event.args.leg1TripId.trim();
    final leg2Id = event.args.isConnecting ? event.args.leg2TripId?.trim() : null;
    final seatsByTrip = <String, List<String>>{
      leg1Id: List<String>.unmodifiable(event.args.leg1SelectedSeatIds),
      if (event.args.isConnecting && leg2Id != null && leg2Id.isNotEmpty)
        leg2Id: List<String>.unmodifiable(event.args.leg2SelectedSeatIds),
    };

    // 1. Revalidate authoritative SQLite holds BEFORE displaying review totals.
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
              ? BookingReviewStatus.holdExpired
              : BookingReviewStatus.failure,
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
          status: BookingReviewStatus.holdExpired,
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

    // 2. Load authoritative trip / connection details and fares.
    TripDetailsEntity? leg1Trip;
    TripDetailsEntity? leg2Trip;
    ConnectionDetailsEntity? connectionDetails;
    BookingFareSummary fareSummary;

    if (event.args.isConnecting) {
      final connRes = await _getConnectionDetailsUsecase(
        leg1TripId: leg1Id,
        leg2TripId: leg2Id!,
        languageCode: event.languageCode,
      );
      if (generation != _loadGeneration || isClosed) return;

      final Failure? connFailure = connRes.fold((f) => f, (_) => null);
      if (connFailure != null) {
        emit(
          state.copyWith(
            status: BookingReviewStatus.failure,
            fatalFailure: () => connFailure,
          ),
        );
        return;
      }
      connectionDetails = connRes.fold((_) => null, (c) => c)!;
      leg1Trip = connectionDetails.leg1;
      leg2Trip = connectionDetails.leg2;
      fareSummary = BookingFareSummary.forConnecting(
        connection: connectionDetails,
        passengerBreakdown: event.args.passengerBreakdown,
      );
    } else {
      final tripRes = await _getTripDetailsUsecase(
        tripId: leg1Id,
        languageCode: event.languageCode,
      );
      if (generation != _loadGeneration || isClosed) return;

      final Failure? tripFailure = tripRes.fold((f) => f, (_) => null);
      if (tripFailure != null) {
        emit(
          state.copyWith(
            status: BookingReviewStatus.failure,
            fatalFailure: () => tripFailure,
          ),
        );
        return;
      }
      leg1Trip = tripRes.fold((_) => null, (t) => t)!;
      fareSummary = BookingFareSummary.forDirect(
        trip: leg1Trip,
        passengerBreakdown: event.args.passengerBreakdown,
      );
    }

    // 3. Resolve authoritative SQLite seat numbers without fabricating defaults.
    final leg1MapRes = await _getTripSeatMapUsecase(tripId: leg1Id);
    if (generation != _loadGeneration || isClosed) return;
    final Failure? map1Failure = leg1MapRes.fold((f) => f, (_) => null);
    if (map1Failure != null) {
      emit(
        state.copyWith(
          status: BookingReviewStatus.failure,
          fatalFailure: () => map1Failure,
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
          status: BookingReviewStatus.failure,
          fatalFailure: () => const Failure(
            type: FailureType.notFound,
            code: 'booking_review_missing_data',
          ),
        ),
      );
      return;
    }

    List<String> leg2SeatNumbers = const <String>[];
    if (event.args.isConnecting) {
      final leg2MapRes = await _getTripSeatMapUsecase(tripId: leg2Id!);
      if (generation != _loadGeneration || isClosed) return;
      final Failure? map2Failure = leg2MapRes.fold((f) => f, (_) => null);
      if (map2Failure != null) {
        emit(
          state.copyWith(
            status: BookingReviewStatus.failure,
            fatalFailure: () => map2Failure,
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
            status: BookingReviewStatus.failure,
            fatalFailure: () => const Failure(
              type: FailureType.notFound,
              code: 'booking_review_missing_data',
            ),
          ),
        );
        return;
      }
      leg2SeatNumbers = resolved2;
    }

    // 4. Build passenger display items strictly from captured snapshot + breakdown.
    // Never fetch or replace snapshot data with current Saved Passenger records.
    final reviewPassengers = _buildPassengerItems(
      args: event.args,
      leg1SeatNumbers: leg1SeatNumbers,
      leg2SeatNumbers: leg2SeatNumbers,
    );

    _startCountdown();
    emit(
      state.copyWith(
        status: BookingReviewStatus.loaded,
        args: () => event.args,
        languageCode: event.languageCode,
        isConnecting: event.args.isConnecting,
        leg1Trip: () => leg1Trip,
        leg2Trip: () => leg2Trip,
        connectionDetails: () => connectionDetails,
        passengerBreakdown: event.args.passengerBreakdown,
        passengers: List<BookingReviewPassengerItem>.unmodifiable(
          reviewPassengers,
        ),
        fareSummary: () => fareSummary,
        isAuthenticated: sessionIsAuth,
        activeHoldExpiry: () => authoritativeExpiry,
        remainingHoldSeconds: initialRemaining,
        isSubmitting: false,
        bannerFailure: () => null,
        fatalFailure: () => null,
      ),
    );
  }

  void _onHoldTicked(
    BookingReviewHoldTicked event,
    Emitter<BookingReviewState> emit,
  ) {
    final expiry = state.activeHoldExpiry;
    if (expiry == null) {
      _stopCountdown();
      return;
    }

    final remaining = _computeRemainingSeconds(expiry);
    if (remaining <= 0) {
      add(const BookingReviewHoldExpired());
      return;
    }

    if (remaining != state.remainingHoldSeconds) {
      emit(state.copyWith(remainingHoldSeconds: remaining));
    }
  }

  Future<void> _onHoldRefreshRequested(
    BookingReviewHoldRefreshRequested event,
    Emitter<BookingReviewState> emit,
  ) async {
    if (_isRefreshingHold) {
      return;
    }
    if (state.status != BookingReviewStatus.loaded &&
        state.status != BookingReviewStatus.readyForPayment) {
      return;
    }

    final expiry = state.activeHoldExpiry;
    final localRemaining = _computeRemainingSeconds(expiry);
    if (expiry == null || localRemaining <= 0) {
      _stopCountdown();
      emit(
        state.copyWith(
          status: BookingReviewStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          isSubmitting: false,
          bannerFailure: () => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        ),
      );
      return;
    }

    if (localRemaining != state.remainingHoldSeconds) {
      emit(state.copyWith(remainingHoldSeconds: localRemaining));
    }

    final seatsByTrip = state.seatsByTrip;
    if (seatsByTrip.isEmpty) {
      _stopCountdown();
      emit(
        state.copyWith(
          status: BookingReviewStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          isSubmitting: false,
          bannerFailure: () => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        ),
      );
      return;
    }

    _isRefreshingHold = true;
    final generation = _loadGeneration;
    final wasAuth = state.isAuthenticated;

    try {
      final verifyRes = await _verifySeatHoldsUsecase(seatsByTrip: seatsByTrip);
      if (generation != _loadGeneration || isClosed) {
        return;
      }

      final currentSession = _sessionBloc.state;
      final sessionIsAuth = _isSessionAuthenticated(currentSession);
      if (sessionIsAuth != wasAuth ||
          (sessionIsAuth &&
              currentSession.userId?.trim() != _lastSessionUserId)) {
        await _onSessionChanged(
          BookingReviewSessionChanged(currentSession),
          emit,
        );
        return;
      }

      final DateTime? authoritativeExpiry = verifyRes.fold(
        (_) => null,
        (DateTime e) => e.toUtc(),
      );
      if (authoritativeExpiry == null) {
        _stopCountdown();
        final holdFailure = verifyRes.fold(
          (f) => f,
          (_) => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        );
        emit(
          state.copyWith(
            status: BookingReviewStatus.holdExpired,
            activeHoldExpiry: () => null,
            remainingHoldSeconds: 0,
            isSubmitting: false,
            bannerFailure: () => holdFailure,
          ),
        );
        return;
      }

      final refreshedRemaining = _computeRemainingSeconds(authoritativeExpiry);
      if (refreshedRemaining <= 0) {
        _stopCountdown();
        emit(
          state.copyWith(
            status: BookingReviewStatus.holdExpired,
            activeHoldExpiry: () => null,
            remainingHoldSeconds: 0,
            isSubmitting: false,
            bannerFailure: () => const Failure(
              type: FailureType.holdExpired,
              code: 'hold_expired',
            ),
          ),
        );
        return;
      }

      // Preserve the authoritative expiry timestamp without extending it.
      emit(
        state.copyWith(
          activeHoldExpiry: () => authoritativeExpiry,
          remainingHoldSeconds: refreshedRemaining,
        ),
      );
    } finally {
      _isRefreshingHold = false;
    }
  }

  void _onHoldExpired(
    BookingReviewHoldExpired event,
    Emitter<BookingReviewState> emit,
  ) {
    _stopCountdown();
    emit(
      state.copyWith(
        status: BookingReviewStatus.holdExpired,
        activeHoldExpiry: () => null,
        remainingHoldSeconds: 0,
        isSubmitting: false,
        bannerFailure: () => const Failure(
          type: FailureType.holdExpired,
          code: 'hold_expired',
        ),
      ),
    );
  }

  Future<void> _onProceedRequested(
    BookingReviewProceedRequested event,
    Emitter<BookingReviewState> emit,
  ) async {
    if (state.isSubmitting ||
        state.status == BookingReviewStatus.holdExpired ||
        state.status == BookingReviewStatus.requiresSeatSelection) {
      return;
    }
    if (state.status != BookingReviewStatus.loaded &&
        state.status != BookingReviewStatus.readyForPayment) {
      return;
    }

    final remaining = _computeRemainingSeconds(state.activeHoldExpiry);
    if (state.activeHoldExpiry == null || remaining <= 0) {
      _stopCountdown();
      emit(
        state.copyWith(
          status: BookingReviewStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          isSubmitting: false,
          bannerFailure: () => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        ),
      );
      return;
    }

    final currentSession = _sessionBloc.state;
    final sessionIsAuth = _isSessionAuthenticated(currentSession);
    if (sessionIsAuth != state.isAuthenticated ||
        (sessionIsAuth &&
            currentSession.userId?.trim() != _lastSessionUserId)) {
      await _onSessionChanged(
        BookingReviewSessionChanged(currentSession),
        emit,
      );
      return;
    }

    final seatsByTrip = state.seatsByTrip;
    if (seatsByTrip.isEmpty) {
      _stopCountdown();
      emit(
        state.copyWith(
          status: BookingReviewStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          isSubmitting: false,
          bannerFailure: () => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isSubmitting: true,
        bannerFailure: () => null,
      ),
    );

    final verifyRes = await _verifySeatHoldsUsecase(seatsByTrip: seatsByTrip);
    if (isClosed) return;

    final DateTime? verifiedExpiry = verifyRes.fold(
      (_) => null,
      (DateTime e) => e.toUtc(),
    );
    if (verifiedExpiry == null ||
        _computeRemainingSeconds(verifiedExpiry) <= 0) {
      _stopCountdown();
      final holdFailure = verifyRes.fold(
        (f) => f,
        (_) => const Failure(
          type: FailureType.holdExpired,
          code: 'hold_expired',
        ),
      );
      emit(
        state.copyWith(
          status: BookingReviewStatus.holdExpired,
          isSubmitting: false,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          bannerFailure: () => holdFailure,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        status: BookingReviewStatus.readyForPayment,
        isSubmitting: false,
        activeHoldExpiry: () => verifiedExpiry,
        remainingHoldSeconds: _computeRemainingSeconds(verifiedExpiry),
      ),
    );
  }

  void _onAcknowledgedPaymentBoundary(
    BookingReviewAcknowledgedPaymentBoundary event,
    Emitter<BookingReviewState> emit,
  ) {
    if (state.status == BookingReviewStatus.readyForPayment) {
      emit(state.copyWith(status: BookingReviewStatus.loaded));
    }
  }

  Future<void> _onSessionChanged(
    BookingReviewSessionChanged event,
    Emitter<BookingReviewState> emit,
  ) async {
    if (state.status == BookingReviewStatus.initial || state.args == null) {
      return;
    }
    final nextIsAuth = _isSessionAuthenticated(event.sessionState);
    final nextUserId = event.sessionState.userId?.trim();
    if (nextIsAuth == state.isAuthenticated &&
        (!nextIsAuth || nextUserId == _lastSessionUserId)) {
      return;
    }

    _isRefreshingHold = false;
    _stopCountdown();

    if (state.isAuthenticated && !nextIsAuth) {
      final draftRes = await _bookingDraftRepository.getDraft();
      if (isClosed) return;
      final existingDraft = draftRes.fold((_) => null, (d) => d);
      if (existingDraft != null) {
        final transitionRes = await _authToGuestTransitionUsecase(
          draft: existingDraft,
          previousAuthenticatedUserId: existingDraft.ownerContext?.userId,
        );
        if (isClosed) return;
        await transitionRes.fold((_) async {}, (result) async {
          final withoutAuthP1 = result.draft.copyWith(
            passengers: result.draft.passengers
                .where((p) => p.passengerGroupIndex != 1)
                .map((p) => p.copyWith(savedPassengerId: () => null))
                .toList(growable: false),
            updatedAt: _nowUtc(),
          );
          await _saveBookingDraftUsecase(withoutAuthP1);
        });
        if (isClosed) return;
      }
    }

    emit(
      state.copyWith(
        status: BookingReviewStatus.requiresSeatSelection,
        isAuthenticated: nextIsAuth,
        activeHoldExpiry: () => null,
        remainingHoldSeconds: 0,
        isSubmitting: false,
        bannerFailure: () => const Failure(
          type: FailureType.conflict,
          code: 'hold_ownership_conflict',
        ),
      ),
    );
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

  List<BookingReviewPassengerItem> _buildPassengerItems({
    required BookingReviewArgs args,
    required List<String> leg1SeatNumbers,
    required List<String> leg2SeatNumbers,
  }) {
    final sortedPassengers = List<BookingDraftPassengerEntity>.from(
      args.passengers,
    )..sort((a, b) => a.passengerGroupIndex.compareTo(b.passengerGroupIndex));
    final adults = args.passengerBreakdown.adults;

    return List<BookingReviewPassengerItem>.generate(sortedPassengers.length, (
      int index,
    ) {
      final p = sortedPassengers[index];
      final type = index < adults
          ? BookingPassengerType.adult
          : BookingPassengerType.child;
      return BookingReviewPassengerItem(
        passengerGroupIndex: p.passengerGroupIndex,
        passengerType: type,
        fullName: p.fullName.trim(),
        mobile: p.mobile.trim(),
        email: p.email?.trim().isEmpty ?? true ? null : p.email!.trim(),
        savedPassengerId: p.savedPassengerId,
        leg1SeatId: args.leg1SelectedSeatIds[index],
        leg1SeatNumber: leg1SeatNumbers[index],
        leg2SeatId: args.isConnecting
            ? args.leg2SelectedSeatIds[index]
            : null,
        leg2SeatNumber: args.isConnecting ? leg2SeatNumbers[index] : null,
      );
    });
  }

  bool _isSessionAuthenticated(SessionState sessionState) {
    return sessionState.isAuthenticated &&
        sessionState.userId != null &&
        sessionState.userId!.trim().isNotEmpty;
  }

  DateTime _nowUtc() =>
      DateTime.fromMillisecondsSinceEpoch(_bookingClock.nowUtcMs(), isUtc: true);

  int _computeRemainingSeconds(DateTime? expiry) {
    if (expiry == null) {
      return 0;
    }
    final remainingMs =
        expiry.toUtc().millisecondsSinceEpoch - _bookingClock.nowUtcMs();
    if (remainingMs <= 0) {
      return 0;
    }
    return (remainingMs + 999) ~/ 1000;
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isClosed) {
        add(const BookingReviewHoldTicked());
      }
    });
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
