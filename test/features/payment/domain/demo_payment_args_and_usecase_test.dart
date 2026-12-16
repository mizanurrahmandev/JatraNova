import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_clear_booking_draft_usecase.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_args.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/payment/domain/repositories/i_demo_payment_repository.dart';
import 'package:jatra_nova/features/payment/domain/usecases/execute_demo_payment_usecase_impl.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:mocktail/mocktail.dart';

class _MockDemoPaymentRepository extends Mock
    implements IDemoPaymentRepository {}

class _MockHoldOwnerProvider extends Mock
    implements IBookingHoldOwnerProvider {}

class _MockClearDraftUsecase extends Mock implements IClearBookingDraftUsecase {}

class _FakeRequest extends Fake implements DemoPaymentAttemptRequest {}

class _FakeOwner extends Fake implements SeatHoldOwner {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeRequest());
    registerFallbackValue(_FakeOwner());
  });

  late _MockDemoPaymentRepository repository;
  late _MockHoldOwnerProvider ownerProvider;
  late _MockClearDraftUsecase clearDraftUsecase;
  late ExecuteDemoPaymentUsecaseImpl usecase;

  const breakdown1 = PassengerBreakdown(adults: 1, children: 0, infants: 0);
  const breakdown2 = PassengerBreakdown(adults: 2, children: 0, infants: 1);

  final guestPassenger1 = const BookingDraftPassengerEntity(
    passengerGroupIndex: 1,
    fullName: 'Guest User',
    mobile: '+8801711000111',
    email: 'guest@example.com',
  );

  final authPassenger1 = const BookingDraftPassengerEntity(
    passengerGroupIndex: 1,
    fullName: 'Rahim Uddin',
    mobile: '+8801712345678',
    email: 'rahim@example.com',
  );

  final authPassenger2 = const BookingDraftPassengerEntity(
    passengerGroupIndex: 2,
    savedPassengerId: 'sp_karim',
    fullName: 'Karim Ahmed',
    mobile: '+8801812345678',
  );

  DemoPaymentResult buildResult({
    required DemoPaymentOutcome outcome,
    required String bookingStatus,
    required String paymentStatus,
  }) {
    final now = DateTime.utc(2026, 12, 16, 10, 0);
    return DemoPaymentResult(
      bookingId: 'bk_1',
      bookingNumber: 'JN-20261216-00001',
      paymentId: 'pay_1',
      idempotencyKey: 'idem_1',
      method: DemoPaymentMethod.mobileBanking,
      outcome: outcome,
      bookingStatus: bookingStatus,
      paymentStatus: paymentStatus,
      totalAmountMinor: 85000,
      isConnecting: false,
      originCity: 'Dhaka',
      destinationCity: 'Chattogram',
      departureAt: now.add(const Duration(hours: 2)),
      arrivalAt: now.add(const Duration(hours: 7)),
      leg1BusName: 'Coastal Express',
      createdAt: now,
      completedAt: now,
      tickets: bookingStatus == 'confirmed'
          ? const <ConfirmedTicketSummary>[
              ConfirmedTicketSummary(
                ticketId: 'tkt_1',
                ticketNumber: 'TKT-20261216-00001',
                passengerGroupIndex: 1,
                holderName: 'Guest User',
                holderMobile: '+8801711000111',
                originalTicketPriceMinor: 85000,
                leg1SeatNumber: 'A1',
              ),
            ]
          : const <ConfirmedTicketSummary>[],
    );
  }

  setUp(() {
    repository = _MockDemoPaymentRepository();
    ownerProvider = _MockHoldOwnerProvider();
    clearDraftUsecase = _MockClearDraftUsecase();
    usecase = ExecuteDemoPaymentUsecaseImpl(
      repository,
      ownerProvider,
      clearDraftUsecase,
    );

    when(() => clearDraftUsecase()).thenAnswer(
      (_) async => const Right<Failure, Unit>(unit),
    );
  });

  group('DemoPaymentArgs', () {
    test('validates direct and connecting arguments strictly', () {
      final validDirect = DemoPaymentArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: breakdown1,
        leg1SelectedSeatIds: const <String>['s1'],
        passengers: <BookingDraftPassengerEntity>[guestPassenger1],
        expectedTotalAmountMinor: 85000,
      );
      expect(validDirect.isValid, isTrue);
      expect(validDirect.toBookingReviewArgs().isValid, isTrue);
      expect(validDirect.toSeatSelectionArgs().requiredSeatCount, 1);

      final invalidSeatCount = DemoPaymentArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: breakdown2,
        leg1SelectedSeatIds: const <String>['s1'],
        passengers: <BookingDraftPassengerEntity>[guestPassenger1],
        expectedTotalAmountMinor: 85000,
      );
      expect(invalidSeatCount.isValid, isFalse);

      final validConnecting = DemoPaymentArgs(
        isConnecting: true,
        leg1TripId: 'trip_1',
        leg2TripId: 'trip_2',
        passengerBreakdown: breakdown2,
        leg1SelectedSeatIds: const <String>['s1', 's2'],
        leg2SelectedSeatIds: const <String>['s3', 's4'],
        passengers: <BookingDraftPassengerEntity>[authPassenger1, authPassenger2],
        expectedTotalAmountMinor: 160000,
        isAuthenticatedCheckout: true,
      );
      expect(validConnecting.isValid, isTrue);
      expect(validConnecting.toBookingReviewArgs().isConnecting, isTrue);
    });
  });

  group('ExecuteDemoPaymentUsecaseImpl', () {
    test('clears booking draft ONLY on confirmed success', () async {
      when(() => ownerProvider.resolveOwnerForRead()).thenReturn(
        const SeatHoldOwner.guest('guest_sess_1'),
      );
      when(
        () => repository.executeDemoPayment(
          request: any(named: 'request'),
          owner: any(named: 'owner'),
          languageCode: any(named: 'languageCode'),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, DemoPaymentResult>(
          buildResult(
            outcome: DemoPaymentOutcome.success,
            bookingStatus: 'confirmed',
            paymentStatus: 'paid',
          ),
        ),
      );

      final res = await usecase(
        request: DemoPaymentAttemptRequest(
          bookingId: 'bk_1',
          bookingNumber: '',
          idempotencyKey: 'idem_1',
          isConnecting: false,
          leg1TripId: 'trip_1',
          leg1SelectedSeatIds: const <String>['s1'],
          passengerBreakdown: breakdown1,
          passengers: <BookingDraftPassengerEntity>[guestPassenger1],
          expectedTotalAmountMinor: 85000,
          method: DemoPaymentMethod.mobileBanking,
          simulatedOutcome: DemoPaymentOutcome.success,
        ),
        languageCode: 'en',
      );

      expect(res.isRight(), isTrue);
      verify(() => clearDraftUsecase()).called(1);
    });

    test('retains booking draft on failed or cancelled outcome', () async {
      when(() => ownerProvider.resolveOwnerForRead()).thenReturn(
        const SeatHoldOwner.guest('guest_sess_1'),
      );
      when(
        () => repository.executeDemoPayment(
          request: any(named: 'request'),
          owner: any(named: 'owner'),
          languageCode: any(named: 'languageCode'),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, DemoPaymentResult>(
          buildResult(
            outcome: DemoPaymentOutcome.failed,
            bookingStatus: 'payment_failed',
            paymentStatus: 'pending',
          ),
        ),
      );

      final res = await usecase(
        request: DemoPaymentAttemptRequest(
          bookingId: 'bk_1',
          bookingNumber: '',
          idempotencyKey: 'idem_1',
          isConnecting: false,
          leg1TripId: 'trip_1',
          leg1SelectedSeatIds: const <String>['s1'],
          passengerBreakdown: breakdown1,
          passengers: <BookingDraftPassengerEntity>[guestPassenger1],
          expectedTotalAmountMinor: 85000,
          method: DemoPaymentMethod.card,
          simulatedOutcome: DemoPaymentOutcome.failed,
        ),
        languageCode: 'en',
      );

      expect(res.isRight(), isTrue);
      verifyNever(() => clearDraftUsecase());
    });

    test('rejects guest request carrying a savedPassengerId', () async {
      when(() => ownerProvider.resolveOwnerForRead()).thenReturn(
        const SeatHoldOwner.guest('guest_sess_1'),
      );

      final res = await usecase(
        request: DemoPaymentAttemptRequest(
          bookingId: 'bk_1',
          bookingNumber: '',
          idempotencyKey: 'idem_1',
          isConnecting: false,
          leg1TripId: 'trip_1',
          leg1SelectedSeatIds: const <String>['s1'],
          passengerBreakdown: breakdown1,
          passengers: <BookingDraftPassengerEntity>[
            guestPassenger1.copyWith(savedPassengerId: () => 'sp_1'),
          ],
          expectedTotalAmountMinor: 85000,
          method: DemoPaymentMethod.cashDemo,
          simulatedOutcome: DemoPaymentOutcome.success,
        ),
        languageCode: 'en',
      );

      expect(
        res,
        const Left<Failure, DemoPaymentResult>(
          Failure(
            type: FailureType.validation,
            code: 'guest_saved_passenger_not_allowed',
          ),
        ),
      );
      verifyNever(
        () => repository.executeDemoPayment(
          request: any(named: 'request'),
          owner: any(named: 'owner'),
          languageCode: any(named: 'languageCode'),
        ),
      );
    });

    test('rejects authenticated P2..N without distinct savedPassengerId', () async {
      when(() => ownerProvider.resolveOwnerForRead()).thenReturn(
        const SeatHoldOwner.authenticated('user_1'),
      );

      final res = await usecase(
        request: DemoPaymentAttemptRequest(
          bookingId: 'bk_1',
          bookingNumber: '',
          idempotencyKey: 'idem_1',
          isConnecting: false,
          leg1TripId: 'trip_1',
          leg1SelectedSeatIds: const <String>['s1', 's2'],
          passengerBreakdown: breakdown2,
          passengers: <BookingDraftPassengerEntity>[
            authPassenger1,
            authPassenger2.copyWith(savedPassengerId: () => null),
          ],
          expectedTotalAmountMinor: 170000,
          method: DemoPaymentMethod.mobileBanking,
          simulatedOutcome: DemoPaymentOutcome.success,
        ),
        languageCode: 'en',
      );

      expect(
        res,
        const Left<Failure, DemoPaymentResult>(
          Failure(
            type: FailureType.validation,
            code: 'saved_passenger_required',
          ),
        ),
      );
    });

    test('fails with holdExpired when no active hold owner exists', () async {
      when(() => ownerProvider.resolveOwnerForRead()).thenReturn(null);

      final res = await usecase(
        request: DemoPaymentAttemptRequest(
          bookingId: 'bk_1',
          bookingNumber: '',
          idempotencyKey: 'idem_1',
          isConnecting: false,
          leg1TripId: 'trip_1',
          leg1SelectedSeatIds: const <String>['s1'],
          passengerBreakdown: breakdown1,
          passengers: <BookingDraftPassengerEntity>[guestPassenger1],
          expectedTotalAmountMinor: 85000,
          method: DemoPaymentMethod.mobileBanking,
          simulatedOutcome: DemoPaymentOutcome.success,
        ),
        languageCode: 'en',
      );

      expect(
        res,
        const Left<Failure, DemoPaymentResult>(
          Failure(type: FailureType.holdExpired, code: 'hold_expired'),
        ),
      );
    });
  });
}
