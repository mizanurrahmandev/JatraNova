import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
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
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_bloc.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_event.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_state.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _MockExecuteDemoPaymentUsecase extends Mock
    implements IExecuteDemoPaymentUsecase {}

class _MockGetTripDetailsUsecase extends Mock implements IGetTripDetailsUsecase {}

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

class _MutableClock implements IBookingClock {
  _MutableClock(this.nowMs);

  int nowMs;

  @override
  int nowUtcMs() => nowMs;
}

class _FakeRequest extends Fake implements DemoPaymentAttemptRequest {}

class _FakeDraft extends Fake implements BookingDraftEntity {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeRequest());
    registerFallbackValue(_FakeDraft());
  });

  final nowMs = DateTime.utc(2026, 12, 16, 10, 0).millisecondsSinceEpoch;
  late _MockSessionBloc sessionBloc;
  late StreamController<SessionState> sessionController;
  late _MockExecuteDemoPaymentUsecase executeUsecase;
  late _MockGetTripDetailsUsecase getTripDetailsUsecase;
  late _MockGetConnectionDetailsUsecase getConnectionDetailsUsecase;
  late _MockGetTripSeatMapUsecase getTripSeatMapUsecase;
  late _MockVerifySeatHoldsUsecase verifySeatHoldsUsecase;
  late _MockBookingDraftRepository draftRepository;
  late _MockSaveBookingDraftUsecase saveDraftUsecase;
  late _MockAuthToGuestTransitionUsecase authToGuestUsecase;
  late _MutableClock clock;

  const policy = CancellationPolicyEntity(
    gte24HoursPercent: 100,
    gte6HoursPercent: 50,
    lt6HoursPercent: 0,
  );
  const op = TripOperatorEntity(
    id: 'op_1',
    name: 'Demo Green Line',
    isVerified: true,
    allowsExchange: true,
    exchangeCutoffMinutes: 120,
    cancellationPolicy: policy,
  );
  final trip = TripDetailsEntity(
    tripId: 'trip_1',
    routeId: 'rt_1',
    operator: op,
    busName: 'Coastal Express',
    busType: 'non_ac',
    origin: const TripStopPointEntity(
      stopId: 'stop_dac',
      cityCode: 'DAC',
      cityName: 'Dhaka',
      terminalPoint: 'Gabtoli',
    ),
    destination: const TripStopPointEntity(
      stopId: 'stop_cgp',
      cityCode: 'CGP',
      cityName: 'Chattogram',
      terminalPoint: 'Dampara',
    ),
    departureAt: DateTime.utc(2026, 12, 18, 8, 0),
    arrivalAt: DateTime.utc(2026, 12, 18, 12, 0),
    facilities: const <String>['water'],
    fareMinor: 65000,
    totalSeats: 16,
    availableSeats: 12,
  );

  final directArgs = DemoPaymentArgs(
    isConnecting: false,
    leg1TripId: 'trip_1',
    passengerBreakdown: const PassengerBreakdown(adults: 1),
    leg1SelectedSeatIds: const <String>['s1'],
    passengers: const <BookingDraftPassengerEntity>[
      BookingDraftPassengerEntity(
        passengerGroupIndex: 1,
        fullName: 'Guest User',
        mobile: '+8801711111111',
      ),
    ],
    expectedTotalAmountMinor: 65000,
  );

  DemoPaymentBloc createBloc() => DemoPaymentBloc(
    sessionBloc,
    executeUsecase,
    getTripDetailsUsecase,
    getConnectionDetailsUsecase,
    getTripSeatMapUsecase,
    verifySeatHoldsUsecase,
    draftRepository,
    saveDraftUsecase,
    authToGuestUsecase,
    clock,
  );

  setUp(() {
    clock = _MutableClock(nowMs);
    sessionController = StreamController<SessionState>.broadcast();
    sessionBloc = _MockSessionBloc();
    when(() => sessionBloc.state).thenReturn(
      const SessionState(status: SessionStatus.guest),
    );
    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);

    executeUsecase = _MockExecuteDemoPaymentUsecase();
    getTripDetailsUsecase = _MockGetTripDetailsUsecase();
    getConnectionDetailsUsecase = _MockGetConnectionDetailsUsecase();
    getTripSeatMapUsecase = _MockGetTripSeatMapUsecase();
    verifySeatHoldsUsecase = _MockVerifySeatHoldsUsecase();
    draftRepository = _MockBookingDraftRepository();
    saveDraftUsecase = _MockSaveBookingDraftUsecase();
    authToGuestUsecase = _MockAuthToGuestTransitionUsecase();

    when(() => verifySeatHoldsUsecase(seatsByTrip: any(named: 'seatsByTrip')))
        .thenAnswer(
      (_) async => Right<Failure, DateTime>(
        DateTime.fromMillisecondsSinceEpoch(nowMs + 300000, isUtc: true),
      ),
    );
    when(
      () => getTripDetailsUsecase(
        tripId: any(named: 'tripId'),
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer((_) async => Right<Failure, TripDetailsEntity>(trip));
    when(
      () => getTripSeatMapUsecase(tripId: any(named: 'tripId')),
    ).thenAnswer(
      (_) async => const Right<Failure, TripSeatMapEntity>(
        TripSeatMapEntity(
          tripId: 'trip_1',
          seats: <TripSeatEntity>[
            TripSeatEntity(
              id: 's1',
              tripId: 'trip_1',
              seatNumber: 'A1',
              status: SeatAvailabilityStatus.heldBySelf,
            ),
          ],
        ),
      ),
    );
    when(() => draftRepository.getDraft()).thenAnswer(
      (_) async => const Right<Failure, BookingDraftEntity?>(null),
    );
  });

  tearDown(() async {
    await sessionController.close();
  });

  test('executes payment once, prevents duplicate submit while processing, and generates new key on retry',
      () async {
    final capturedRequests = <DemoPaymentAttemptRequest>[];
    when(
      () => executeUsecase(
        request: any(named: 'request'),
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer((inv) async {
      final req = inv.namedArguments[#request] as DemoPaymentAttemptRequest;
      capturedRequests.add(req);
      final now = DateTime.fromMillisecondsSinceEpoch(nowMs, isUtc: true);
      if (req.simulatedOutcome == DemoPaymentOutcome.failed) {
        return Right<Failure, DemoPaymentResult>(
          DemoPaymentResult(
            bookingId: req.bookingId,
            bookingNumber: 'JN-20261216-00001',
            paymentId: 'pay_1',
            idempotencyKey: req.idempotencyKey,
            method: req.method,
            outcome: DemoPaymentOutcome.failed,
            bookingStatus: 'payment_failed',
            paymentStatus: 'pending',
            totalAmountMinor: 65000,
            isConnecting: false,
            originCity: 'Dhaka',
            destinationCity: 'Chattogram',
            departureAt: trip.departureAt,
            arrivalAt: trip.arrivalAt,
            leg1BusName: 'Coastal Express',
            createdAt: now,
            completedAt: now,
          ),
        );
      }
      return Right<Failure, DemoPaymentResult>(
        DemoPaymentResult(
          bookingId: req.bookingId,
          bookingNumber: 'JN-20261216-00001',
          paymentId: 'pay_2',
          idempotencyKey: req.idempotencyKey,
          method: req.method,
          outcome: DemoPaymentOutcome.success,
          bookingStatus: 'confirmed',
          paymentStatus: 'paid',
          totalAmountMinor: 65000,
          isConnecting: false,
          originCity: 'Dhaka',
          destinationCity: 'Chattogram',
          departureAt: trip.departureAt,
          arrivalAt: trip.arrivalAt,
          leg1BusName: 'Coastal Express',
          createdAt: now,
          completedAt: now,
          tickets: const <ConfirmedTicketSummary>[
            ConfirmedTicketSummary(
              ticketId: 'tkt_1',
              ticketNumber: 'TKT-20261216-00001',
              passengerGroupIndex: 1,
              holderName: 'Guest User',
              holderMobile: '+8801711111111',
              originalTicketPriceMinor: 65000,
              leg1SeatNumber: 'A1',
            ),
          ],
        ),
      );
    });

    final bloc = createBloc();
    addTearDown(bloc.close);

    bloc.add(DemoPaymentStarted(directArgs));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.status, DemoPaymentViewStatus.ready);

    bloc.add(const DemoPaymentMethodSelected(DemoPaymentMethod.card));
    bloc.add(const DemoPaymentOutcomeSelected(DemoPaymentOutcome.failed));
    bloc.add(const DemoPaymentConfirmed());
    bloc.add(const DemoPaymentConfirmed()); // Ignored while processing
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(capturedRequests.length, 1);
    expect(bloc.state.status, DemoPaymentViewStatus.failed);
    final firstKey = capturedRequests[0].idempotencyKey;

    bloc.add(const DemoPaymentRetryRequested());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.status, DemoPaymentViewStatus.ready);
    expect(bloc.state.currentIdempotencyKey, isNot(equals(firstKey)));
    expect(bloc.state.selectedOutcome, DemoPaymentOutcome.success);

    bloc.add(const DemoPaymentConfirmed());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bloc.state.status, DemoPaymentViewStatus.confirmed);
    expect(capturedRequests.length, 2);
    expect(capturedRequests[1].bookingId, capturedRequests[0].bookingId);
    expect(capturedRequests[1].idempotencyKey, isNot(equals(firstKey)));
  });

  test(
    'transitions to holdExpired on lifecycle resume refresh after hold deadline',
    () async {
      when(() => verifySeatHoldsUsecase(seatsByTrip: any(named: 'seatsByTrip')))
          .thenAnswer((_) async {
        if (clock.nowMs > nowMs + 300000) {
          return const Left<Failure, DateTime>(
            Failure(type: FailureType.holdExpired, code: 'hold_expired'),
          );
        }
        return Right<Failure, DateTime>(
          DateTime.fromMillisecondsSinceEpoch(nowMs + 300000, isUtc: true),
        );
      });
      final bloc = createBloc();
      addTearDown(bloc.close);

      bloc.add(DemoPaymentStarted(directArgs));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.status, DemoPaymentViewStatus.ready);

      clock.nowMs = nowMs + 350000;
      bloc.add(const DemoPaymentHoldRefreshRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.status, DemoPaymentViewStatus.holdExpired);
      expect(bloc.state.remainingHoldSeconds, 0);
    },
  );

  test('resolves authoritative seat numbers for direct booking summary', () async {
    final bloc = createBloc();
    addTearDown(bloc.close);

    bloc.add(DemoPaymentStarted(directArgs));
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(bloc.state.status, DemoPaymentViewStatus.ready);
    expect(bloc.state.leg1SeatNumbers, const <String>['A1']);
    expect(bloc.state.leg2SeatNumbers, isEmpty);
  });
}
