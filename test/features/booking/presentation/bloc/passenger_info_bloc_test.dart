import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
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
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passengers_usecase.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _MockGetUserByIdUsecase extends Mock implements IGetUserByIdUsecase {}

class _MockGetSavedPassengersUsecase extends Mock
    implements IGetSavedPassengersUsecase {}

class _MockGetTripDetailsUsecase extends Mock
    implements IGetTripDetailsUsecase {}

class _MockGetConnectionDetailsUsecase extends Mock
    implements IGetConnectionDetailsUsecase {}

class _MockGetTripSeatMapUsecase extends Mock
    implements IGetTripSeatMapUsecase {}

class _MockVerifySeatHoldsUsecase extends Mock
    implements IVerifySeatHoldsUsecase {}

class _MockReleaseSeatHoldsUsecase extends Mock
    implements IReleaseSeatHoldsUsecase {}

class _MockBookingDraftRepository extends Mock
    implements IBookingDraftRepository {}

class _MockRestoreBookingDraftUsecase extends Mock
    implements IRestoreBookingDraftUsecase {}

class _MockSaveBookingDraftUsecase extends Mock
    implements ISaveBookingDraftUsecase {}

class _MockHandleAuthToGuestTransitionUsecase extends Mock
    implements IHandleBookingAuthToGuestTransitionUsecase {}

class _MockBookingHoldOwnerProvider extends Mock
    implements IBookingHoldOwnerProvider {}

class _FakeClock implements IBookingClock {
  _FakeClock(this.currentUtcMs);

  int currentUtcMs;

  @override
  int nowUtcMs() => currentUtcMs;
}

class _FakePeriodicTimer implements Timer {
  _FakePeriodicTimer(this.duration, this._callback);

  final Duration duration;
  final void Function(Timer) _callback;
  bool _active = true;
  int _tick = 0;

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;

  void fire() {
    if (_active) {
      _tick++;
      _callback(this);
    }
  }

  @override
  void cancel() {
    _active = false;
  }
}

void main() {
  late _MockSessionBloc sessionBloc;
  late StreamController<SessionState> sessionController;
  late _MockGetUserByIdUsecase getUserById;
  late _MockGetSavedPassengersUsecase getSavedPassengers;
  late _MockGetTripDetailsUsecase getTripDetails;
  late _MockGetConnectionDetailsUsecase getConnectionDetails;
  late _MockGetTripSeatMapUsecase getTripSeatMap;
  late _MockVerifySeatHoldsUsecase verifySeatHolds;
  late _MockReleaseSeatHoldsUsecase releaseSeatHolds;
  late _MockBookingDraftRepository draftRepository;
  late _MockRestoreBookingDraftUsecase restoreDraft;
  late _MockSaveBookingDraftUsecase saveDraft;
  late _MockHandleAuthToGuestTransitionUsecase authToGuestTransition;
  late _MockBookingHoldOwnerProvider holdOwnerProvider;
  late _FakeClock clock;

  final baseNowUtcMs = DateTime.utc(2026, 12, 15, 10, 0).millisecondsSinceEpoch;
  final holdExpiry = DateTime.fromMillisecondsSinceEpoch(
    baseNowUtcMs + 180000,
    isUtc: true,
  );
  final userCreated = DateTime.utc(2026, 12, 1, 8, 0);

  final rahimUser = UserEntity(
    id: 'user_rahim',
    fullName: 'Rahim Ahmed',
    mobile: '+8801711000001',
    email: 'RAHIM@EXAMPLE.COM',
    createdAt: userCreated,
    updatedAt: userCreated,
  );

  final sp1 = SavedPassengerEntity(
    id: 'sp_1',
    userId: 'user_rahim',
    fullName: 'Sadia Akter',
    displayName: 'Sadia',
    mobile: '01811111111',
    relationshipLabel: 'spouse',
    createdAt: userCreated,
    updatedAt: userCreated,
  );

  final sp2 = SavedPassengerEntity(
    id: 'sp_2',
    userId: 'user_rahim',
    fullName: 'Tanvir Hasan',
    displayName: 'Tanvir',
    mobile: '01911111111',
    email: 'tanvir@example.com',
    relationshipLabel: 'sibling',
    createdAt: userCreated,
    updatedAt: userCreated,
  );

  final spUnowned = SavedPassengerEntity(
    id: 'sp_other',
    userId: 'user_karim',
    fullName: 'Karim Relative',
    displayName: 'Relative',
    mobile: '01611111111',
    createdAt: userCreated,
    updatedAt: userCreated,
  );

  const testOperator = TripOperatorEntity(
    id: 'op_1',
    name: 'Hanif Enterprise',
    isVerified: true,
    allowsExchange: true,
    exchangeCutoffMinutes: 120,
    cancellationPolicy: CancellationPolicyEntity(
      gte24HoursPercent: 80,
      gte6HoursPercent: 50,
      lt6HoursPercent: 0,
    ),
  );

  final trip1 = TripDetailsEntity(
    tripId: 'trip_1',
    routeId: 'route_1',
    operator: testOperator,
    busName: 'Hanif AC Business',
    busType: 'ac_business',
    origin: const TripStopPointEntity(
      stopId: 'stop_dhk',
      cityCode: 'DHK',
      cityName: 'Dhaka',
      terminalPoint: 'Gabtoli',
    ),
    destination: const TripStopPointEntity(
      stopId: 'stop_rng',
      cityCode: 'RNG',
      cityName: 'Rangpur',
      terminalPoint: 'Modern More',
    ),
    departureAt: DateTime.utc(2026, 12, 16, 2, 0),
    arrivalAt: DateTime.utc(2026, 12, 16, 8, 0),
    facilities: const <String>['ac', 'wifi'],
    fareMinor: 120000,
    totalSeats: 16,
    availableSeats: 10,
  );

  final trip2 = TripDetailsEntity(
    tripId: 'trip_2',
    routeId: 'route_2',
    operator: testOperator,
    busName: 'Hanif Connect',
    busType: 'non_ac',
    origin: const TripStopPointEntity(
      stopId: 'stop_rng',
      cityCode: 'RNG',
      cityName: 'Rangpur',
      terminalPoint: 'Modern More',
    ),
    destination: const TripStopPointEntity(
      stopId: 'stop_bog',
      cityCode: 'BOG',
      cityName: 'Bogura',
      terminalPoint: 'Satmatha',
    ),
    departureAt: DateTime.utc(2026, 12, 16, 9, 0),
    arrivalAt: DateTime.utc(2026, 12, 16, 12, 0),
    facilities: const <String>['water'],
    fareMinor: 45000,
    totalSeats: 16,
    availableSeats: 12,
  );

  final connDetails = ConnectionDetailsEntity(
    operator: testOperator,
    leg1: trip1,
    leg2: trip2,
    hubStopId: 'stop_rng',
    hubStopName: 'Rangpur',
    transferInstructions: 'Wait at counter 2.',
    minBufferMinutes: 30,
    maxBufferMinutes: 240,
    bufferMinutes: 60,
    totalFareMinor: 165000,
    minAvailableSeats: 10,
  );

  TripSeatMapEntity buildSeatMap(String tripId, {List<String> selfHeld = const <String>['s1', 's2', 's3']}) {
    return TripSeatMapEntity(
      tripId: tripId,
      activeHoldExpiry: holdExpiry,
      seats: <TripSeatEntity>[
        TripSeatEntity(
          id: 's1',
          tripId: tripId,
          seatNumber: 'A1',
          status: selfHeld.contains('s1')
              ? SeatAvailabilityStatus.heldBySelf
              : SeatAvailabilityStatus.available,
          holdExpiry: selfHeld.contains('s1') ? holdExpiry : null,
        ),
        TripSeatEntity(
          id: 's2',
          tripId: tripId,
          seatNumber: 'A2',
          status: selfHeld.contains('s2')
              ? SeatAvailabilityStatus.heldBySelf
              : SeatAvailabilityStatus.available,
          holdExpiry: selfHeld.contains('s2') ? holdExpiry : null,
        ),
        TripSeatEntity(
          id: 's3',
          tripId: tripId,
          seatNumber: 'B1',
          status: selfHeld.contains('s3')
              ? SeatAvailabilityStatus.heldBySelf
              : SeatAvailabilityStatus.available,
          holdExpiry: selfHeld.contains('s3') ? holdExpiry : null,
        ),
        TripSeatEntity(
          id: 's4',
          tripId: tripId,
          seatNumber: 'B2',
          status: SeatAvailabilityStatus.available,
        ),
      ],
    );
  }

  PassengerInfoBloc createBloc() => PassengerInfoBloc(
    sessionBloc,
    getUserById,
    getSavedPassengers,
    getTripDetails,
    getConnectionDetails,
    getTripSeatMap,
    verifySeatHolds,
    releaseSeatHolds,
    draftRepository,
    restoreDraft,
    saveDraft,
    authToGuestTransition,
    holdOwnerProvider,
    clock,
  );

  setUpAll(() {
    registerFallbackValue(
      BookingDraftEntity(
        journeyType: BookingJourneyType.direct,
        leg1TripId: 'trip_1',
        passengerBreakdown: const PassengerBreakdown(adults: 1),
        updatedAt: DateTime.utc(2026, 12, 15, 10, 0),
      ),
    );
  });

  setUp(() {
    sessionBloc = _MockSessionBloc();
    sessionController = StreamController<SessionState>.broadcast();
    getUserById = _MockGetUserByIdUsecase();
    getSavedPassengers = _MockGetSavedPassengersUsecase();
    getTripDetails = _MockGetTripDetailsUsecase();
    getConnectionDetails = _MockGetConnectionDetailsUsecase();
    getTripSeatMap = _MockGetTripSeatMapUsecase();
    verifySeatHolds = _MockVerifySeatHoldsUsecase();
    releaseSeatHolds = _MockReleaseSeatHoldsUsecase();
    draftRepository = _MockBookingDraftRepository();
    restoreDraft = _MockRestoreBookingDraftUsecase();
    saveDraft = _MockSaveBookingDraftUsecase();
    authToGuestTransition = _MockHandleAuthToGuestTransitionUsecase();
    holdOwnerProvider = _MockBookingHoldOwnerProvider();
    clock = _FakeClock(baseNowUtcMs);

    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);
    when(() => sessionBloc.state).thenReturn(const SessionState.guest());
    when(() => holdOwnerProvider.resolveOwnerForRead()).thenReturn(
      const SeatHoldOwner.guest('guest_uuid_1'),
    );
    when(
      () => draftRepository.getDraft(),
    ).thenAnswer((_) async => const Right<Failure, BookingDraftEntity?>(null));
    when(
      () => saveDraft(any()),
    ).thenAnswer((Invocation inv) async => Right<Failure, BookingDraftEntity>(inv.positionalArguments[0] as BookingDraftEntity));
    when(
      () => verifySeatHolds(seatsByTrip: any(named: 'seatsByTrip')),
    ).thenAnswer((_) async => Right<Failure, DateTime>(holdExpiry));
    when(
      () => getTripDetails(tripId: 'trip_1', languageCode: any(named: 'languageCode')),
    ).thenAnswer((_) async => Right<Failure, TripDetailsEntity>(trip1));
    when(
      () => getConnectionDetails(
        leg1TripId: 'trip_1',
        leg2TripId: 'trip_2',
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer((_) async => Right<Failure, ConnectionDetailsEntity>(connDetails));
    when(
      () => getTripSeatMap(tripId: 'trip_1'),
    ).thenAnswer((_) async => Right<Failure, TripSeatMapEntity>(buildSeatMap('trip_1')));
    when(
      () => getTripSeatMap(tripId: 'trip_2'),
    ).thenAnswer((_) async => Right<Failure, TripSeatMapEntity>(buildSeatMap('trip_2')));
    when(
      () => releaseSeatHolds(targets: any(named: 'targets')),
    ).thenAnswer((_) async => const Right<Failure, Unit>(unit));
  });

  tearDown(() async {
    await sessionController.close();
  });

  group('Initialization', () {
    test('authenticated user autofills read-only Passenger 1, loads owned saved passengers, preserves adult/child & infants, direct journey', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: true,
        ),
      );
      when(() => holdOwnerProvider.resolveOwnerForRead()).thenReturn(
        const SeatHoldOwner.authenticated('user_rahim'),
      );
      when(() => getUserById('user_rahim')).thenAnswer(
        (_) async => Right<Failure, UserEntity>(rahimUser),
      );
      when(() => getSavedPassengers()).thenAnswer(
        (_) async => Right<Failure, List<SavedPassengerEntity>>(<SavedPassengerEntity>[sp1, sp2]),
      );

      final bloc = createBloc();
      addTearDown(bloc.close);

      const args = PassengerInfoArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 2, children: 1, infants: 1),
        leg1SelectedSeatIds: <String>['s1', 's2', 's3'],
      );
      bloc.add(const PassengerInfoStarted(args));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );

      final s = bloc.state;
      expect(s.isAuthenticated, isTrue);
      expect(s.isConnecting, isFalse);
      expect(s.infantCount, 1);
      expect(s.seatCount, 3);
      expect(s.slots, hasLength(3));
      expect(s.slots[0].isReadOnly, isTrue);
      expect(s.slots[0].fullName, 'Rahim Ahmed');
      expect(s.slots[0].mobile, '01711000001');
      expect(s.slots[0].email, 'rahim@example.com');
      expect(s.slots[0].savedPassengerId, isNull);
      expect(s.slots[0].passengerType, BookingPassengerType.adult);
      expect(s.slots[0].leg1SeatNumber, 'A1');
      expect(s.slots[1].passengerType, BookingPassengerType.adult);
      expect(s.slots[1].isReadOnly, isFalse);
      expect(s.slots[1].leg1SeatNumber, 'A2');
      expect(s.slots[2].passengerType, BookingPassengerType.child);
      expect(s.slots[2].leg1SeatNumber, 'B1');
      expect(s.availableSavedPassengers, <SavedPassengerEntity>[sp1, sp2]);
      expect(s.remainingHoldSeconds, 180);
      verify(() => getSavedPassengers()).called(1);
    });

    test('guest initialization creates editable slots with no saved passenger queries across connecting journey', () async {
      final bloc = createBloc();
      addTearDown(bloc.close);

      const args = PassengerInfoArgs(
        isConnecting: true,
        leg1TripId: 'trip_1',
        leg2TripId: 'trip_2',
        passengerBreakdown: PassengerBreakdown(adults: 1, children: 1, infants: 1),
        leg1SelectedSeatIds: <String>['s1', 's2'],
        leg2SelectedSeatIds: <String>['s2', 's3'],
      );
      bloc.add(const PassengerInfoStarted(args));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );

      final s = bloc.state;
      expect(s.isAuthenticated, isFalse);
      expect(s.isConnecting, isTrue);
      expect(s.connectionDetails, connDetails);
      expect(s.slots, hasLength(2));
      expect(s.slots[0].isReadOnly, isFalse);
      expect(s.slots[0].passengerType, BookingPassengerType.adult);
      expect(s.slots[0].leg1SeatNumber, 'A1');
      expect(s.slots[0].leg2SeatNumber, 'A2');
      expect(s.slots[1].passengerType, BookingPassengerType.child);
      expect(s.slots[1].leg1SeatNumber, 'A2');
      expect(s.slots[1].leg2SeatNumber, 'B1');
      expect(s.availableSavedPassengers, isEmpty);
      expect(s.infantCount, 1);
      verifyNever(() => getUserById(any()));
      verifyNever(() => getSavedPassengers());
    });

    test('emits failure for invalid PassengerInfoArgs', () async {
      final bloc = createBloc();
      addTearDown(bloc.close);

      const invalidArgs = PassengerInfoArgs(
        isConnecting: false,
        leg1TripId: '',
        passengerBreakdown: PassengerBreakdown(adults: 1),
        leg1SelectedSeatIds: <String>['s1'],
      );
      bloc.add(const PassengerInfoStarted(invalidArgs));
      await expectLater(
        bloc.stream,
        emits(
          predicate<PassengerInfoState>(
            (s) =>
                s.status == PassengerInfoStatus.failure &&
                s.fatalFailure?.code == 'invalid_passenger_info_args',
          ),
        ),
      );
    });

    test('restores guest booking draft preserving breakdown, seats, and hold expiry without resetting TTL', () async {
      final restoredDraft = BookingDraftEntity(
        journeyType: BookingJourneyType.direct,
        leg1TripId: 'trip_1',
        passengerBreakdown: const PassengerBreakdown(adults: 2, infants: 1),
        leg1SelectedSeatIds: const <String>['s1', 's2'],
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Guest One',
            mobile: '01712345678',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Guest Two',
            mobile: '01712345678',
          ),
        ],
        cachedHoldExpiry: holdExpiry,
        ownerContext: const BookingDraftOwnerContext.guest('guest_uuid_1'),
        updatedAt: DateTime.utc(2026, 12, 15, 10, 0),
      );
      when(() => restoreDraft()).thenAnswer(
        (_) async => Right<Failure, BookingDraftRestoreResult>(
          BookingDraftRestoreResult(
            status: BookingDraftRestoreStatus.restoredWithActiveHolds,
            draft: restoredDraft,
            authoritativeHoldExpiry: holdExpiry,
          ),
        ),
      );

      final bloc = createBloc();
      addTearDown(bloc.close);

      const restoreArgs = PassengerInfoArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 2, infants: 1),
        restoreFromDraft: true,
      );
      bloc.add(const PassengerInfoStarted(restoreArgs));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>(
            (s) => s.status == PassengerInfoStatus.loaded && s.draftRestored,
          ),
        ),
      );

      expect(bloc.state.slots[0].fullName, 'Guest One');
      expect(bloc.state.slots[1].fullName, 'Guest Two');
      expect(bloc.state.activeHoldExpiry, holdExpiry);
      expect(bloc.state.remainingHoldSeconds, 180);
      expect(bloc.state.leg1SelectedSeatIds, const <String>['s1', 's2']);
    });
  });

  group('Authenticated & Guest Flows + Persistence', () {
    test('selects distinct saved passengers, persists savedPassengerId, rejects duplicate/unowned/slot-1 selection', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: true,
        ),
      );
      when(() => holdOwnerProvider.resolveOwnerForRead()).thenReturn(
        const SeatHoldOwner.authenticated('user_rahim'),
      );
      when(() => getUserById('user_rahim')).thenAnswer(
        (_) async => Right<Failure, UserEntity>(rahimUser),
      );
      when(() => getSavedPassengers()).thenAnswer(
        (_) async => Right<Failure, List<SavedPassengerEntity>>(
          <SavedPassengerEntity>[sp1, sp2, spUnowned],
        ),
      );

      final bloc = createBloc();
      addTearDown(bloc.close);

      const args = PassengerInfoArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 3),
        leg1SelectedSeatIds: <String>['s1', 's2', 's3'],
      );
      bloc.add(const PassengerInfoStarted(args));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );

      // Unowned record filtered out of availableSavedPassengers.
      expect(bloc.state.availableSavedPassengers, <SavedPassengerEntity>[sp1, sp2]);

      // Reject selecting Saved Passenger on Passenger 1 (must stay read-only).
      bloc.add(
        const PassengerInfoSavedPassengerSelected(
          passengerGroupIndex: 1,
          savedPassengerId: 'sp_1',
        ),
      );
      await pumpEventQueue();
      expect(
        bloc.state.slotErrors[1]?.code,
        'passenger_1_saved_id_not_allowed',
      );
      expect(bloc.state.slots[0].savedPassengerId, isNull);

      // Reject unknown/unowned IDs.
      bloc.add(
        const PassengerInfoSavedPassengerSelected(
          passengerGroupIndex: 2,
          savedPassengerId: 'sp_other',
        ),
      );
      await pumpEventQueue();
      expect(
        bloc.state.slotErrors[2]?.code,
        'invalid_saved_passenger_reference',
      );

      // Select sp_1 on slot 2 -> succeeds & persists draft.
      bloc.add(
        const PassengerInfoSavedPassengerSelected(
          passengerGroupIndex: 2,
          savedPassengerId: 'sp_1',
        ),
      );
      await pumpEventQueue();
      expect(bloc.state.slots[1].savedPassengerId, 'sp_1');
      expect(bloc.state.slots[1].fullName, 'Sadia Akter');

      // Duplicate sp_1 on slot 3 -> rejected cleanly.
      bloc.add(
        const PassengerInfoSavedPassengerSelected(
          passengerGroupIndex: 3,
          savedPassengerId: 'sp_1',
        ),
      );
      await pumpEventQueue();
      expect(bloc.state.slotErrors[3]?.code, 'duplicate_saved_passenger');

      // Select sp_2 on slot 3 and submit -> validated!
      bloc.add(
        const PassengerInfoSavedPassengerSelected(
          passengerGroupIndex: 3,
          savedPassengerId: 'sp_2',
        ),
      );
      await pumpEventQueue();

      bloc.add(const PassengerInfoContinueRequested());
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.isValidated),
        ),
      );

      expect(bloc.state.validatedPassengers, hasLength(3));
      expect(bloc.state.validatedPassengers[1].savedPassengerId, 'sp_1');
      expect(bloc.state.validatedPassengers[2].savedPassengerId, 'sp_2');

      final savedCalls = verify(() => saveDraft(captureAny())).captured;
      final latestDraft = savedCalls.last as BookingDraftEntity;
      expect(latestDraft.cachedHoldExpiry, holdExpiry);
      expect(latestDraft.passengers[1].savedPassengerId, 'sp_1');
      expect(latestDraft.passengers[2].savedPassengerId, 'sp_2');
    });

    test('guest manual edits allow shared canonical mobile & optional email, persist without resetting expiry, ignore saved passenger selection', () async {
      final bloc = createBloc();
      addTearDown(bloc.close);

      const args = PassengerInfoArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 1, children: 1),
        leg1SelectedSeatIds: <String>['s1', 's2'],
      );
      bloc.add(const PassengerInfoStarted(args));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );

      // Saved passenger event ignored for guests.
      bloc.add(
        const PassengerInfoSavedPassengerSelected(
          passengerGroupIndex: 2,
          savedPassengerId: 'sp_1',
        ),
      );
      await pumpEventQueue();
      expect(bloc.state.slots[1].savedPassengerId, isNull);

      bloc.add(
        const PassengerInfoGuestFieldChanged(
          passengerGroupIndex: 1,
          fullName: 'Tariq Hasan',
          mobile: '+8801712345678',
          email: '',
        ),
      );
      bloc.add(
        const PassengerInfoGuestFieldChanged(
          passengerGroupIndex: 2,
          fullName: 'Child Hasan',
          mobile: '8801712345678',
        ),
      );
      await pumpEventQueue();

      // Advance clock 30s without resetting authoritative holdExpiry.
      clock.currentUtcMs += 30000;
      bloc.add(const PassengerInfoContinueRequested());
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.isValidated),
        ),
      );

      expect(bloc.state.validatedPassengers[0].mobile, '01712345678');
      expect(bloc.state.validatedPassengers[0].email, isNull);
      expect(bloc.state.validatedPassengers[1].mobile, '01712345678');
      expect(bloc.state.validatedPassengers[1].savedPassengerId, isNull);
      expect(bloc.state.activeHoldExpiry, holdExpiry);
    });
  });

  group('Session Transitions & Hold Expiry', () {
    test('auth-to-guest transition wipes Passenger 1 PII, strips savedPassengerIds, clears seats, requires fresh seat selection', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: true,
        ),
      );
      when(() => holdOwnerProvider.resolveOwnerForRead()).thenReturn(
        const SeatHoldOwner.authenticated('user_rahim'),
      );
      when(() => getUserById('user_rahim')).thenAnswer(
        (_) async => Right<Failure, UserEntity>(rahimUser),
      );
      when(() => getSavedPassengers()).thenAnswer(
        (_) async => Right<Failure, List<SavedPassengerEntity>>(<SavedPassengerEntity>[sp1]),
      );
      when(
        () => authToGuestTransition(
          draft: any(named: 'draft'),
          previousAuthenticatedUserId: 'user_rahim',
        ),
      ).thenAnswer((Invocation inv) async {
        final d = inv.namedArguments[#draft] as BookingDraftEntity;
        return Right<Failure, AuthToGuestTransitionResult>(
          AuthToGuestTransitionResult(
            draft: d.clearedSeatSelection(
              updatedAt: DateTime.utc(2026, 12, 15, 10, 1),
              ownerContext: () => const BookingDraftOwnerContext.guest('guest_new'),
              stripSavedPassengerIds: true,
            ),
            guestOwner: const SeatHoldOwner.guest('guest_new'),
            releasedAuthenticatedHolds: true,
          ),
        );
      });

      final bloc = createBloc();
      addTearDown(bloc.close);

      const args = PassengerInfoArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 2),
        leg1SelectedSeatIds: <String>['s1', 's2'],
      );
      bloc.add(const PassengerInfoStarted(args));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );

      bloc.add(
        const PassengerInfoSavedPassengerSelected(
          passengerGroupIndex: 2,
          savedPassengerId: 'sp_1',
        ),
      );
      await pumpEventQueue();

      // Simulate logout / expiry mid-checkout.
      when(() => sessionBloc.state).thenReturn(const SessionState.guest());
      sessionController.add(const SessionState.guest());

      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>(
            (s) => s.status == PassengerInfoStatus.requiresSeatSelection,
          ),
        ),
      );

      final s = bloc.state;
      expect(s.isAuthenticated, isFalse);
      expect(s.authenticatedUser, isNull);
      expect(s.availableSavedPassengers, isEmpty);
      expect(s.slots[0].fullName, isEmpty);
      expect(s.slots[0].mobile, isEmpty);
      expect(s.slots[0].isReadOnly, isFalse);
      expect(s.slots[1].savedPassengerId, isNull);
      expect(s.leg1SelectedSeatIds, isEmpty);
      expect(s.activeHoldExpiry, isNull);
      expect(s.remainingHoldSeconds, 0);
      verify(
        () => authToGuestTransition(
          draft: any(named: 'draft'),
          previousAuthenticatedUserId: 'user_rahim',
        ),
      ).called(1);
    });

    test('blocks checkout validation when SQLite holds expired while preserving entered passenger inputs', () async {
      final bloc = createBloc();
      addTearDown(bloc.close);

      const args = PassengerInfoArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 1),
        leg1SelectedSeatIds: <String>['s1'],
      );
      bloc.add(const PassengerInfoStarted(args));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );

      bloc.add(
        const PassengerInfoGuestFieldChanged(
          passengerGroupIndex: 1,
          fullName: 'Guest Traveler',
          mobile: '01712345678',
        ),
      );
      await pumpEventQueue();

      // Simulate lazy SQLite expiry upon Continue.
      when(
        () => verifySeatHolds(seatsByTrip: any(named: 'seatsByTrip')),
      ).thenAnswer(
        (_) async => const Left<Failure, DateTime>(
          Failure(type: FailureType.holdExpired, code: 'hold_expired'),
        ),
      );

      bloc.add(const PassengerInfoContinueRequested());
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>(
            (s) => s.status == PassengerInfoStatus.holdExpired,
          ),
        ),
      );

      expect(bloc.state.isValidated, isFalse);
      expect(bloc.state.slots[0].fullName, 'Guest Traveler');
      expect(bloc.state.activeHoldExpiry, isNull);
      expect(bloc.state.bannerFailure?.type, FailureType.holdExpired);
    });
  });

  group('Step 2.2 — Saved Passenger Snapshot Integrity', () {
    test('authenticated draft restoration preserves pre-edit draft snapshot when owned Saved Passenger changed afterward and allows Continue', () async {
      final editedSp1 = SavedPassengerEntity(
        id: 'sp_1',
        userId: 'user_rahim',
        fullName: 'Sadia Rahman',
        displayName: 'Sadia Edited',
        mobile: '01899999999',
        email: 'edited@example.com',
        relationshipLabel: 'spouse',
        createdAt: userCreated,
        updatedAt: userCreated,
      );

      final restoredDraft = BookingDraftEntity(
        journeyType: BookingJourneyType.direct,
        leg1TripId: 'trip_1',
        passengerBreakdown: const PassengerBreakdown(adults: 2),
        leg1SelectedSeatIds: const <String>['s1', 's2'],
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Tampered Auth P1 Should Be Ignored',
            mobile: '01700000000',
          ),
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Sadia Akter',
            mobile: '01811111111',
            email: 'old.sadia@example.com',
            savedPassengerId: 'sp_1',
          ),
        ],
        cachedHoldExpiry: holdExpiry,
        ownerContext: const BookingDraftOwnerContext.authenticated('user_rahim'),
        updatedAt: DateTime.utc(2026, 12, 15, 10, 0),
      );

      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: true,
        ),
      );
      when(() => holdOwnerProvider.resolveOwnerForRead()).thenReturn(
        const SeatHoldOwner.authenticated('user_rahim'),
      );
      when(() => getUserById('user_rahim')).thenAnswer(
        (_) async => Right<Failure, UserEntity>(rahimUser),
      );
      when(() => getSavedPassengers()).thenAnswer(
        (_) async => Right<Failure, List<SavedPassengerEntity>>(
          <SavedPassengerEntity>[editedSp1],
        ),
      );
      when(() => restoreDraft()).thenAnswer(
        (_) async => Right<Failure, BookingDraftRestoreResult>(
          BookingDraftRestoreResult(
            status: BookingDraftRestoreStatus.restoredWithActiveHolds,
            draft: restoredDraft,
            authoritativeHoldExpiry: holdExpiry,
          ),
        ),
      );

      final bloc = createBloc();
      addTearDown(bloc.close);

      const args = PassengerInfoArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 2),
        restoreFromDraft: true,
      );
      bloc.add(const PassengerInfoStarted(args));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );

      // Passenger 1 always stays sourced from UserEntity, read-only.
      expect(bloc.state.slots[0].fullName, 'Rahim Ahmed');
      expect(bloc.state.slots[0].mobile, '01711000001');
      expect(bloc.state.slots[0].isReadOnly, isTrue);
      expect(bloc.state.slots[0].savedPassengerId, isNull);

      // Passenger 2 preserves the draft's original snapshot rather than editedSp1.
      expect(bloc.state.slots[1].savedPassengerId, 'sp_1');
      expect(bloc.state.slots[1].fullName, 'Sadia Akter');
      expect(bloc.state.slots[1].mobile, '01811111111');
      expect(bloc.state.slots[1].email, 'old.sadia@example.com');
      expect(bloc.state.slots[1].isDraftSnapshot, isTrue);

      bloc.add(const PassengerInfoContinueRequested());
      await expectLater(
        bloc.stream,
        emitsThrough(predicate<PassengerInfoState>((s) => s.isValidated)),
      );
      expect(bloc.state.validatedPassengers[1].fullName, 'Sadia Akter');
      expect(bloc.state.validatedPassengers[1].mobile, '01811111111');
      expect(bloc.state.validatedPassengers[1].savedPassengerId, 'sp_1');
    });

    test('Saved Passenger reload preserves existing checkout snapshot when edited and clears deleted references safely', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: true,
        ),
      );
      when(() => holdOwnerProvider.resolveOwnerForRead()).thenReturn(
        const SeatHoldOwner.authenticated('user_rahim'),
      );
      when(() => getUserById('user_rahim')).thenAnswer(
        (_) async => Right<Failure, UserEntity>(rahimUser),
      );
      when(() => getSavedPassengers()).thenAnswer(
        (_) async => Right<Failure, List<SavedPassengerEntity>>(
          <SavedPassengerEntity>[sp1, sp2],
        ),
      );

      final bloc = createBloc();
      addTearDown(bloc.close);

      const args = PassengerInfoArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 3),
        leg1SelectedSeatIds: <String>['s1', 's2', 's3'],
      );
      bloc.add(const PassengerInfoStarted(args));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );

      // Select sp_1 on slot 2 and sp_2 on slot 3 -> captures current profile values.
      bloc.add(
        const PassengerInfoSavedPassengerSelected(
          passengerGroupIndex: 2,
          savedPassengerId: 'sp_1',
        ),
      );
      bloc.add(
        const PassengerInfoSavedPassengerSelected(
          passengerGroupIndex: 3,
          savedPassengerId: 'sp_2',
        ),
      );
      await pumpEventQueue();
      expect(bloc.state.slots[1].fullName, 'Sadia Akter');
      expect(bloc.state.slots[2].fullName, 'Tanvir Hasan');

      // Now sp_1 is edited and sp_2 is deleted before reload.
      final editedSp1 = SavedPassengerEntity(
        id: 'sp_1',
        userId: 'user_rahim',
        fullName: 'Sadia Edited',
        displayName: 'Sadia',
        mobile: '01888888888',
        createdAt: userCreated,
        updatedAt: userCreated,
      );
      when(() => getSavedPassengers()).thenAnswer(
        (_) async => Right<Failure, List<SavedPassengerEntity>>(
          <SavedPassengerEntity>[editedSp1],
        ),
      );

      bloc.add(const PassengerInfoSavedPassengersReloadRequested());
      await pumpEventQueue();

      // Passenger 1 untouched.
      expect(bloc.state.slots[0].fullName, 'Rahim Ahmed');
      // Slot 2 snapshot kept intact despite editedSp1.
      expect(bloc.state.slots[1].savedPassengerId, 'sp_1');
      expect(bloc.state.slots[1].fullName, 'Sadia Akter');
      expect(bloc.state.slots[1].mobile, '01811111111');
      // Deleted sp_2 safely cleared.
      expect(bloc.state.slots[2].savedPassengerId, isNull);
      expect(bloc.state.slots[2].fullName, isEmpty);
      expect(bloc.state.slots[2].mobile, isEmpty);

      // Continue rejects cleared slot 3 with saved_passenger_required.
      bloc.add(const PassengerInfoContinueRequested());
      await pumpEventQueue();
      expect(bloc.state.isValidated, isFalse);
      expect(bloc.state.slotErrors[3]?.code, 'saved_passenger_required');
    });

    test('restoredWithoutHolds filters unowned saved passengers from availableSavedPassengers and clears stale deleted/unowned slots', () async {
      final staleDraft = BookingDraftEntity(
        journeyType: BookingJourneyType.direct,
        leg1TripId: 'trip_1',
        passengerBreakdown: const PassengerBreakdown(adults: 2),
        passengers: const <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 2,
            fullName: 'Karim Relative',
            mobile: '01611111111',
            savedPassengerId: 'sp_other',
          ),
        ],
        ownerContext: const BookingDraftOwnerContext.authenticated('user_rahim'),
        updatedAt: DateTime.utc(2026, 12, 15, 10, 0),
      );

      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: true,
        ),
      );
      when(() => getUserById('user_rahim')).thenAnswer(
        (_) async => Right<Failure, UserEntity>(rahimUser),
      );
      when(() => getSavedPassengers()).thenAnswer(
        (_) async => Right<Failure, List<SavedPassengerEntity>>(
          <SavedPassengerEntity>[sp1, spUnowned],
        ),
      );
      when(() => restoreDraft()).thenAnswer(
        (_) async => Right<Failure, BookingDraftRestoreResult>(
          BookingDraftRestoreResult(
            status: BookingDraftRestoreStatus.restoredWithoutHolds,
            draft: staleDraft,
            holdValidationFailure: const Failure(
              type: FailureType.holdExpired,
              code: 'hold_expired',
            ),
          ),
        ),
      );

      final bloc = createBloc();
      addTearDown(bloc.close);

      bloc.add(
        const PassengerInfoStarted(
          PassengerInfoArgs(
            isConnecting: false,
            leg1TripId: 'trip_1',
            passengerBreakdown: PassengerBreakdown(adults: 2),
            restoreFromDraft: true,
          ),
        ),
      );
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>(
            (s) => s.status == PassengerInfoStatus.holdExpired,
          ),
        ),
      );

      expect(bloc.state.availableSavedPassengers, <SavedPassengerEntity>[sp1]);
      expect(bloc.state.slots[1].savedPassengerId, isNull);
      expect(bloc.state.slots[1].fullName, isEmpty);
    });
  });

  group('Step 2.2 — Connecting Journey Persistence & Mapping', () {
    test('connecting journey draft restore, Saved Passenger selection, and Continue preserve slot order and distinct leg seats', () async {
      final restoredConnDraft = BookingDraftEntity(
        journeyType: BookingJourneyType.connecting,
        leg1TripId: 'trip_1',
        leg2TripId: 'trip_2',
        passengerBreakdown: const PassengerBreakdown(adults: 2, infants: 1),
        leg1SelectedSeatIds: const <String>['s1', 's2'],
        leg2SelectedSeatIds: const <String>['s2', 's3'],
        passengers: const <BookingDraftPassengerEntity>[],
        cachedHoldExpiry: holdExpiry,
        ownerContext: const BookingDraftOwnerContext.authenticated('user_rahim'),
        updatedAt: DateTime.utc(2026, 12, 15, 10, 0),
      );

      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: true,
        ),
      );
      when(() => holdOwnerProvider.resolveOwnerForRead()).thenReturn(
        const SeatHoldOwner.authenticated('user_rahim'),
      );
      when(() => getUserById('user_rahim')).thenAnswer(
        (_) async => Right<Failure, UserEntity>(rahimUser),
      );
      when(() => getSavedPassengers()).thenAnswer(
        (_) async => Right<Failure, List<SavedPassengerEntity>>(
          <SavedPassengerEntity>[sp1, sp2],
        ),
      );
      when(() => restoreDraft()).thenAnswer(
        (_) async => Right<Failure, BookingDraftRestoreResult>(
          BookingDraftRestoreResult(
            status: BookingDraftRestoreStatus.restoredWithActiveHolds,
            draft: restoredConnDraft,
            authoritativeHoldExpiry: holdExpiry,
          ),
        ),
      );

      final bloc = createBloc();
      addTearDown(bloc.close);

      bloc.add(
        const PassengerInfoStarted(
          PassengerInfoArgs(
            isConnecting: true,
            leg1TripId: 'trip_1',
            leg2TripId: 'trip_2',
            passengerBreakdown: PassengerBreakdown(adults: 2, infants: 1),
            restoreFromDraft: true,
          ),
        ),
      );
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );

      expect(bloc.state.slots[0].leg1SeatId, 's1');
      expect(bloc.state.slots[0].leg1SeatNumber, 'A1');
      expect(bloc.state.slots[0].leg2SeatId, 's2');
      expect(bloc.state.slots[0].leg2SeatNumber, 'A2');
      expect(bloc.state.slots[1].leg1SeatId, 's2');
      expect(bloc.state.slots[1].leg1SeatNumber, 'A2');
      expect(bloc.state.slots[1].leg2SeatId, 's3');
      expect(bloc.state.slots[1].leg2SeatNumber, 'B1');

      bloc.add(
        const PassengerInfoSavedPassengerSelected(
          passengerGroupIndex: 2,
          savedPassengerId: 'sp_2',
        ),
      );
      await pumpEventQueue();

      // Seat mapping unchanged after Saved Passenger selection.
      expect(bloc.state.slots[1].fullName, 'Tanvir Hasan');
      expect(bloc.state.slots[1].leg1SeatId, 's2');
      expect(bloc.state.slots[1].leg1SeatNumber, 'A2');
      expect(bloc.state.slots[1].leg2SeatId, 's3');
      expect(bloc.state.slots[1].leg2SeatNumber, 'B1');

      bloc.add(const PassengerInfoContinueRequested());
      await expectLater(
        bloc.stream,
        emitsThrough(predicate<PassengerInfoState>((s) => s.isValidated)),
      );

      final captured = verify(() => saveDraft(captureAny())).captured;
      final latestDraft = captured.last as BookingDraftEntity;
      expect(latestDraft.isConnecting, isTrue);
      expect(latestDraft.leg1SelectedSeatIds, const <String>['s1', 's2']);
      expect(latestDraft.leg2SelectedSeatIds, const <String>['s2', 's3']);
      expect(latestDraft.passengers[1].savedPassengerId, 'sp_2');
    });
  });

  group('Step 2.2 — Countdown & Hold Refresh Lifecycle', () {
    test('PassengerInfoHoldTicked updates remaining time from clock and emits holdExpired when clock passes expiry', () async {
      final bloc = createBloc();
      addTearDown(bloc.close);

      bloc.add(
        const PassengerInfoStarted(
          PassengerInfoArgs(
            isConnecting: false,
            leg1TripId: 'trip_1',
            passengerBreakdown: PassengerBreakdown(adults: 1),
            leg1SelectedSeatIds: <String>['s1'],
          ),
        ),
      );
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );
      expect(bloc.state.remainingHoldSeconds, 180);

      clock.currentUtcMs += 45000;
      bloc.add(const PassengerInfoHoldTicked());
      await pumpEventQueue();
      expect(bloc.state.status, PassengerInfoStatus.loaded);
      expect(bloc.state.remainingHoldSeconds, 135);
      expect(bloc.state.activeHoldExpiry, holdExpiry);

      // Clock crosses holdExpiry.
      clock.currentUtcMs = holdExpiry.millisecondsSinceEpoch;
      bloc.add(const PassengerInfoHoldTicked());
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>(
            (s) => s.status == PassengerInfoStatus.holdExpired,
          ),
        ),
      );
      expect(bloc.state.remainingHoldSeconds, 0);
      expect(bloc.state.activeHoldExpiry, isNull);
    });

    test('PassengerInfoHoldRefreshRequested recomputes remaining time, revalidates SQLite without resetting valid expiry, and detects SQLite expiry', () async {
      final bloc = createBloc();
      addTearDown(bloc.close);

      bloc.add(
        const PassengerInfoStarted(
          PassengerInfoArgs(
            isConnecting: false,
            leg1TripId: 'trip_1',
            passengerBreakdown: PassengerBreakdown(adults: 1),
            leg1SelectedSeatIds: <String>['s1'],
          ),
        ),
      );
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>((s) => s.status == PassengerInfoStatus.loaded),
        ),
      );

      bloc.add(
        const PassengerInfoGuestFieldChanged(
          passengerGroupIndex: 1,
          fullName: 'Resume Traveler',
          mobile: '01712345678',
        ),
      );
      await pumpEventQueue();

      // Clear initial verify count so we assert resume refresh invokes it directly.
      clearInteractions(verifySeatHolds);
      when(
        () => verifySeatHolds(seatsByTrip: any(named: 'seatsByTrip')),
      ).thenAnswer((_) async => Right<Failure, DateTime>(holdExpiry));

      // Simulate 60s elapsed in background while holds remain valid in SQLite.
      clock.currentUtcMs += 60000;
      bloc.add(const PassengerInfoHoldRefreshRequested());
      await pumpEventQueue();

      verify(
        () => verifySeatHolds(
          seatsByTrip: const <String, List<String>>{'trip_1': <String>['s1']},
        ),
      ).called(1);
      expect(bloc.state.status, PassengerInfoStatus.loaded);
      expect(bloc.state.remainingHoldSeconds, 120);
      expect(bloc.state.activeHoldExpiry, holdExpiry);

      // Simulate SQLite hold expiring/revoked in background before clock catches up.
      when(
        () => verifySeatHolds(seatsByTrip: any(named: 'seatsByTrip')),
      ).thenAnswer(
        (_) async => const Left<Failure, DateTime>(
          Failure(type: FailureType.holdExpired, code: 'hold_expired'),
        ),
      );
      bloc.add(const PassengerInfoHoldRefreshRequested());
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>(
            (s) => s.status == PassengerInfoStatus.holdExpired,
          ),
        ),
      );

      expect(bloc.state.remainingHoldSeconds, 0);
      expect(bloc.state.activeHoldExpiry, isNull);
      expect(bloc.state.slots[0].fullName, 'Resume Traveler');

      // Continue remains blocked after holdExpired.
      bloc.add(const PassengerInfoContinueRequested());
      await pumpEventQueue();
      expect(bloc.state.isValidated, isFalse);
      expect(bloc.state.status, PassengerInfoStatus.holdExpired);
    });

    test('repeated initialization cancels prior periodic timer and close stops timer without late event dispatch', () async {
      final createdTimers = <_FakePeriodicTimer>[];

      await runZoned<Future<void>>(
        () async {
          final bloc = createBloc();
          final emittedStates = <PassengerInfoState>[];
          final sub = bloc.stream.listen(emittedStates.add);
          addTearDown(sub.cancel);

          const args = PassengerInfoArgs(
            isConnecting: false,
            leg1TripId: 'trip_1',
            passengerBreakdown: PassengerBreakdown(adults: 1),
            leg1SelectedSeatIds: <String>['s1'],
          );

          // First initialization creates Timer #1.
          bloc.add(const PassengerInfoStarted(args));
          await expectLater(
            bloc.stream,
            emitsThrough(
              predicate<PassengerInfoState>(
                (s) => s.status == PassengerInfoStatus.loaded,
              ),
            ),
          );
          expect(createdTimers, hasLength(1));
          expect(createdTimers[0].isActive, isTrue);

          // Reinitialization cancels Timer #1 and starts Timer #2.
          bloc.add(const PassengerInfoStarted(args));
          await expectLater(
            bloc.stream,
            emitsThrough(
              predicate<PassengerInfoState>(
                (s) => s.status == PassengerInfoStatus.loaded,
              ),
            ),
          );
          expect(createdTimers, hasLength(2));
          expect(createdTimers[0].isActive, isFalse);
          expect(createdTimers[1].isActive, isTrue);
          expect(createdTimers.where((t) => t.isActive), hasLength(1));

          // Deterministic tick through the active timer updates countdown by 1s.
          emittedStates.clear();
          clock.currentUtcMs += 1000;
          createdTimers[1].fire();
          await pumpEventQueue();
          expect(bloc.state.remainingHoldSeconds, 179);
          expect(
            emittedStates.where((s) => s.remainingHoldSeconds == 179),
            hasLength(1),
          );

          // Closing cancels active timer and ignores any late callback without StateError.
          await bloc.close();
          expect(createdTimers.where((t) => t.isActive), isEmpty);
          emittedStates.clear();
          clock.currentUtcMs += 300000;
          createdTimers[1].fire();
          await pumpEventQueue();
          expect(emittedStates, isEmpty);
        },
        zoneSpecification: ZoneSpecification(
          createPeriodicTimer:
              (Zone self, ZoneDelegate parent, Zone zone, Duration period, void Function(Timer) callback) {
                final timer = _FakePeriodicTimer(period, callback);
                createdTimers.add(timer);
                return timer;
              },
        ),
      );
    });

    test('PassengerInfoContinueRequested preserves destination (payment default vs optional review) while keeping validation mandatory', () async {
      final bloc = createBloc();
      addTearDown(bloc.close);

      const args = PassengerInfoArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 1),
        leg1SelectedSeatIds: <String>['s1'],
      );
      bloc.add(const PassengerInfoStarted(args));
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>(
            (s) => s.status == PassengerInfoStatus.loaded,
          ),
        ),
      );

      // Missing mandatory guest fields blocks both payment and review destinations.
      bloc.add(
        const PassengerInfoContinueRequested(
          destination: PassengerInfoNextDestination.review,
        ),
      );
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>(
            (s) => !s.isSubmitting && s.slotErrors.isNotEmpty,
          ),
        ),
      );
      expect(bloc.state.status, PassengerInfoStatus.loaded);

      // Fill mandatory fields -> review destination emitted cleanly.
      bloc.add(
        const PassengerInfoGuestFieldChanged(
          passengerGroupIndex: 1,
          fullName: 'Arif Hasan',
          mobile: '01755555555',
        ),
      );
      bloc.add(
        const PassengerInfoContinueRequested(
          destination: PassengerInfoNextDestination.review,
        ),
      );
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>(
            (s) => s.status == PassengerInfoStatus.validated,
          ),
        ),
      );
      expect(bloc.state.validatedDestination, PassengerInfoNextDestination.review);

      // Default continue destination is Demo Payment.
      bloc.add(const PassengerInfoContinueRequested());
      await expectLater(
        bloc.stream,
        emitsThrough(
          predicate<PassengerInfoState>(
            (s) =>
                s.status == PassengerInfoStatus.validated &&
                s.validatedDestination == PassengerInfoNextDestination.payment,
          ),
        ),
      );
    });
  });
}
