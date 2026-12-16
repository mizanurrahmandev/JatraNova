import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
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
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_state.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _MockGetTripDetailsUsecase extends Mock
    implements IGetTripDetailsUsecase {}

class _MockGetConnectionDetailsUsecase extends Mock
    implements IGetConnectionDetailsUsecase {}

class _MockGetTripSeatMapUsecase extends Mock
    implements IGetTripSeatMapUsecase {}

class _MockVerifySeatHoldsUsecase extends Mock
    implements IVerifySeatHoldsUsecase {}

class _MockBookingDraftRepository extends Mock
    implements IBookingDraftRepository {}

class _MockSaveBookingDraftUsecase extends Mock
    implements ISaveBookingDraftUsecase {}

class _MockAuthToGuestTransitionUsecase extends Mock
    implements IHandleBookingAuthToGuestTransitionUsecase {}

class _FakeClock implements IBookingClock {
  _FakeClock(this.currentUtcMs);

  int currentUtcMs;

  @override
  int nowUtcMs() => currentUtcMs;
}

class _FakeBookingDraftEntity extends Fake implements BookingDraftEntity {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeBookingDraftEntity());
  });

  late _MockSessionBloc sessionBloc;
  late StreamController<SessionState> sessionController;
  late _MockGetTripDetailsUsecase getTripDetailsUsecase;
  late _MockGetConnectionDetailsUsecase getConnectionDetailsUsecase;
  late _MockGetTripSeatMapUsecase getTripSeatMapUsecase;
  late _MockVerifySeatHoldsUsecase verifySeatHoldsUsecase;
  late _MockBookingDraftRepository bookingDraftRepository;
  late _MockSaveBookingDraftUsecase saveBookingDraftUsecase;
  late _MockAuthToGuestTransitionUsecase authToGuestTransitionUsecase;
  late _FakeClock clock;

  const baseUtcMs = 1766000000000;
  final activeExpiry = DateTime.fromMillisecondsSinceEpoch(
    baseUtcMs + 240000,
    isUtc: true,
  );

  const policy = CancellationPolicyEntity(
    gte24HoursPercent: 100,
    gte6HoursPercent: 50,
    lt6HoursPercent: 0,
  );
  const op = TripOperatorEntity(
    id: 'op_1',
    name: 'Demo Express',
    isVerified: true,
    allowsExchange: true,
    exchangeCutoffMinutes: 120,
    cancellationPolicy: policy,
  );

  final leg1Trip = TripDetailsEntity(
    tripId: 'trip_1',
    routeId: 'r_1',
    operator: op,
    busName: 'Morning Express',
    busType: 'non_ac',
    origin: const TripStopPointEntity(
      stopId: 'stop_dac',
      cityCode: 'DAC',
      cityName: 'Dhaka',
      terminalPoint: 'Gabtoli',
    ),
    destination: const TripStopPointEntity(
      stopId: 'stop_rnp',
      cityCode: 'RNP',
      cityName: 'Rangpur',
      terminalPoint: 'Kamarpukur',
    ),
    departureAt: DateTime.utc(2026, 12, 21, 7, 0),
    arrivalAt: DateTime.utc(2026, 12, 21, 13, 0),
    facilities: const <String>[],
    fareMinor: 70000,
    totalSeats: 16,
    availableSeats: 12,
  );

  final leg2Trip = TripDetailsEntity(
    tripId: 'trip_2',
    routeId: 'r_2',
    operator: op,
    busName: 'North Shuttle',
    busType: 'non_ac',
    origin: const TripStopPointEntity(
      stopId: 'stop_rnp',
      cityCode: 'RNP',
      cityName: 'Rangpur',
      terminalPoint: 'Kamarpukur',
    ),
    destination: const TripStopPointEntity(
      stopId: 'stop_bgr',
      cityCode: 'BGR',
      cityName: 'Bogura',
      terminalPoint: 'Satmatha',
    ),
    departureAt: DateTime.utc(2026, 12, 21, 14, 0),
    arrivalAt: DateTime.utc(2026, 12, 21, 16, 30),
    facilities: const <String>[],
    fareMinor: 45000,
    totalSeats: 16,
    availableSeats: 10,
  );

  final connection = ConnectionDetailsEntity(
    operator: op,
    leg1: leg1Trip,
    leg2: leg2Trip,
    hubStopId: 'stop_rnp',
    hubStopName: 'Rangpur Hub',
    transferInstructions: 'Change bus',
    minBufferMinutes: 30,
    maxBufferMinutes: 240,
    bufferMinutes: 60,
    totalFareMinor: 115000,
    minAvailableSeats: 10,
  );

  final leg1SeatMap = TripSeatMapEntity(
    tripId: 'trip_1',
    seats: const <TripSeatEntity>[
      TripSeatEntity(
        id: 'leg1_s1',
        tripId: 'trip_1',
        seatNumber: 'A1',
        status: SeatAvailabilityStatus.heldBySelf,
      ),
      TripSeatEntity(
        id: 'leg1_s2',
        tripId: 'trip_1',
        seatNumber: 'B1',
        status: SeatAvailabilityStatus.heldBySelf,
      ),
    ],
  );

  final leg2SeatMap = TripSeatMapEntity(
    tripId: 'trip_2',
    seats: const <TripSeatEntity>[
      TripSeatEntity(
        id: 'leg2_s1',
        tripId: 'trip_2',
        seatNumber: 'C2',
        status: SeatAvailabilityStatus.heldBySelf,
      ),
      TripSeatEntity(
        id: 'leg2_s2',
        tripId: 'trip_2',
        seatNumber: 'D2',
        status: SeatAvailabilityStatus.heldBySelf,
      ),
    ],
  );

  const directArgs = BookingReviewArgs(
    isConnecting: false,
    leg1TripId: 'trip_1',
    passengerBreakdown: PassengerBreakdown(adults: 1, children: 1, infants: 1),
    leg1SelectedSeatIds: <String>['leg1_s1', 'leg1_s2'],
    passengers: <BookingDraftPassengerEntity>[
      BookingDraftPassengerEntity(
        passengerGroupIndex: 1,
        fullName: 'Rahim Snapshot',
        mobile: '01711111111',
      ),
      BookingDraftPassengerEntity(
        passengerGroupIndex: 2,
        fullName: 'Edited Profile Frozen Snapshot',
        mobile: '01811111111',
        savedPassengerId: 'sp_1',
      ),
    ],
    isAuthenticatedCheckout: true,
  );

  const connectingArgs = BookingReviewArgs(
    isConnecting: true,
    leg1TripId: 'trip_1',
    leg2TripId: 'trip_2',
    passengerBreakdown: PassengerBreakdown(adults: 2, children: 0, infants: 2),
    leg1SelectedSeatIds: <String>['leg1_s1', 'leg1_s2'],
    leg2SelectedSeatIds: <String>['leg2_s1', 'leg2_s2'],
    passengers: <BookingDraftPassengerEntity>[
      BookingDraftPassengerEntity(
        passengerGroupIndex: 1,
        fullName: 'Guest One',
        mobile: '01722222222',
      ),
      BookingDraftPassengerEntity(
        passengerGroupIndex: 2,
        fullName: 'Guest Two',
        mobile: '01722222222',
      ),
    ],
    isAuthenticatedCheckout: false,
  );

  BookingReviewBloc buildBloc() => BookingReviewBloc(
    sessionBloc,
    getTripDetailsUsecase,
    getConnectionDetailsUsecase,
    getTripSeatMapUsecase,
    verifySeatHoldsUsecase,
    bookingDraftRepository,
    saveBookingDraftUsecase,
    authToGuestTransitionUsecase,
    clock,
  );

  setUp(() {
    sessionController = StreamController<SessionState>.broadcast();
    sessionBloc = _MockSessionBloc();
    getTripDetailsUsecase = _MockGetTripDetailsUsecase();
    getConnectionDetailsUsecase = _MockGetConnectionDetailsUsecase();
    getTripSeatMapUsecase = _MockGetTripSeatMapUsecase();
    verifySeatHoldsUsecase = _MockVerifySeatHoldsUsecase();
    bookingDraftRepository = _MockBookingDraftRepository();
    saveBookingDraftUsecase = _MockSaveBookingDraftUsecase();
    authToGuestTransitionUsecase = _MockAuthToGuestTransitionUsecase();
    clock = _FakeClock(baseUtcMs);

    when(() => sessionBloc.state).thenReturn(
      const SessionState.authenticated(
        userId: 'user_rahim',
        isPersistent: true,
      ),
    );
    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);

    when(
      () => verifySeatHoldsUsecase(seatsByTrip: any(named: 'seatsByTrip')),
    ).thenAnswer((_) async => Right<Failure, DateTime>(activeExpiry));
    when(
      () => getTripDetailsUsecase(
        tripId: 'trip_1',
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer((_) async => Right<Failure, TripDetailsEntity>(leg1Trip));
    when(
      () => getConnectionDetailsUsecase(
        leg1TripId: 'trip_1',
        leg2TripId: 'trip_2',
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer(
      (_) async => Right<Failure, ConnectionDetailsEntity>(connection),
    );
    when(
      () => getTripSeatMapUsecase(tripId: 'trip_1'),
    ).thenAnswer((_) async => Right<Failure, TripSeatMapEntity>(leg1SeatMap));
    when(
      () => getTripSeatMapUsecase(tripId: 'trip_2'),
    ).thenAnswer((_) async => Right<Failure, TripSeatMapEntity>(leg2SeatMap));
    when(
      () => saveBookingDraftUsecase(any()),
    ).thenAnswer(
      (Invocation inv) async => Right<Failure, BookingDraftEntity>(
        inv.positionalArguments.first as BookingDraftEntity,
      ),
    );
  });

  tearDown(() async {
    await sessionController.close();
  });

  group('BookingReviewBloc', () {
    test(
      'loads direct journey, preserves snapshots and adult/child breakdown without infant slots, and preserves hold expiry',
      () async {
        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const BookingReviewStarted(directArgs));
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.status == BookingReviewStatus.loaded,
            ),
          ),
        );

        expect(bloc.state.passengers.length, 2);
        expect(bloc.state.infantCount, 1);
        expect(bloc.state.passengers[0].passengerType, BookingPassengerType.adult);
        expect(bloc.state.passengers[1].passengerType, BookingPassengerType.child);
        expect(
          bloc.state.passengers[1].fullName,
          'Edited Profile Frozen Snapshot',
        );
        expect(bloc.state.leg1SeatNumbers, <String>['A1', 'B1']);
        expect(bloc.state.fareSummary?.baseFareMinor, 140000);
        expect(bloc.state.fareSummary?.totalPayableMinor, 140000);
        expect(bloc.state.activeHoldExpiry, activeExpiry);
        expect(bloc.state.remainingHoldSeconds, 240);
      },
    );

    test(
      'loads connecting journey with independent seat numbers per leg and authoritative combined fare',
      () async {
        when(() => sessionBloc.state).thenReturn(const SessionState.guest());
        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const BookingReviewStarted(connectingArgs));
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.status == BookingReviewStatus.loaded,
            ),
          ),
        );

        expect(bloc.state.isConnecting, isTrue);
        expect(bloc.state.passengers.length, 2);
        expect(bloc.state.infantCount, 2);
        expect(bloc.state.leg1SeatNumbers, <String>['A1', 'B1']);
        expect(bloc.state.leg2SeatNumbers, <String>['C2', 'D2']);
        expect(bloc.state.passengers[0].leg1SeatNumber, 'A1');
        expect(bloc.state.passengers[0].leg2SeatNumber, 'C2');
        expect(bloc.state.fareSummary?.leg1SubtotalMinor, 140000);
        expect(bloc.state.fareSummary?.leg2SubtotalMinor, 90000);
        expect(bloc.state.fareSummary?.totalPayableMinor, 230000);
      },
    );

    test(
      'fails closed when authoritative seat ID is missing from SQLite seat map',
      () async {
        when(() => getTripSeatMapUsecase(tripId: 'trip_1')).thenAnswer(
          (_) async => Right<Failure, TripSeatMapEntity>(
            TripSeatMapEntity(
              tripId: 'trip_1',
              seats: const <TripSeatEntity>[
                TripSeatEntity(
                  id: 'leg1_s1',
                  tripId: 'trip_1',
                  seatNumber: 'A1',
                  status: SeatAvailabilityStatus.heldBySelf,
                ),
              ],
            ),
          ),
        );

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const BookingReviewStarted(directArgs));
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.status == BookingReviewStatus.failure,
            ),
          ),
        );

        expect(bloc.state.fatalFailure?.code, 'booking_review_missing_data');
      },
    );

    test(
      'refresh on resume updates countdown without extending valid expiry, detects SQLite expiry, and blocks Proceed',
      () async {
        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const BookingReviewStarted(directArgs));
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.status == BookingReviewStatus.loaded,
            ),
          ),
        );

        // Advance clock by 90s (remaining 150s), refresh must NOT reset to 300s
        clock.currentUtcMs += 90000;
        bloc.add(const BookingReviewHoldRefreshRequested());
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.remainingHoldSeconds == 150,
            ),
          ),
        );
        expect(bloc.state.activeHoldExpiry, activeExpiry);

        // SQLite expires hold before Proceed
        when(
          () => verifySeatHoldsUsecase(seatsByTrip: any(named: 'seatsByTrip')),
        ).thenAnswer(
          (_) async => const Left<Failure, DateTime>(
            Failure(type: FailureType.holdExpired, code: 'hold_expired'),
          ),
        );

        bloc.add(const BookingReviewProceedRequested());
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.status == BookingReviewStatus.holdExpired,
            ),
          ),
        );
        expect(bloc.state.hasActiveHold, isFalse);
      },
    );

    test(
      'Proceed emits readyForPayment when holds remain valid without extending expiry and resets via AcknowledgedPaymentBoundary',
      () async {
        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const BookingReviewStarted(directArgs));
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.status == BookingReviewStatus.loaded,
            ),
          ),
        );

        bloc.add(const BookingReviewProceedRequested());
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.status == BookingReviewStatus.readyForPayment,
            ),
          ),
        );
        expect(bloc.state.activeHoldExpiry, activeExpiry);

        bloc.add(const BookingReviewAcknowledgedPaymentBoundary());
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.status == BookingReviewStatus.loaded,
            ),
          ),
        );
      },
    );

    test(
      'auth-to-guest logout mid-review runs transition usecase and requires fresh seat selection',
      () async {
        final draft = BookingDraftEntity(
          journeyType: BookingJourneyType.direct,
          leg1TripId: 'trip_1',
          passengerBreakdown: directArgs.passengerBreakdown,
          leg1SelectedSeatIds: directArgs.leg1SelectedSeatIds,
          passengers: directArgs.passengers,
          ownerContext: const BookingDraftOwnerContext.authenticated(
            'user_rahim',
          ),
          updatedAt: DateTime.utc(2026, 12, 16),
        );
        when(
          () => bookingDraftRepository.getDraft(),
        ).thenAnswer((_) async => Right<Failure, BookingDraftEntity?>(draft));
        when(
          () => authToGuestTransitionUsecase(
            draft: any(named: 'draft'),
            previousAuthenticatedUserId: any(
              named: 'previousAuthenticatedUserId',
            ),
          ),
        ).thenAnswer(
          (_) async => Right<Failure, AuthToGuestTransitionResult>(
            AuthToGuestTransitionResult(
              draft: draft.copyWith(
                leg1SelectedSeatIds: const <String>[],
                ownerContext: () =>
                    const BookingDraftOwnerContext.guest('guest_1'),
              ),
              guestOwner: const SeatHoldOwner.guest('guest_1'),
              releasedAuthenticatedHolds: true,
            ),
          ),
        );

        final bloc = buildBloc();
        addTearDown(bloc.close);

        bloc.add(const BookingReviewStarted(directArgs));
        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.status == BookingReviewStatus.loaded,
            ),
          ),
        );

        when(() => sessionBloc.state).thenReturn(const SessionState.guest());
        sessionController.add(const SessionState.guest());

        await expectLater(
          bloc.stream,
          emitsThrough(
            predicate<BookingReviewState>(
              (s) => s.status == BookingReviewStatus.requiresSeatSelection,
            ),
          ),
        );
        verify(
          () => authToGuestTransitionUsecase(
            draft: any(named: 'draft'),
            previousAuthenticatedUserId: 'user_rahim',
          ),
        ).called(1);
      },
    );
  });
}
