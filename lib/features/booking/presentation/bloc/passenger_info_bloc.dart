import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_draft_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_connection_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_details_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_seat_map_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_handle_booking_auth_to_guest_transition_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_release_seat_holds_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_restore_booking_draft_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_save_booking_draft_usecase.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_verify_seat_holds_usecase.dart';
import 'package:jatra_nova/features/booking/domain/validators/passenger_info_validator.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passengers_usecase.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

@injectable
class PassengerInfoBloc extends Bloc<PassengerInfoEvent, PassengerInfoState> {
  PassengerInfoBloc(
    this._sessionBloc,
    this._getUserByIdUsecase,
    this._getSavedPassengersUsecase,
    this._getTripDetailsUsecase,
    this._getConnectionDetailsUsecase,
    this._getTripSeatMapUsecase,
    this._verifySeatHoldsUsecase,
    this._releaseSeatHoldsUsecase,
    this._bookingDraftRepository,
    this._restoreBookingDraftUsecase,
    this._saveBookingDraftUsecase,
    this._authToGuestTransitionUsecase,
    this._holdOwnerProvider,
    this._clock,
  ) : super(const PassengerInfoState()) {
    on<PassengerInfoStarted>(_onStarted);
    on<PassengerInfoDraftRestoreRequested>(_onDraftRestoreRequested);
    on<PassengerInfoGuestFieldChanged>(_onGuestFieldChanged);
    on<PassengerInfoSavedPassengerSelected>(_onSavedPassengerSelected);
    on<PassengerInfoSavedPassengersReloadRequested>(
      _onSavedPassengersReloadRequested,
    );
    on<PassengerInfoSlotCleared>(_onSlotCleared);
    on<PassengerInfoContinueRequested>(_onContinueRequested);
    on<PassengerInfoSessionChanged>(_onSessionChanged);
    on<PassengerInfoHoldTicked>(_onHoldTicked);
    on<PassengerInfoHoldRefreshRequested>(_onHoldRefreshRequested);
    on<PassengerInfoHoldExpired>(_onHoldExpired);

    _lastSessionIsAuth = _sessionBloc.state.isAuthenticated;
    _lastSessionUserId = _sessionBloc.state.userId?.trim();
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextIsAuth = next.isAuthenticated;
      final nextUserId = next.userId?.trim();
      if (nextIsAuth == _lastSessionIsAuth && nextUserId == _lastSessionUserId) {
        return;
      }
      _lastSessionIsAuth = nextIsAuth;
      _lastSessionUserId = nextUserId;
      if (!isClosed) {
        add(PassengerInfoSessionChanged(next));
      }
    });
  }

  final SessionBloc _sessionBloc;
  final IGetUserByIdUsecase _getUserByIdUsecase;
  final IGetSavedPassengersUsecase _getSavedPassengersUsecase;
  final IGetTripDetailsUsecase _getTripDetailsUsecase;
  final IGetConnectionDetailsUsecase _getConnectionDetailsUsecase;
  final IGetTripSeatMapUsecase _getTripSeatMapUsecase;
  final IVerifySeatHoldsUsecase _verifySeatHoldsUsecase;
  final IReleaseSeatHoldsUsecase _releaseSeatHoldsUsecase;
  final IBookingDraftRepository _bookingDraftRepository;
  final IRestoreBookingDraftUsecase _restoreBookingDraftUsecase;
  final ISaveBookingDraftUsecase _saveBookingDraftUsecase;
  final IHandleBookingAuthToGuestTransitionUsecase
  _authToGuestTransitionUsecase;
  final IBookingHoldOwnerProvider _holdOwnerProvider;
  final IBookingClock _clock;

  late final StreamSubscription<SessionState> _sessionSubscription;
  late bool _lastSessionIsAuth;
  String? _lastSessionUserId;
  Timer? _countdownTimer;
  int _loadGeneration = 0;
  bool _isRefreshingHold = false;

  Future<void> _onStarted(
    PassengerInfoStarted event,
    Emitter<PassengerInfoState> emit,
  ) async {
    final generation = ++_loadGeneration;
    _isRefreshingHold = false;
    _stopCountdown();

    final argsValidation = event.args.validate();
    final Failure? argsFailure = argsValidation.fold((f) => f, (_) => null);
    if (argsFailure != null) {
      emit(
        state.copyWith(
          status: PassengerInfoStatus.failure,
          args: () => event.args,
          languageCode: event.languageCode,
          fatalFailure: () => argsFailure,
        ),
      );
      return;
    }

    await _initializeFlow(
      args: event.args,
      languageCode: event.languageCode,
      forceDraftRestore: event.args.restoreFromDraft,
      emit: emit,
      generation: generation,
    );
  }

  Future<void> _onDraftRestoreRequested(
    PassengerInfoDraftRestoreRequested event,
    Emitter<PassengerInfoState> emit,
  ) async {
    final generation = ++_loadGeneration;
    _isRefreshingHold = false;
    _stopCountdown();

    emit(
      state.copyWith(
        status: PassengerInfoStatus.loading,
        languageCode: event.languageCode,
        fatalFailure: () => null,
        bannerFailure: () => null,
        submissionFailure: () => null,
        slotErrors: const <int, Failure>{},
        validatedPassengers: const <BookingDraftPassengerEntity>[],
      ),
    );

    final restoreRes = await _restoreBookingDraftUsecase();
    if (generation != _loadGeneration || isClosed) return;

    final BookingDraftRestoreResult? restored = restoreRes.fold(
      (_) => null,
      (r) => r,
    );
    if (restored == null) {
      emit(
        state.copyWith(
          status: PassengerInfoStatus.failure,
          fatalFailure: () => restoreRes.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    if (restored.status == BookingDraftRestoreStatus.noDraft ||
        restored.draft == null) {
      emit(
        state.copyWith(
          status: PassengerInfoStatus.requiresSeatSelection,
          draftRestored: false,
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

    final draft = restored.draft!;
    final syntheticArgs = PassengerInfoArgs(
      isConnecting: draft.isConnecting,
      leg1TripId: draft.leg1TripId,
      leg2TripId: draft.leg2TripId,
      passengerBreakdown: draft.passengerBreakdown,
      leg1SelectedSeatIds: draft.leg1SelectedSeatIds,
      leg2SelectedSeatIds: draft.leg2SelectedSeatIds,
      restoreFromDraft: true,
    );

    await _handleRestoredResult(
      restored: restored,
      args: syntheticArgs,
      languageCode: event.languageCode,
      emit: emit,
      generation: generation,
    );
  }

  Future<void> _initializeFlow({
    required PassengerInfoArgs args,
    required String languageCode,
    required bool forceDraftRestore,
    required Emitter<PassengerInfoState> emit,
    required int generation,
  }) async {
    emit(
      state.copyWith(
        status: PassengerInfoStatus.loading,
        args: () => args,
        languageCode: languageCode,
        isConnecting: args.isConnecting,
        leg1TripId: args.leg1TripId.trim(),
        leg2TripId: () => args.isConnecting ? args.leg2TripId?.trim() : null,
        passengerBreakdown: args.passengerBreakdown,
        fatalFailure: () => null,
        bannerFailure: () => null,
        submissionFailure: () => null,
        slotErrors: const <int, Failure>{},
        validatedPassengers: const <BookingDraftPassengerEntity>[],
      ),
    );

    if (forceDraftRestore) {
      final restoreRes = await _restoreBookingDraftUsecase();
      if (generation != _loadGeneration || isClosed) return;
      final BookingDraftRestoreResult? restored = restoreRes.fold(
        (_) => null,
        (r) => r,
      );
      if (restored == null) {
        emit(
          state.copyWith(
            status: PassengerInfoStatus.failure,
            fatalFailure: () => restoreRes.fold((f) => f, (_) => null),
          ),
        );
        return;
      }

      await _handleRestoredResult(
        restored: restored,
        args: args,
        languageCode: languageCode,
        emit: emit,
        generation: generation,
      );
      return;
    }

    // Check existing persisted draft only to preserve previously entered
    // passenger data when navigating back/forward on the same journey/owner.
    BookingDraftEntity? matchingDraft;
    final draftRes = await _bookingDraftRepository.getDraft();
    if (generation != _loadGeneration || isClosed) return;
    final currentOwner = _holdOwnerProvider.resolveOwnerForRead();
    draftRes.fold((_) {}, (BookingDraftEntity? existing) {
      if (existing != null &&
          _doesDraftMatchJourneyAndOwner(
            draft: existing,
            args: args,
            currentOwner: currentOwner,
          )) {
        matchingDraft = existing;
      }
    });

    await _loadWithVerifiedSeats(
      args: args,
      languageCode: languageCode,
      leg1SeatIds: args.leg1SelectedSeatIds,
      leg2SeatIds: args.leg2SelectedSeatIds,
      seedPassengers: matchingDraft?.passengers ?? const <BookingDraftPassengerEntity>[],
      draftRestored: matchingDraft != null,
      emit: emit,
      generation: generation,
    );
  }

  Future<void> _handleRestoredResult({
    required BookingDraftRestoreResult restored,
    required PassengerInfoArgs args,
    required String languageCode,
    required Emitter<PassengerInfoState> emit,
    required int generation,
  }) async {
    final draft = restored.draft;
    if (restored.status == BookingDraftRestoreStatus.noDraft || draft == null) {
      emit(
        state.copyWith(
          status: PassengerInfoStatus.requiresSeatSelection,
          args: () => args,
          draftRestored: false,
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

    if (restored.status ==
        BookingDraftRestoreStatus.transitionedToGuestRequiresSeatSelection) {
      final sanitizedDraft = await _sanitizeTransitionedDraft(draft);
      if (generation != _loadGeneration || isClosed) return;
      final clearedSlots = _buildSlotsFromBreakdown(
        breakdown: sanitizedDraft.passengerBreakdown,
        isAuthenticated: false,
        leg1SeatIds: const <String>[],
        leg2SeatIds: const <String>[],
        leg1SeatNumbers: const <String>[],
        leg2SeatNumbers: const <String>[],
        seedPassengers: sanitizedDraft.passengers,
        ownedSavedPassengers: const <SavedPassengerEntity>[],
      );
      emit(
        state.copyWith(
          status: PassengerInfoStatus.requiresSeatSelection,
          args: () => PassengerInfoArgs(
            isConnecting: sanitizedDraft.isConnecting,
            leg1TripId: sanitizedDraft.leg1TripId,
            leg2TripId: sanitizedDraft.leg2TripId,
            passengerBreakdown: sanitizedDraft.passengerBreakdown,
            leg1SelectedSeatIds: const <String>[],
            leg2SelectedSeatIds: const <String>[],
            restoreFromDraft: true,
          ),
          isConnecting: sanitizedDraft.isConnecting,
          leg1TripId: sanitizedDraft.leg1TripId,
          leg2TripId: () => sanitizedDraft.leg2TripId,
          passengerBreakdown: sanitizedDraft.passengerBreakdown,
          slots: clearedSlots,
          isAuthenticated: false,
          authenticatedUser: () => null,
          availableSavedPassengers: const <SavedPassengerEntity>[],
          draftRestored: true,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          bannerFailure: () =>
              restored.releaseFailure ??
              const Failure(
                type: FailureType.conflict,
                code: 'hold_ownership_conflict',
              ),
        ),
      );
      return;
    }

    if (restored.status == BookingDraftRestoreStatus.restoredWithoutHolds) {
      final session = _sessionBloc.state;
      final isAuth = _isSessionAuthenticated(session);
      UserEntity? account;
      List<SavedPassengerEntity> ownedSaved = const <SavedPassengerEntity>[];
      if (isAuth) {
        final userRes = await _getUserByIdUsecase(session.userId!.trim());
        if (generation != _loadGeneration || isClosed) return;
        account = userRes.fold((_) => null, (u) => u);
        if (account != null) {
          final savedRes = await _getSavedPassengersUsecase();
          if (generation != _loadGeneration || isClosed) return;
          final accountId = account.id.trim();
          ownedSaved = savedRes.fold(
            (_) => const <SavedPassengerEntity>[],
            (s) => List<SavedPassengerEntity>.unmodifiable(
              s.where((sp) => sp.userId.trim() == accountId),
            ),
          );
        }
      }
      final preservedSlots = _buildSlotsFromBreakdown(
        breakdown: draft.passengerBreakdown,
        isAuthenticated: isAuth && account != null,
        authenticatedUser: account,
        leg1SeatIds: const <String>[],
        leg2SeatIds: const <String>[],
        leg1SeatNumbers: const <String>[],
        leg2SeatNumbers: const <String>[],
        seedPassengers: draft.passengers,
        ownedSavedPassengers: ownedSaved,
      );
      final holdFailure =
          restored.holdValidationFailure ??
          const Failure(type: FailureType.holdExpired, code: 'hold_expired');
      final nextStatus = holdFailure.type == FailureType.conflict
          ? PassengerInfoStatus.requiresSeatSelection
          : PassengerInfoStatus.holdExpired;
      emit(
        state.copyWith(
          status: nextStatus,
          args: () => args,
          isConnecting: draft.isConnecting,
          leg1TripId: draft.leg1TripId,
          leg2TripId: () => draft.leg2TripId,
          passengerBreakdown: draft.passengerBreakdown,
          slots: preservedSlots,
          isAuthenticated: isAuth && account != null,
          authenticatedUser: () => account,
          availableSavedPassengers: ownedSaved,
          draftRestored: true,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          bannerFailure: () => holdFailure,
        ),
      );
      return;
    }

    // Active holds verified in draft restoration — still verify full details &
    // load trip / seat map labels cleanly.
    final resolvedArgs = PassengerInfoArgs(
      isConnecting: draft.isConnecting,
      leg1TripId: draft.leg1TripId,
      leg2TripId: draft.leg2TripId,
      passengerBreakdown: draft.passengerBreakdown,
      leg1SelectedSeatIds: draft.leg1SelectedSeatIds,
      leg2SelectedSeatIds: draft.leg2SelectedSeatIds,
      restoreFromDraft: true,
    );
    await _loadWithVerifiedSeats(
      args: resolvedArgs,
      languageCode: languageCode,
      leg1SeatIds: draft.leg1SelectedSeatIds,
      leg2SeatIds: draft.leg2SelectedSeatIds,
      seedPassengers: draft.passengers,
      draftRestored: true,
      emit: emit,
      generation: generation,
    );
  }

  Future<void> _loadWithVerifiedSeats({
    required PassengerInfoArgs args,
    required String languageCode,
    required List<String> leg1SeatIds,
    required List<String> leg2SeatIds,
    required List<BookingDraftPassengerEntity> seedPassengers,
    required bool draftRestored,
    required Emitter<PassengerInfoState> emit,
    required int generation,
  }) async {
    final leg1Id = args.leg1TripId.trim();
    final leg2Id = args.isConnecting ? args.leg2TripId?.trim() : null;
    final seatsByTrip = <String, List<String>>{
      leg1Id: List<String>.unmodifiable(leg1SeatIds),
      if (args.isConnecting && leg2Id != null && leg2Id.isNotEmpty)
        leg2Id: List<String>.unmodifiable(leg2SeatIds),
    };

    // 1. Revalidate authoritative SQLite holds BEFORE building checkout form.
    final verifyResult = await _verifySeatHoldsUsecase(seatsByTrip: seatsByTrip);
    if (generation != _loadGeneration || isClosed) return;

    final DateTime? authoritativeExpiry = verifyResult.fold(
      (_) => null,
      (DateTime e) => e.toUtc(),
    );
    if (authoritativeExpiry == null) {
      final holdFailure = verifyResult.fold(
        (f) => f,
        (_) => throw StateError('Unreachable'),
      );
      final isHoldOrConflict =
          holdFailure.type == FailureType.holdExpired ||
          holdFailure.type == FailureType.conflict;
      if (!isHoldOrConflict) {
        emit(
          state.copyWith(
            status: PassengerInfoStatus.failure,
            fatalFailure: () => holdFailure,
          ),
        );
        return;
      }

      emit(
        state.copyWith(
          status: PassengerInfoStatus.holdExpired,
          draftRestored: draftRestored,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          bannerFailure: () => holdFailure,
        ),
      );
      return;
    }

    final initialRemaining = _computeRemainingSeconds(authoritativeExpiry);
    if (initialRemaining <= 0) {
      emit(
        state.copyWith(
          status: PassengerInfoStatus.holdExpired,
          draftRestored: draftRestored,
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

    // 2. Load trip / connection summary details and seat maps for seat labels.
    TripDetailsEntity? leg1Trip;
    TripDetailsEntity? leg2Trip;
    ConnectionDetailsEntity? connDetails;

    if (args.isConnecting) {
      final connRes = await _getConnectionDetailsUsecase(
        leg1TripId: leg1Id,
        leg2TripId: leg2Id!,
        languageCode: languageCode,
      );
      if (generation != _loadGeneration || isClosed) return;
      connDetails = connRes.fold((_) => null, (c) => c);
      if (connDetails == null) {
        emit(
          state.copyWith(
            status: PassengerInfoStatus.failure,
            fatalFailure: () => connRes.fold((f) => f, (_) => null),
          ),
        );
        return;
      }
      leg1Trip = connDetails.leg1;
      leg2Trip = connDetails.leg2;
    } else {
      final tripRes = await _getTripDetailsUsecase(
        tripId: leg1Id,
        languageCode: languageCode,
      );
      if (generation != _loadGeneration || isClosed) return;
      leg1Trip = tripRes.fold((_) => null, (t) => t);
      if (leg1Trip == null) {
        emit(
          state.copyWith(
            status: PassengerInfoStatus.failure,
            fatalFailure: () => tripRes.fold((f) => f, (_) => null),
          ),
        );
        return;
      }
    }

    final leg1MapRes = await _getTripSeatMapUsecase(tripId: leg1Id);
    if (generation != _loadGeneration || isClosed) return;
    final TripSeatMapEntity? leg1Map = leg1MapRes.fold((_) => null, (m) => m);
    if (leg1Map == null) {
      emit(
        state.copyWith(
          status: PassengerInfoStatus.failure,
          fatalFailure: () => leg1MapRes.fold((f) => f, (_) => null),
        ),
      );
      return;
    }

    final leg1SeatNumbers = _resolveHeldSeatNumbers(leg1Map, leg1SeatIds);
    if (leg1SeatNumbers == null) {
      emit(
        state.copyWith(
          status: PassengerInfoStatus.holdExpired,
          draftRestored: draftRestored,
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

    List<String> leg2SeatNumbers = const <String>[];
    if (args.isConnecting) {
      final leg2MapRes = await _getTripSeatMapUsecase(tripId: leg2Id!);
      if (generation != _loadGeneration || isClosed) return;
      final TripSeatMapEntity? leg2Map = leg2MapRes.fold((_) => null, (m) => m);
      if (leg2Map == null) {
        emit(
          state.copyWith(
            status: PassengerInfoStatus.failure,
            fatalFailure: () => leg2MapRes.fold((f) => f, (_) => null),
          ),
        );
        return;
      }
      final resolved2 = _resolveHeldSeatNumbers(leg2Map, leg2SeatIds);
      if (resolved2 == null) {
        emit(
          state.copyWith(
            status: PassengerInfoStatus.holdExpired,
            draftRestored: draftRestored,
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
      leg2SeatNumbers = resolved2;
    }

    // 3. Load session identity & owned Saved Passengers (signed-in only).
    final sessionState = _sessionBloc.state;
    final isAuth = _isSessionAuthenticated(sessionState);
    UserEntity? authenticatedUser;
    List<SavedPassengerEntity> ownedSavedPassengers =
        const <SavedPassengerEntity>[];

    if (isAuth) {
      final userRes = await _getUserByIdUsecase(sessionState.userId!.trim());
      if (generation != _loadGeneration || isClosed) return;
      authenticatedUser = userRes.fold((_) => null, (u) => u);
      if (authenticatedUser == null) {
        final userFailure = userRes.fold((f) => f, (_) => null);
        emit(
          state.copyWith(
            status: PassengerInfoStatus.failure,
            fatalFailure: () => userFailure?.type == FailureType.notFound
                ? const Failure(
                    type: FailureType.unauthorized,
                    code: 'authentication_required',
                  )
                : userFailure,
          ),
        );
        return;
      }

      final savedRes = await _getSavedPassengersUsecase();
      if (generation != _loadGeneration || isClosed) return;
      final List<SavedPassengerEntity>? loadedSaved = savedRes.fold(
        (_) => null,
        (s) => List<SavedPassengerEntity>.unmodifiable(
          s.where((sp) => sp.userId.trim() == authenticatedUser!.id.trim()),
        ),
      );
      if (loadedSaved == null) {
        emit(
          state.copyWith(
            status: PassengerInfoStatus.failure,
            fatalFailure: () => savedRes.fold((f) => f, (_) => null),
          ),
        );
        return;
      }
      ownedSavedPassengers = loadedSaved;
    }

    // 4. Build slots preserving Adult/Child classification and seat labels.
    final slots = _buildSlotsFromBreakdown(
      breakdown: args.passengerBreakdown,
      isAuthenticated: isAuth,
      authenticatedUser: authenticatedUser,
      leg1SeatIds: leg1SeatIds,
      leg2SeatIds: leg2SeatIds,
      leg1SeatNumbers: leg1SeatNumbers,
      leg2SeatNumbers: leg2SeatNumbers,
      seedPassengers: seedPassengers,
      ownedSavedPassengers: ownedSavedPassengers,
    );

    final loadedState = state.copyWith(
      status: PassengerInfoStatus.loaded,
      args: () => args,
      languageCode: languageCode,
      isConnecting: args.isConnecting,
      leg1TripId: leg1Id,
      leg2TripId: () => leg2Id,
      leg1Trip: () => leg1Trip,
      leg2Trip: () => leg2Trip,
      connectionDetails: () => connDetails,
      passengerBreakdown: args.passengerBreakdown,
      slots: List<PassengerSlotState>.unmodifiable(slots),
      isAuthenticated: isAuth,
      authenticatedUser: () => authenticatedUser,
      availableSavedPassengers: ownedSavedPassengers,
      slotErrors: const <int, Failure>{},
      submissionFailure: () => null,
      bannerFailure: () => null,
      fatalFailure: () => null,
      draftRestored: draftRestored,
      activeHoldExpiry: () => authoritativeExpiry,
      remainingHoldSeconds: initialRemaining,
      isSubmitting: false,
      validatedPassengers: const <BookingDraftPassengerEntity>[],
    );

    final saveFailure = await _persistDraftFromState(loadedState);
    if (generation != _loadGeneration || isClosed) return;

    _startCountdown();
    emit(
      saveFailure == null
          ? loadedState
          : loadedState.copyWith(bannerFailure: () => saveFailure),
    );
  }

  Future<void> _onGuestFieldChanged(
    PassengerInfoGuestFieldChanged event,
    Emitter<PassengerInfoState> emit,
  ) async {
    if (state.isAuthenticated ||
        (state.status != PassengerInfoStatus.loaded &&
            state.status != PassengerInfoStatus.validated)) {
      return;
    }

    final slotIndex = state.slots.indexWhere(
      (s) => s.passengerGroupIndex == event.passengerGroupIndex,
    );
    if (slotIndex < 0 || state.slots[slotIndex].isReadOnly) {
      return;
    }

    final existing = state.slots[slotIndex];
    final updatedSlot = existing.copyWith(
      fullName: event.fullName ?? existing.fullName,
      mobile: event.mobile ?? existing.mobile,
      email: event.email != null ? () => event.email : null,
      savedPassengerId: () => null,
    );

    final nextSlots = List<PassengerSlotState>.from(state.slots)
      ..[slotIndex] = updatedSlot;
    final nextSlotErrors = Map<int, Failure>.from(state.slotErrors)
      ..remove(event.passengerGroupIndex);

    final nextState = state.copyWith(
      status: PassengerInfoStatus.loaded,
      slots: List<PassengerSlotState>.unmodifiable(nextSlots),
      slotErrors: Map<int, Failure>.unmodifiable(nextSlotErrors),
      submissionFailure: () => null,
      bannerFailure: () => null,
      validatedPassengers: const <BookingDraftPassengerEntity>[],
    );

    final saveFailure = await _persistDraftFromState(nextState);
    if (isClosed) return;

    emit(
      saveFailure == null
          ? nextState
          : nextState.copyWith(bannerFailure: () => saveFailure),
    );
  }

  Future<void> _onSavedPassengerSelected(
    PassengerInfoSavedPassengerSelected event,
    Emitter<PassengerInfoState> emit,
  ) async {
    if (!state.isAuthenticated ||
        state.authenticatedUser == null ||
        (state.status != PassengerInfoStatus.loaded &&
            state.status != PassengerInfoStatus.validated)) {
      return;
    }

    if (event.passengerGroupIndex == 1) {
      final nextErrors = Map<int, Failure>.from(state.slotErrors)
        ..[1] = const Failure(
          type: FailureType.validation,
          code: 'passenger_1_saved_id_not_allowed',
        );
      emit(
        state.copyWith(
          status: PassengerInfoStatus.loaded,
          slotErrors: Map<int, Failure>.unmodifiable(nextErrors),
          validatedPassengers: const <BookingDraftPassengerEntity>[],
        ),
      );
      return;
    }

    final slotIdx = state.slots.indexWhere(
      (s) => s.passengerGroupIndex == event.passengerGroupIndex,
    );
    if (slotIdx < 0) {
      return;
    }

    final selectedId = event.savedPassengerId.trim();
    final SavedPassengerEntity? matched = state.availableSavedPassengers
        .where((sp) => sp.id.trim() == selectedId)
        .firstOrNull;

    if (selectedId.isEmpty || matched == null) {
      final nextErrors = Map<int, Failure>.from(state.slotErrors)
        ..[event.passengerGroupIndex] = const Failure(
          type: FailureType.validation,
          code: 'invalid_saved_passenger_reference',
        );
      emit(
        state.copyWith(
          status: PassengerInfoStatus.loaded,
          slotErrors: Map<int, Failure>.unmodifiable(nextErrors),
          submissionFailure: () => const Failure(
            type: FailureType.validation,
            code: 'invalid_saved_passenger_reference',
          ),
          validatedPassengers: const <BookingDraftPassengerEntity>[],
        ),
      );
      return;
    }

    if (matched.userId.trim() != state.authenticatedUser!.id.trim()) {
      final nextErrors = Map<int, Failure>.from(state.slotErrors)
        ..[event.passengerGroupIndex] = const Failure(
          type: FailureType.unauthorized,
          code: 'unowned_saved_passenger_reference',
        );
      emit(
        state.copyWith(
          status: PassengerInfoStatus.loaded,
          slotErrors: Map<int, Failure>.unmodifiable(nextErrors),
          submissionFailure: () => const Failure(
            type: FailureType.unauthorized,
            code: 'unowned_saved_passenger_reference',
          ),
          validatedPassengers: const <BookingDraftPassengerEntity>[],
        ),
      );
      return;
    }

    final alreadyAssignedElsewhere = state.slots.any(
      (s) =>
          s.passengerGroupIndex != event.passengerGroupIndex &&
          s.savedPassengerId?.trim() == selectedId,
    );
    if (alreadyAssignedElsewhere) {
      final nextErrors = Map<int, Failure>.from(state.slotErrors)
        ..[event.passengerGroupIndex] = const Failure(
          type: FailureType.validation,
          code: 'duplicate_saved_passenger',
        );
      emit(
        state.copyWith(
          status: PassengerInfoStatus.loaded,
          slotErrors: Map<int, Failure>.unmodifiable(nextErrors),
          submissionFailure: () => const Failure(
            type: FailureType.validation,
            code: 'duplicate_saved_passenger',
          ),
          validatedPassengers: const <BookingDraftPassengerEntity>[],
        ),
      );
      return;
    }

    final normalizedMobile =
        AuthInputNormalizer.normalizeBangladeshMobile(matched.mobile) ??
        matched.mobile.trim();
    final rawEmail = matched.email?.trim() ?? '';
    final normalizedEmail = rawEmail.isEmpty
        ? null
        : AuthInputNormalizer.normalizeEmail(rawEmail);

    final updatedSlot = state.slots[slotIdx].copyWith(
      fullName: matched.fullName.trim(),
      mobile: normalizedMobile,
      email: () => normalizedEmail,
      savedPassengerId: () => selectedId,
      isDraftSnapshot: false,
    );
    final nextSlots = List<PassengerSlotState>.from(state.slots)
      ..[slotIdx] = updatedSlot;
    final nextErrors = Map<int, Failure>.from(state.slotErrors)
      ..remove(event.passengerGroupIndex);

    final nextState = state.copyWith(
      status: PassengerInfoStatus.loaded,
      slots: List<PassengerSlotState>.unmodifiable(nextSlots),
      slotErrors: Map<int, Failure>.unmodifiable(nextErrors),
      submissionFailure: () => null,
      bannerFailure: () => null,
      validatedPassengers: const <BookingDraftPassengerEntity>[],
    );

    final saveFailure = await _persistDraftFromState(nextState);
    if (isClosed) return;

    emit(
      saveFailure == null
          ? nextState
          : nextState.copyWith(bannerFailure: () => saveFailure),
    );
  }

  Future<void> _onSavedPassengersReloadRequested(
    PassengerInfoSavedPassengersReloadRequested event,
    Emitter<PassengerInfoState> emit,
  ) async {
    if (!state.isAuthenticated || state.authenticatedUser == null) {
      return;
    }
    final savedRes = await _getSavedPassengersUsecase();
    if (isClosed) return;

    await savedRes.fold(
      (Failure failure) async {
        emit(state.copyWith(bannerFailure: () => failure));
      },
      (List<SavedPassengerEntity> loaded) async {
        final owned = List<SavedPassengerEntity>.unmodifiable(
          loaded.where(
            (sp) => sp.userId.trim() == state.authenticatedUser!.id.trim(),
          ),
        );
        final byId = <String, SavedPassengerEntity>{
          for (final sp in owned)
            if (sp.id.trim().isNotEmpty) sp.id.trim(): sp,
        };
        final refreshedSlots = state.slots
            .map((PassengerSlotState slot) {
              if (slot.passengerGroupIndex == 1) {
                return slot;
              }
              final id = slot.savedPassengerId?.trim();
              if (id == null || id.isEmpty) {
                return slot;
              }
              final matched = byId[id];
              if (matched == null) {
                return slot.copyWith(
                  fullName: '',
                  mobile: '',
                  email: () => null,
                  savedPassengerId: () => null,
                  isDraftSnapshot: false,
                );
              }
              if (slot.fullName.trim().isNotEmpty) {
                // Preserve the previously captured checkout snapshot even if
                // the Saved Passenger profile was edited after selection.
                return slot.copyWith(isDraftSnapshot: true);
              }
              final normalizedMobile =
                  AuthInputNormalizer.normalizeBangladeshMobile(
                    matched.mobile,
                  ) ??
                  matched.mobile.trim();
              final rawEmail = matched.email?.trim() ?? '';
              final normalizedEmail = rawEmail.isEmpty
                  ? null
                  : AuthInputNormalizer.normalizeEmail(rawEmail);
              return slot.copyWith(
                fullName: matched.fullName.trim(),
                mobile: normalizedMobile,
                email: () => normalizedEmail,
                savedPassengerId: () => id,
                isDraftSnapshot: false,
              );
            })
            .toList(growable: false);

        final nextState = state.copyWith(
          availableSavedPassengers: owned,
          slots: List<PassengerSlotState>.unmodifiable(refreshedSlots),
        );
        final saveFailure = await _persistDraftFromState(nextState);
        if (isClosed) return;
        emit(
          saveFailure == null
              ? nextState
              : nextState.copyWith(bannerFailure: () => saveFailure),
        );
      },
    );
  }

  Future<void> _onSlotCleared(
    PassengerInfoSlotCleared event,
    Emitter<PassengerInfoState> emit,
  ) async {
    if (state.status != PassengerInfoStatus.loaded &&
        state.status != PassengerInfoStatus.validated) {
      return;
    }
    if (state.isAuthenticated && event.passengerGroupIndex == 1) {
      return;
    }

    final idx = state.slots.indexWhere(
      (s) => s.passengerGroupIndex == event.passengerGroupIndex,
    );
    if (idx < 0) {
      return;
    }

    final clearedSlot = state.slots[idx].copyWith(
      fullName: '',
      mobile: '',
      email: () => null,
      savedPassengerId: () => null,
      isDraftSnapshot: false,
    );
    final nextSlots = List<PassengerSlotState>.from(state.slots)
      ..[idx] = clearedSlot;
    final nextErrors = Map<int, Failure>.from(state.slotErrors)
      ..remove(event.passengerGroupIndex);

    final nextState = state.copyWith(
      status: PassengerInfoStatus.loaded,
      slots: List<PassengerSlotState>.unmodifiable(nextSlots),
      slotErrors: Map<int, Failure>.unmodifiable(nextErrors),
      submissionFailure: () => null,
      bannerFailure: () => null,
      validatedPassengers: const <BookingDraftPassengerEntity>[],
    );

    final saveFailure = await _persistDraftFromState(nextState);
    if (isClosed) return;
    emit(
      saveFailure == null
          ? nextState
          : nextState.copyWith(bannerFailure: () => saveFailure),
    );
  }

  Future<void> _onContinueRequested(
    PassengerInfoContinueRequested event,
    Emitter<PassengerInfoState> emit,
  ) async {
    if (state.isSubmitting) {
      return;
    }
    if (state.status == PassengerInfoStatus.holdExpired ||
        state.status == PassengerInfoStatus.requiresSeatSelection) {
      return;
    }
    if (state.status != PassengerInfoStatus.loaded &&
        state.status != PassengerInfoStatus.validated) {
      return;
    }

    final remaining = _computeRemainingSeconds(state.activeHoldExpiry);
    if (state.activeHoldExpiry == null || remaining <= 0) {
      _stopCountdown();
      emit(
        state.copyWith(
          status: PassengerInfoStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          isSubmitting: false,
          validatedPassengers: const <BookingDraftPassengerEntity>[],
          bannerFailure: () => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        ),
      );
      return;
    }

    // Ensure session has not switched mid-flight without being handled.
    final currentSession = _sessionBloc.state;
    final sessionIsAuth = _isSessionAuthenticated(currentSession);
    if (sessionIsAuth != state.isAuthenticated ||
        (sessionIsAuth &&
            currentSession.userId?.trim() != state.authenticatedUser?.id.trim())) {
      await _onSessionChanged(PassengerInfoSessionChanged(currentSession), emit);
      return;
    }

    emit(
      state.copyWith(
        isSubmitting: true,
        submissionFailure: () => null,
      ),
    );

    // 1. Authoritative SQLite seat-hold verification before accepting continue.
    final seatsByTrip = state.seatsByTrip;
    if (seatsByTrip.isEmpty) {
      _stopCountdown();
      emit(
        state.copyWith(
          status: PassengerInfoStatus.holdExpired,
          isSubmitting: false,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          validatedPassengers: const <BookingDraftPassengerEntity>[],
          bannerFailure: () => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        ),
      );
      return;
    }

    final verifyRes = await _verifySeatHoldsUsecase(seatsByTrip: seatsByTrip);
    if (isClosed) return;

    final DateTime? verifiedExpiry = verifyRes.fold(
      (_) => null,
      (DateTime e) => e.toUtc(),
    );
    if (verifiedExpiry == null || _computeRemainingSeconds(verifiedExpiry) <= 0) {
      _stopCountdown();
      final holdFailure = verifyRes.fold(
        (f) => f,
        (_) => const Failure(type: FailureType.holdExpired, code: 'hold_expired'),
      );
      emit(
        state.copyWith(
          status: PassengerInfoStatus.holdExpired,
          isSubmitting: false,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          validatedPassengers: const <BookingDraftPassengerEntity>[],
          bannerFailure: () => holdFailure,
        ),
      );
      return;
    }

    // 2. Validate complete slot collection via domain validator.
    final draftPassengers = state.slots
        .map((PassengerSlotState slot) => slot.toDraftPassenger())
        .toList(growable: false);
    final preservedSnapshotSlotIndices = state.slots
        .where((PassengerSlotState s) =>
            s.isDraftSnapshot && s.hasAssignedSavedPassenger)
        .map((PassengerSlotState s) => s.passengerGroupIndex)
        .toSet();
    final report = PassengerInfoValidator.validateCheckoutSlotsDetailed(
      passengerBreakdown: state.passengerBreakdown,
      passengers: draftPassengers,
      isAuthenticated: state.isAuthenticated,
      authenticatedUser: state.authenticatedUser,
      ownedSavedPassengers: state.availableSavedPassengers,
      preservedSnapshotSlotIndices: preservedSnapshotSlotIndices,
    );

    if (!report.isValid) {
      emit(
        state.copyWith(
          status: PassengerInfoStatus.loaded,
          isSubmitting: false,
          activeHoldExpiry: () => verifiedExpiry,
          remainingHoldSeconds: _computeRemainingSeconds(verifiedExpiry),
          slotErrors: report.slotErrors,
          submissionFailure: () => report.primaryFailure,
          validatedPassengers: const <BookingDraftPassengerEntity>[],
        ),
      );
      return;
    }

    final normalizedSlots = _applyNormalizedPassengersToSlots(
      state.slots,
      report.normalizedPassengers,
    );

    final validatedState = state.copyWith(
      status: PassengerInfoStatus.validated,
      slots: normalizedSlots,
      isSubmitting: false,
      activeHoldExpiry: () => verifiedExpiry,
      remainingHoldSeconds: _computeRemainingSeconds(verifiedExpiry),
      slotErrors: const <int, Failure>{},
      submissionFailure: () => null,
      validatedPassengers: report.normalizedPassengers,
      validatedDestination: event.destination,
    );

    final saveFailure = await _persistDraftFromState(validatedState);
    if (isClosed) return;

    emit(
      saveFailure == null
          ? validatedState
          : validatedState.copyWith(bannerFailure: () => saveFailure),
    );
  }

  Future<void> _onSessionChanged(
    PassengerInfoSessionChanged event,
    Emitter<PassengerInfoState> emit,
  ) async {
    if (state.status == PassengerInfoStatus.initial || state.args == null) {
      return;
    }

    final nextIsAuth = _isSessionAuthenticated(event.sessionState);
    final nextUserId = event.sessionState.userId?.trim();
    final sameOwner =
        nextIsAuth == state.isAuthenticated &&
        (!nextIsAuth || nextUserId == state.authenticatedUser?.id.trim());
    if (sameOwner) {
      return;
    }

    _isRefreshingHold = false;
    _stopCountdown();

    if (state.isAuthenticated && !nextIsAuth) {
      // Phase 2.4C Decision 2: Never transfer authenticated holds to guest,
      // wipe authenticated Passenger 1 data & Saved Passenger IDs, clear seats,
      // and require fresh guest seat selection.
      final previousUserId = state.authenticatedUser?.id.trim();
      final draftForTransition = _buildDraftEntityFromState(state).copyWith(
        ownerContext: previousUserId != null && previousUserId.isNotEmpty
            ? () => BookingDraftOwnerContext.authenticated(previousUserId)
            : null,
      );

      final transitionRes = await _authToGuestTransitionUsecase(
        draft: draftForTransition,
        previousAuthenticatedUserId: previousUserId,
      );
      if (isClosed) return;

      Failure? transitionFailure;
      await transitionRes.fold(
        (Failure failure) async {
          transitionFailure = failure;
        },
        (AuthToGuestTransitionResult result) async {
          transitionFailure = result.releaseFailure;
          // Ensure authenticated Passenger 1 PII is not retained into guest flow.
          final withoutAuthP1 = result.draft.copyWith(
            passengers: result.draft.passengers
                .where((p) => p.passengerGroupIndex != 1)
                .map((p) => p.copyWith(savedPassengerId: () => null))
                .toList(growable: false),
            updatedAt: _nowUtc(),
          );
          await _saveBookingDraftUsecase(withoutAuthP1);
        },
      );
      if (isClosed) return;

      final guestSlots = state.slots
          .map((PassengerSlotState slot) {
            if (slot.passengerGroupIndex == 1) {
              return slot.copyWith(
                isReadOnly: false,
                fullName: '',
                mobile: '',
                email: () => null,
                savedPassengerId: () => null,
                leg1SeatId: '',
                leg1SeatNumber: '',
                leg2SeatId: () => null,
                leg2SeatNumber: () => null,
              );
            }
            return slot.copyWith(
              isReadOnly: false,
              savedPassengerId: () => null,
              leg1SeatId: '',
              leg1SeatNumber: '',
              leg2SeatId: () => null,
              leg2SeatNumber: () => null,
            );
          })
          .toList(growable: false);

      emit(
        state.copyWith(
          status: PassengerInfoStatus.requiresSeatSelection,
          slots: List<PassengerSlotState>.unmodifiable(guestSlots),
          isAuthenticated: false,
          authenticatedUser: () => null,
          availableSavedPassengers: const <SavedPassengerEntity>[],
          slotErrors: const <int, Failure>{},
          submissionFailure: () => null,
          validatedPassengers: const <BookingDraftPassengerEntity>[],
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          isSubmitting: false,
          bannerFailure: () =>
              transitionFailure ??
              const Failure(
                type: FailureType.conflict,
                code: 'hold_ownership_conflict',
              ),
        ),
      );
      return;
    }

    // Guest -> Authenticated or User A -> User B switch: prior holds cannot be
    // claimed by the new account, so release any releasable holds and require
    // fresh seat selection under the new session owner.
    final releaseTargets = <SeatHoldReleaseTarget>[
      if (state.leg1TripId.trim().isNotEmpty)
        SeatHoldReleaseTarget(tripId: state.leg1TripId.trim()),
      if (state.isConnecting &&
          state.leg2TripId != null &&
          state.leg2TripId!.trim().isNotEmpty)
        SeatHoldReleaseTarget(tripId: state.leg2TripId!.trim()),
    ];
    if (releaseTargets.isNotEmpty) {
      await _releaseSeatHoldsUsecase(targets: releaseTargets);
      if (isClosed) return;
    }

    UserEntity? nextUser;
    List<SavedPassengerEntity> nextSaved = const <SavedPassengerEntity>[];
    if (nextIsAuth && nextUserId != null && nextUserId.isNotEmpty) {
      final userRes = await _getUserByIdUsecase(nextUserId);
      if (isClosed) return;
      nextUser = userRes.fold((_) => null, (u) => u);
      final savedRes = await _getSavedPassengersUsecase();
      if (isClosed) return;
      nextSaved = savedRes.fold(
        (_) => const <SavedPassengerEntity>[],
        (s) => nextUser == null
            ? const <SavedPassengerEntity>[]
            : List<SavedPassengerEntity>.unmodifiable(
                s.where((sp) => sp.userId.trim() == nextUser!.id.trim()),
              ),
      );
    }

    final nextSlots = _buildSlotsFromBreakdown(
      breakdown: state.passengerBreakdown,
      isAuthenticated: nextIsAuth && nextUser != null,
      authenticatedUser: nextUser,
      leg1SeatIds: const <String>[],
      leg2SeatIds: const <String>[],
      leg1SeatNumbers: const <String>[],
      leg2SeatNumbers: const <String>[],
      seedPassengers: const <BookingDraftPassengerEntity>[],
      ownedSavedPassengers: nextSaved,
    );

    emit(
      state.copyWith(
        status: PassengerInfoStatus.requiresSeatSelection,
        slots: List<PassengerSlotState>.unmodifiable(nextSlots),
        isAuthenticated: nextIsAuth && nextUser != null,
        authenticatedUser: () => nextUser,
        availableSavedPassengers: nextSaved,
        slotErrors: const <int, Failure>{},
        submissionFailure: () => null,
        validatedPassengers: const <BookingDraftPassengerEntity>[],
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

  void _onHoldTicked(
    PassengerInfoHoldTicked event,
    Emitter<PassengerInfoState> emit,
  ) {
    final expiry = state.activeHoldExpiry;
    if (expiry == null) {
      _stopCountdown();
      return;
    }

    final remaining = _computeRemainingSeconds(expiry);
    if (remaining <= 0) {
      add(const PassengerInfoHoldExpired());
      return;
    }

    if (remaining != state.remainingHoldSeconds) {
      emit(state.copyWith(remainingHoldSeconds: remaining));
    }
  }

  Future<void> _onHoldRefreshRequested(
    PassengerInfoHoldRefreshRequested event,
    Emitter<PassengerInfoState> emit,
  ) async {
    if (_isRefreshingHold) {
      return;
    }
    if (state.status != PassengerInfoStatus.loaded &&
        state.status != PassengerInfoStatus.validated) {
      return;
    }

    final currentExpiry = state.activeHoldExpiry;
    final localRemaining = _computeRemainingSeconds(currentExpiry);
    if (currentExpiry == null || localRemaining <= 0) {
      _stopCountdown();
      emit(
        state.copyWith(
          status: PassengerInfoStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          isSubmitting: false,
          validatedPassengers: const <BookingDraftPassengerEntity>[],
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
          status: PassengerInfoStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          isSubmitting: false,
          validatedPassengers: const <BookingDraftPassengerEntity>[],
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
    final prevUserId = state.authenticatedUser?.id.trim();

    try {
      final verifyRes = await _verifySeatHoldsUsecase(seatsByTrip: seatsByTrip);
      if (generation != _loadGeneration || isClosed) {
        return;
      }

      final currentSession = _sessionBloc.state;
      final sessionIsAuth = _isSessionAuthenticated(currentSession);
      if (sessionIsAuth != wasAuth ||
          (sessionIsAuth && currentSession.userId?.trim() != prevUserId)) {
        await _onSessionChanged(
          PassengerInfoSessionChanged(currentSession),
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
            status: PassengerInfoStatus.holdExpired,
            activeHoldExpiry: () => null,
            remainingHoldSeconds: 0,
            isSubmitting: false,
            validatedPassengers: const <BookingDraftPassengerEntity>[],
            bannerFailure: () => holdFailure,
          ),
        );
        return;
      }

      // Never renew or extend the original hold expiry timestamp.
      final effectiveExpiry = currentExpiry.isBefore(authoritativeExpiry)
          ? currentExpiry
          : authoritativeExpiry;
      final refreshedRemaining = _computeRemainingSeconds(effectiveExpiry);
      if (refreshedRemaining <= 0) {
        _stopCountdown();
        emit(
          state.copyWith(
            status: PassengerInfoStatus.holdExpired,
            activeHoldExpiry: () => null,
            remainingHoldSeconds: 0,
            isSubmitting: false,
            validatedPassengers: const <BookingDraftPassengerEntity>[],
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
          activeHoldExpiry: () => effectiveExpiry,
          remainingHoldSeconds: refreshedRemaining,
        ),
      );
    } finally {
      _isRefreshingHold = false;
    }
  }

  void _onHoldExpired(
    PassengerInfoHoldExpired event,
    Emitter<PassengerInfoState> emit,
  ) {
    _isRefreshingHold = false;
    _stopCountdown();
    emit(
      state.copyWith(
        status: PassengerInfoStatus.holdExpired,
        activeHoldExpiry: () => null,
        remainingHoldSeconds: 0,
        isSubmitting: false,
        validatedPassengers: const <BookingDraftPassengerEntity>[],
        bannerFailure: () =>
            const Failure(type: FailureType.holdExpired, code: 'hold_expired'),
      ),
    );
  }

  Future<BookingDraftEntity> _sanitizeTransitionedDraft(
    BookingDraftEntity draft,
  ) async {
    final cleanedPassengers = draft.passengers
        .where((p) => p.passengerGroupIndex != 1)
        .map((p) => p.copyWith(savedPassengerId: () => null))
        .toList(growable: false);
    if (cleanedPassengers.length == draft.passengers.length &&
        draft.passengers.every((p) => p.savedPassengerId == null)) {
      return draft;
    }
    final sanitized = draft.copyWith(
      passengers: cleanedPassengers,
      updatedAt: _nowUtc(),
    );
    await _saveBookingDraftUsecase(sanitized);
    return sanitized;
  }

  Future<Failure?> _persistDraftFromState(PassengerInfoState target) async {
    if (target.leg1TripId.trim().isEmpty || !target.passengerBreakdown.isValid) {
      return null;
    }
    final draft = _buildDraftEntityFromState(target);
    final res = await _saveBookingDraftUsecase(draft);
    return res.fold((f) => f, (_) => null);
  }

  BookingDraftEntity _buildDraftEntityFromState(PassengerInfoState target) {
    final currentOwner = _holdOwnerProvider.resolveOwnerForRead();
    BookingDraftOwnerContext? ownerContext;
    if (currentOwner != null) {
      ownerContext = BookingDraftOwnerContext.fromSeatHoldOwner(currentOwner);
    } else if (target.isAuthenticated && target.authenticatedUser != null) {
      ownerContext = BookingDraftOwnerContext.authenticated(
        target.authenticatedUser!.id.trim(),
      );
    }

    final draftPassengers = <BookingDraftPassengerEntity>[];
    for (final slot in target.slots) {
      final hasData =
          slot.fullName.trim().isNotEmpty ||
          slot.mobile.trim().isNotEmpty ||
          (slot.email?.trim().isNotEmpty ?? false) ||
          slot.hasAssignedSavedPassenger;
      if (hasData) {
        draftPassengers.add(slot.toDraftPassenger());
      }
    }

    return BookingDraftEntity(
      journeyType: target.isConnecting
          ? BookingJourneyType.connecting
          : BookingJourneyType.direct,
      leg1TripId: target.leg1TripId.trim(),
      leg2TripId: target.isConnecting ? target.leg2TripId?.trim() : null,
      passengerBreakdown: target.passengerBreakdown,
      leg1SelectedSeatIds: target.leg1SelectedSeatIds,
      leg2SelectedSeatIds: target.leg2SelectedSeatIds,
      passengers: List<BookingDraftPassengerEntity>.unmodifiable(
        draftPassengers,
      ),
      cachedHoldExpiry: target.activeHoldExpiry?.toUtc(),
      ownerContext: ownerContext,
      updatedAt: _nowUtc(),
    );
  }

  List<PassengerSlotState> _buildSlotsFromBreakdown({
    required PassengerBreakdown breakdown,
    required bool isAuthenticated,
    UserEntity? authenticatedUser,
    required List<String> leg1SeatIds,
    required List<String> leg2SeatIds,
    required List<String> leg1SeatNumbers,
    required List<String> leg2SeatNumbers,
    required List<BookingDraftPassengerEntity> seedPassengers,
    required List<SavedPassengerEntity> ownedSavedPassengers,
  }) {
    final seedByIndex = <int, BookingDraftPassengerEntity>{
      for (final p in seedPassengers) p.passengerGroupIndex: p,
    };
    final savedById = <String, SavedPassengerEntity>{
      for (final sp in ownedSavedPassengers)
        if (sp.id.trim().isNotEmpty) sp.id.trim(): sp,
    };

    final totalSlots = breakdown.seatCount;
    final slots = <PassengerSlotState>[];

    for (var i = 1; i <= totalSlots; i++) {
      final passengerType = i <= breakdown.adults
          ? BookingPassengerType.adult
          : BookingPassengerType.child;
      final seatIdx = i - 1;
      final leg1Id = seatIdx < leg1SeatIds.length ? leg1SeatIds[seatIdx] : '';
      final leg1Label = seatIdx < leg1SeatNumbers.length
          ? leg1SeatNumbers[seatIdx]
          : '';
      final leg2Id = seatIdx < leg2SeatIds.length ? leg2SeatIds[seatIdx] : null;
      final leg2Label = seatIdx < leg2SeatNumbers.length
          ? leg2SeatNumbers[seatIdx]
          : null;

      if (isAuthenticated && authenticatedUser != null) {
        if (i == 1) {
          final accountMobile =
              AuthInputNormalizer.normalizeBangladeshMobile(
                authenticatedUser.mobile,
              ) ??
              authenticatedUser.mobile.trim();
          final rawEmail = authenticatedUser.email?.trim() ?? '';
          final accountEmail = rawEmail.isEmpty
              ? null
              : AuthInputNormalizer.normalizeEmail(rawEmail);
          slots.add(
            PassengerSlotState(
              passengerGroupIndex: 1,
              passengerType: passengerType,
              isReadOnly: true,
              fullName: authenticatedUser.fullName.trim(),
              mobile: accountMobile,
              email: accountEmail,
              savedPassengerId: null,
              leg1SeatId: leg1Id,
              leg1SeatNumber: leg1Label,
              leg2SeatId: leg2Id,
              leg2SeatNumber: leg2Label,
            ),
          );
          continue;
        }

        final seeded = seedByIndex[i];
        final seededId = seeded?.savedPassengerId?.trim();
        final matchedSaved = (seededId != null && seededId.isNotEmpty)
            ? savedById[seededId]
            : null;
        if (matchedSaved != null &&
            matchedSaved.userId.trim() == authenticatedUser.id.trim()) {
          final hasCapturedSnapshot =
              seeded != null &&
              PassengerInfoValidator.validatePassengerFields(
                fullName: seeded.fullName,
                mobile: seeded.mobile,
                email: seeded.email,
              ).isRight();

          if (hasCapturedSnapshot) {
            final normalizedSeed =
                PassengerInfoValidator.validatePassengerFields(
                  fullName: seeded.fullName,
                  mobile: seeded.mobile,
                  email: seeded.email,
                ).getOrElse(() => throw StateError('Unreachable'));
            slots.add(
              PassengerSlotState(
                passengerGroupIndex: i,
                passengerType: passengerType,
                isReadOnly: false,
                fullName: normalizedSeed.fullName,
                mobile: normalizedSeed.mobile,
                email: normalizedSeed.email,
                savedPassengerId: seededId,
                isDraftSnapshot: true,
                leg1SeatId: leg1Id,
                leg1SeatNumber: leg1Label,
                leg2SeatId: leg2Id,
                leg2SeatNumber: leg2Label,
              ),
            );
          } else {
            final spMobile =
                AuthInputNormalizer.normalizeBangladeshMobile(
                  matchedSaved.mobile,
                ) ??
                matchedSaved.mobile.trim();
            final rawSpEmail = matchedSaved.email?.trim() ?? '';
            final spEmail = rawSpEmail.isEmpty
                ? null
                : AuthInputNormalizer.normalizeEmail(rawSpEmail);
            slots.add(
              PassengerSlotState(
                passengerGroupIndex: i,
                passengerType: passengerType,
                isReadOnly: false,
                fullName: matchedSaved.fullName.trim(),
                mobile: spMobile,
                email: spEmail,
                savedPassengerId: seededId,
                isDraftSnapshot: false,
                leg1SeatId: leg1Id,
                leg1SeatNumber: leg1Label,
                leg2SeatId: leg2Id,
                leg2SeatNumber: leg2Label,
              ),
            );
          }
        } else {
          slots.add(
            PassengerSlotState(
              passengerGroupIndex: i,
              passengerType: passengerType,
              isReadOnly: false,
              leg1SeatId: leg1Id,
              leg1SeatNumber: leg1Label,
              leg2SeatId: leg2Id,
              leg2SeatNumber: leg2Label,
            ),
          );
        }
        continue;
      }

      // Guest flow: editable manual fields; savedPassengerId always null.
      final seeded = seedByIndex[i];
      slots.add(
        PassengerSlotState(
          passengerGroupIndex: i,
          passengerType: passengerType,
          isReadOnly: false,
          fullName: seeded?.fullName ?? '',
          mobile: seeded?.mobile ?? '',
          email: seeded?.email,
          savedPassengerId: null,
          leg1SeatId: leg1Id,
          leg1SeatNumber: leg1Label,
          leg2SeatId: leg2Id,
          leg2SeatNumber: leg2Label,
        ),
      );
    }

    return slots;
  }

  List<PassengerSlotState> _applyNormalizedPassengersToSlots(
    List<PassengerSlotState> slots,
    List<BookingDraftPassengerEntity> normalized,
  ) {
    final byIndex = <int, BookingDraftPassengerEntity>{
      for (final p in normalized) p.passengerGroupIndex: p,
    };
    return List<PassengerSlotState>.unmodifiable(
      slots.map((PassengerSlotState slot) {
        final norm = byIndex[slot.passengerGroupIndex];
        if (norm == null) return slot;
        return slot.copyWith(
          fullName: norm.fullName,
          mobile: norm.mobile,
          email: () => norm.email,
          savedPassengerId: () => norm.savedPassengerId,
        );
      }),
    );
  }

  bool _doesDraftMatchJourneyAndOwner({
    required BookingDraftEntity draft,
    required PassengerInfoArgs args,
    required SeatHoldOwner? currentOwner,
  }) {
    if (draft.isConnecting != args.isConnecting ||
        draft.leg1TripId.trim() != args.leg1TripId.trim() ||
        (args.isConnecting &&
            draft.leg2TripId?.trim() != args.leg2TripId?.trim()) ||
        draft.passengerBreakdown != args.passengerBreakdown) {
      return false;
    }
    final draftOwner = draft.ownerContext;
    if (draftOwner == null || currentOwner == null) {
      return false;
    }
    if (draftOwner.isAuthenticated && currentOwner.isAuthenticated) {
      return draftOwner.userId == currentOwner.userId;
    }
    if (draftOwner.isGuest && currentOwner.isGuest) {
      return draftOwner.guestSessionId == currentOwner.guestSessionId;
    }
    return false;
  }

  List<String>? _resolveHeldSeatNumbers(
    TripSeatMapEntity seatMap,
    List<String> selectedSeatIds,
  ) {
    final byId = <String, TripSeatEntity>{
      for (final seat in seatMap.seats) seat.id: seat,
    };
    final labels = <String>[];
    for (final seatId in selectedSeatIds) {
      final seat = byId[seatId];
      if (seat == null || seat.status != SeatAvailabilityStatus.heldBySelf) {
        return null;
      }
      labels.add(seat.seatNumber);
    }
    return List<String>.unmodifiable(labels);
  }

  bool _isSessionAuthenticated(SessionState session) =>
      session.isAuthenticated &&
      session.userId != null &&
      session.userId!.trim().isNotEmpty;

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

  DateTime _nowUtc() =>
      DateTime.fromMillisecondsSinceEpoch(_clock.nowUtcMs(), isUtc: true);

  void _startCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isClosed) {
        add(const PassengerInfoHoldTicked());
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
    await _sessionSubscription.cancel();
    return super.close();
  }
}
