import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_fare_summary.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_state.dart';
import 'package:jatra_nova/features/booking/presentation/pages/booking_review_page.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _MockLocaleBloc extends Mock implements LocaleBloc {}

class _MockBookingReviewBloc extends Mock implements BookingReviewBloc {}

void main() {
  const cancellationPolicy = CancellationPolicyEntity(
    gte24HoursPercent: 100,
    gte6HoursPercent: 50,
    lt6HoursPercent: 0,
  );

  const testOperator = TripOperatorEntity(
    id: 'op_1',
    name: 'Demo Express',
    isVerified: true,
    allowsExchange: true,
    exchangeCutoffMinutes: 120,
    cancellationPolicy: cancellationPolicy,
  );

  final leg1Trip = TripDetailsEntity(
    tripId: 'trip_1',
    routeId: 'route_1',
    operator: testOperator,
    busName: 'Dhaka Liner',
    busType: 'ac_business',
    origin: const TripStopPointEntity(
      stopId: 'stop_dac',
      cityCode: 'DAC',
      cityName: 'Dhaka',
      terminalPoint: 'Gabtoli',
    ),
    destination: const TripStopPointEntity(
      stopId: 'stop_rjh',
      cityCode: 'RJH',
      cityName: 'Rajshahi',
      terminalPoint: 'Siroil',
    ),
    departureAt: DateTime.utc(2026, 12, 20, 8, 0),
    arrivalAt: DateTime.utc(2026, 12, 20, 14, 0),
    facilities: const <String>['ac'],
    fareMinor: 85000,
    totalSeats: 16,
    availableSeats: 12,
  );

  final leg2Trip = TripDetailsEntity(
    tripId: 'trip_2',
    routeId: 'route_2',
    operator: testOperator,
    busName: 'Padma Shuttle',
    busType: 'non_ac',
    origin: const TripStopPointEntity(
      stopId: 'stop_rjh',
      cityCode: 'RJH',
      cityName: 'Rajshahi',
      terminalPoint: 'Siroil',
    ),
    destination: const TripStopPointEntity(
      stopId: 'stop_bgr',
      cityCode: 'BGR',
      cityName: 'Bogura',
      terminalPoint: 'Satmatha',
    ),
    departureAt: DateTime.utc(2026, 12, 20, 15, 0),
    arrivalAt: DateTime.utc(2026, 12, 20, 17, 30),
    facilities: const <String>[],
    fareMinor: 40000,
    totalSeats: 16,
    availableSeats: 9,
  );

  final connection = ConnectionDetailsEntity(
    operator: testOperator,
    leg1: leg1Trip,
    leg2: leg2Trip,
    hubStopId: 'stop_rjh',
    hubStopName: 'Rajshahi Hub',
    transferInstructions: 'Switch coach',
    minBufferMinutes: 30,
    maxBufferMinutes: 240,
    bufferMinutes: 60,
    totalFareMinor: 125000,
    minAvailableSeats: 9,
  );

  group('BookingFareSummary', () {
    test(
      'computes direct integer poisha totals without arbitrary fees and excludes infants from fare',
      () {
        final summary = BookingFareSummary.forDirect(
          trip: leg1Trip,
          passengerBreakdown: const PassengerBreakdown(
            adults: 2,
            children: 1,
            infants: 2,
          ),
        );

        expect(summary.isConnecting, isFalse);
        expect(summary.seatCount, 3);
        expect(summary.infantCount, 2);
        expect(summary.leg1PerSeatFareMinor, 85000);
        expect(summary.leg2PerSeatFareMinor, isNull);
        expect(summary.baseFareMinor, 255000);
        expect(summary.totalPayableMinor, 255000);
      },
    );

    test(
      'computes connecting journey leg subtotals and combined total accurately',
      () {
        final summary = BookingFareSummary.forConnecting(
          connection: connection,
          passengerBreakdown: const PassengerBreakdown(
            adults: 1,
            children: 1,
            infants: 1,
          ),
        );

        expect(summary.isConnecting, isTrue);
        expect(summary.seatCount, 2);
        expect(summary.infantCount, 1);
        expect(summary.leg1SubtotalMinor, 170000);
        expect(summary.leg2SubtotalMinor, 80000);
        expect(summary.perPassengerTotalFareMinor, 125000);
        expect(summary.baseFareMinor, 250000);
        expect(summary.totalPayableMinor, 250000);
      },
    );
  });

  group('BookingReviewArgs validation and helpers', () {
    const validPassengers = <BookingDraftPassengerEntity>[
      BookingDraftPassengerEntity(
        passengerGroupIndex: 1,
        fullName: 'Rahim',
        mobile: '01711111111',
      ),
      BookingDraftPassengerEntity(
        passengerGroupIndex: 2,
        fullName: 'Karim',
        mobile: '01811111111',
      ),
    ];

    test('validates direct and connecting args and round-trips helper args', () {
      const direct = BookingReviewArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 1, children: 1, infants: 1),
        leg1SelectedSeatIds: <String>['s1', 's2'],
        passengers: validPassengers,
      );
      expect(direct.isValid, isTrue);
      expect(direct.toSeatSelectionArgs().requiredSeatCount, 2);
      expect(direct.toSeatSelectionArgs().infantCount, 1);
      expect(direct.toPassengerInfoArgs().restoreFromDraft, isTrue);

      const connecting = BookingReviewArgs(
        isConnecting: true,
        leg1TripId: 'trip_1',
        leg2TripId: 'trip_2',
        passengerBreakdown: PassengerBreakdown(adults: 2, children: 0, infants: 0),
        leg1SelectedSeatIds: <String>['s1', 's2'],
        leg2SelectedSeatIds: <String>['s3', 's4'],
        passengers: validPassengers,
        isAuthenticatedCheckout: true,
      );
      expect(connecting.isValid, isTrue);
    });

    test('rejects invalid seat counts, missing passenger data, and guest savedPassengerId', () {
      const seatMismatch = BookingReviewArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 2, children: 0, infants: 0),
        leg1SelectedSeatIds: <String>['s1'],
        passengers: validPassengers,
      );
      expect(seatMismatch.isValid, isFalse);

      const guestWithSavedId = BookingReviewArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 1, children: 0, infants: 0),
        leg1SelectedSeatIds: <String>['s1'],
        passengers: <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: 'Guest',
            mobile: '01711111111',
            savedPassengerId: 'sp_1',
          ),
        ],
        isAuthenticatedCheckout: false,
      );
      expect(guestWithSavedId.isValid, isFalse);

      const emptyName = BookingReviewArgs(
        isConnecting: false,
        leg1TripId: 'trip_1',
        passengerBreakdown: PassengerBreakdown(adults: 1, children: 0, infants: 0),
        leg1SelectedSeatIds: <String>['s1'],
        passengers: <BookingDraftPassengerEntity>[
          BookingDraftPassengerEntity(
            passengerGroupIndex: 1,
            fullName: ' ',
            mobile: '01711111111',
          ),
        ],
      );
      expect(emptyName.isValid, isFalse);
    });
  });

  group('RoutePath.bookingReview routing and validation', () {
    late _MockSessionBloc sessionBloc;
    late _MockLocaleBloc localeBloc;
    late _MockBookingReviewBloc reviewBloc;

    setUp(() async {
      await getIt.reset();
      sessionBloc = _MockSessionBloc();
      localeBloc = _MockLocaleBloc();
      reviewBloc = _MockBookingReviewBloc();

      when(() => sessionBloc.state).thenReturn(const SessionState.guest());
      when(
        () => sessionBloc.stream,
      ).thenAnswer((_) => const Stream<SessionState>.empty());
      when(() => localeBloc.state).thenReturn(LocaleState.initial());
      when(
        () => localeBloc.stream,
      ).thenAnswer((_) => const Stream<LocaleState>.empty());
      when(() => reviewBloc.state).thenReturn(
        const BookingReviewState(status: BookingReviewStatus.loading),
      );
      when(
        () => reviewBloc.stream,
      ).thenAnswer((_) => const Stream<BookingReviewState>.empty());
      when(() => reviewBloc.isClosed).thenReturn(false);
      when(() => reviewBloc.close()).thenAnswer((_) async {});

      getIt.registerFactory<BookingReviewBloc>(() => reviewBloc);
    });

    tearDown(() async {
      await getIt.reset();
    });

    testWidgets(
      'navigates to BookingReviewPage with valid args and fails closed on missing/invalid args',
      (WidgetTester tester) async {
        final appRoute = AppRoute(sessionBloc);
        const validArgs = BookingReviewArgs(
          isConnecting: false,
          leg1TripId: 'trip_1',
          passengerBreakdown: PassengerBreakdown(adults: 1, children: 0, infants: 0),
          leg1SelectedSeatIds: <String>['s1'],
          passengers: <BookingDraftPassengerEntity>[
            BookingDraftPassengerEntity(
              passengerGroupIndex: 1,
              fullName: 'Guest User',
              mobile: '01711111111',
            ),
          ],
        );

        appRoute.router.go(RoutePath.bookingReview, extra: validArgs);
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(
              AppConstants.designWidth,
              AppConstants.designHeight,
            ),
            builder: (_, _) => BlocProvider<LocaleBloc>.value(
              value: localeBloc,
              child: MaterialApp.router(
                routerConfig: appRoute.router,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.byType(BookingReviewPage), findsOneWidget);
        expect(find.text('Booking Review'), findsOneWidget);
        expect(find.byType(ErrorView), findsNothing);

        appRoute.router.go(RoutePath.bookingReview);
        await tester.pump();
        await tester.pump();

        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
      },
    );
  });
}
