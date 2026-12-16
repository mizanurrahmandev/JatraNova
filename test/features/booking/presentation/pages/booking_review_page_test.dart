import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_fare_summary.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_state.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/features/booking/presentation/pages/booking_review_page.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockBookingReviewBloc extends Mock implements BookingReviewBloc {}

class _MockLocaleBloc extends Mock implements LocaleBloc {}

class _FakeBookingReviewEvent extends Fake implements BookingReviewEvent {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeBookingReviewEvent());
  });

  late _MockBookingReviewBloc reviewBloc;
  late _MockLocaleBloc localeBloc;

  final expiry = DateTime.utc(2026, 12, 16, 10, 5);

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

  final leg1Trip = TripDetailsEntity(
    tripId: 'trip_dac_cgp_d0',
    routeId: 'route_dac_cgp',
    operator: op,
    busName: 'Coastal Express',
    busType: 'ac_business',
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
    departureAt: DateTime.utc(2026, 12, 20, 8, 0),
    arrivalAt: DateTime.utc(2026, 12, 20, 12, 0),
    facilities: const <String>['ac'],
    fareMinor: 65000,
    totalSeats: 16,
    availableSeats: 12,
  );

  final leg2Trip = TripDetailsEntity(
    tripId: 'trip_rnp_bgr_d0',
    routeId: 'route_rnp_bgr',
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
    departureAt: DateTime.utc(2026, 12, 20, 13, 0),
    arrivalAt: DateTime.utc(2026, 12, 20, 15, 30),
    facilities: const <String>[],
    fareMinor: 40000,
    totalSeats: 16,
    availableSeats: 10,
  );

  final conn = ConnectionDetailsEntity(
    operator: op,
    leg1: leg1Trip,
    leg2: leg2Trip,
    hubStopId: 'stop_rnp',
    hubStopName: 'Rangpur Hub',
    transferInstructions: 'Change bus',
    minBufferMinutes: 30,
    maxBufferMinutes: 240,
    bufferMinutes: 60,
    totalFareMinor: 105000,
    minAvailableSeats: 10,
  );

  const directArgs = BookingReviewArgs(
    isConnecting: false,
    leg1TripId: 'trip_dac_cgp_d0',
    passengerBreakdown: PassengerBreakdown(adults: 1, children: 1, infants: 1),
    leg1SelectedSeatIds: <String>['s1', 's2'],
    passengers: <BookingDraftPassengerEntity>[
      BookingDraftPassengerEntity(
        passengerGroupIndex: 1,
        fullName: 'Rahim Uddin',
        mobile: '01711111111',
        email: 'rahim@example.com',
      ),
      BookingDraftPassengerEntity(
        passengerGroupIndex: 2,
        fullName: 'Amina Snapshot',
        mobile: '01811111111',
        savedPassengerId: 'sp_1',
      ),
    ],
    isAuthenticatedCheckout: true,
  );

  const connectingArgs = BookingReviewArgs(
    isConnecting: true,
    leg1TripId: 'trip_dac_cgp_d0',
    leg2TripId: 'trip_rnp_bgr_d0',
    passengerBreakdown: PassengerBreakdown(adults: 2, children: 0, infants: 1),
    leg1SelectedSeatIds: <String>['s1', 's2'],
    leg2SelectedSeatIds: <String>['s3', 's4'],
    passengers: <BookingDraftPassengerEntity>[
      BookingDraftPassengerEntity(
        passengerGroupIndex: 1,
        fullName: 'Guest Alpha',
        mobile: '01722222222',
      ),
      BookingDraftPassengerEntity(
        passengerGroupIndex: 2,
        fullName: 'Guest Beta',
        mobile: '01722222222',
      ),
    ],
  );

  BookingReviewState buildDirectLoadedState({
    BookingReviewStatus status = BookingReviewStatus.loaded,
    bool isSubmitting = false,
  }) {
    return BookingReviewState(
      status: status,
      args: directArgs,
      leg1Trip: leg1Trip,
      passengerBreakdown: directArgs.passengerBreakdown,
      passengers: const <BookingReviewPassengerItem>[
        BookingReviewPassengerItem(
          passengerGroupIndex: 1,
          passengerType: BookingPassengerType.adult,
          fullName: 'Rahim Uddin',
          mobile: '01711111111',
          email: 'rahim@example.com',
          leg1SeatId: 's1',
          leg1SeatNumber: 'A1',
        ),
        BookingReviewPassengerItem(
          passengerGroupIndex: 2,
          passengerType: BookingPassengerType.child,
          fullName: 'Amina Snapshot',
          mobile: '01811111111',
          savedPassengerId: 'sp_1',
          leg1SeatId: 's2',
          leg1SeatNumber: 'A2',
        ),
      ],
      fareSummary: BookingFareSummary.forDirect(
        trip: leg1Trip,
        passengerBreakdown: directArgs.passengerBreakdown,
      ),
      isAuthenticated: true,
      activeHoldExpiry: expiry,
      remainingHoldSeconds: 245,
      isSubmitting: isSubmitting,
    );
  }

  BookingReviewState buildConnectingLoadedState() {
    return BookingReviewState(
      status: BookingReviewStatus.loaded,
      args: connectingArgs,
      isConnecting: true,
      leg1Trip: leg1Trip,
      leg2Trip: leg2Trip,
      connectionDetails: conn,
      passengerBreakdown: connectingArgs.passengerBreakdown,
      passengers: const <BookingReviewPassengerItem>[
        BookingReviewPassengerItem(
          passengerGroupIndex: 1,
          passengerType: BookingPassengerType.adult,
          fullName: 'Guest Alpha',
          mobile: '01722222222',
          leg1SeatId: 's1',
          leg1SeatNumber: 'B1',
          leg2SeatId: 's3',
          leg2SeatNumber: 'D1',
        ),
        BookingReviewPassengerItem(
          passengerGroupIndex: 2,
          passengerType: BookingPassengerType.adult,
          fullName: 'Guest Beta',
          mobile: '01722222222',
          leg1SeatId: 's2',
          leg1SeatNumber: 'C1',
          leg2SeatId: 's4',
          leg2SeatNumber: 'A2',
        ),
      ],
      fareSummary: BookingFareSummary.forConnecting(
        connection: conn,
        passengerBreakdown: connectingArgs.passengerBreakdown,
      ),
      isAuthenticated: false,
      activeHoldExpiry: expiry,
      remainingHoldSeconds: 210,
    );
  }

  setUp(() async {
    await getIt.reset();
    reviewBloc = _MockBookingReviewBloc();
    localeBloc = _MockLocaleBloc();
    when(() => localeBloc.state).thenReturn(LocaleState.initial());
    when(
      () => localeBloc.stream,
    ).thenAnswer((_) => const Stream<LocaleState>.empty());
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

  Future<void> pumpPage(
    WidgetTester tester, {
    BookingReviewArgs args = directArgs,
    Size viewportSize = const Size(390, 844),
    ThemeMode themeMode = ThemeMode.light,
    String languageCode = 'en',
    void Function(BookingReviewState)? onProceedToPayment,
  }) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    when(() => localeBloc.state).thenReturn(
      LocaleState(locale: Locale(languageCode), banglaNumeralsEnabled: false),
    );

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(
          AppConstants.designWidth,
          AppConstants.designHeight,
        ),
        builder: (_, _) => BlocProvider<LocaleBloc>.value(
          value: localeBloc,
          child: MaterialApp(
            locale: Locale(languageCode),
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BookingReviewPage(
              args: args,
              onProceedToPayment: onProceedToPayment,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  group('BookingReviewPage', () {
    testWidgets(
      'renders direct journey details, passenger snapshots, breakdown, infants separately, authoritative fare without service fee, and policies',
      (WidgetTester tester) async {
        when(() => reviewBloc.state).thenReturn(buildDirectLoadedState());
        await pumpPage(tester);

        expect(find.text('Booking Review'), findsOneWidget);
        expect(find.text('Demo Green Line'), findsOneWidget);
        expect(find.text('Dhaka'), findsOneWidget);
        expect(find.text('Chattogram'), findsOneWidget);
        expect(find.text('2 Seats (A1, A2)'), findsOneWidget);
        expect(
          find.byKey(const Key('booking_review_hold_timer_banner')),
          findsOneWidget,
        );

        // Passenger details & breakdown without infant form slot
        expect(find.text('Rahim Uddin'), findsOneWidget);
        expect(find.text('Amina Snapshot'), findsOneWidget);
        expect(
          find.byKey(const Key('booking_review_infants_badge')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('booking_review_passenger_3')), findsNothing);

        // Authoritative fare breakdown (no arbitrary Service Fee)
        expect(find.textContaining('Service Fee'), findsNothing);
        expect(
          find.byKey(const Key('booking_review_total_fare_amount')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('booking_review_policy_notice')),
          findsOneWidget,
        );
        expect(find.text('Proceed to Payment'), findsOneWidget);
      },
    );

    testWidgets(
      'renders connecting journey with independent Leg 1/Leg 2 details, transfer hub, per-leg seats, and leg fares',
      (WidgetTester tester) async {
        when(() => reviewBloc.state).thenReturn(buildConnectingLoadedState());
        await pumpPage(tester, args: connectingArgs);

        expect(find.byKey(const Key('booking_review_leg_1')), findsOneWidget);
        expect(find.byKey(const Key('booking_review_leg_2')), findsOneWidget);
        expect(
          find.byKey(const Key('booking_review_connecting_notice')),
          findsOneWidget,
        );
        expect(find.textContaining('Rangpur Hub'), findsOneWidget);
        expect(
          find.byKey(const Key('booking_review_leg1_fare_amount')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('booking_review_leg2_fare_amount')),
          findsOneWidget,
        );
        expect(find.text('Leg 1: B1 • Leg 2: D1'), findsOneWidget);
        expect(find.text('Leg 1: C1 • Leg 2: A2'), findsOneWidget);
      },
    );

    testWidgets(
      'dispatches BookingReviewHoldRefreshRequested on AppLifecycleState.resumed',
      (WidgetTester tester) async {
        when(() => reviewBloc.state).thenReturn(buildDirectLoadedState());
        await pumpPage(tester);

        TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        verify(
          () => reviewBloc.add(const BookingReviewHoldRefreshRequested()),
        ).called(1);
      },
    );

    testWidgets(
      'renders loading, error with Retry, and holdExpired recovery navigating back with true',
      (WidgetTester tester) async {
        final controller = StreamController<BookingReviewState>.broadcast();
        addTearDown(controller.close);
        when(
          () => reviewBloc.state,
        ).thenReturn(const BookingReviewState(status: BookingReviewStatus.loading));
        when(() => reviewBloc.stream).thenAnswer((_) => controller.stream);

        await pumpPage(tester);
        expect(find.byKey(const Key('booking_review_loading_view')), findsOneWidget);

        const errState = BookingReviewState(
          status: BookingReviewStatus.failure,
          fatalFailure: Failure(
            type: FailureType.database,
            code: 'booking_review_missing_data',
          ),
        );
        when(() => reviewBloc.state).thenReturn(errState);
        controller.add(errState);
        await tester.pump();

        expect(find.byKey(const Key('booking_review_error_view')), findsOneWidget);
        await tester.tap(find.text('Retry'));
        await tester.pump();
        verify(
          () => reviewBloc.add(
            const BookingReviewStarted(directArgs, languageCode: 'en'),
          ),
        ).called(2);

        // Hold expired recovery inside GoRouter returns true to caller
        const expiredState = BookingReviewState(
          status: BookingReviewStatus.holdExpired,
          args: directArgs,
          passengerBreakdown: PassengerBreakdown(adults: 2, children: 0, infants: 0),
          bannerFailure: Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        );
        when(() => reviewBloc.state).thenReturn(expiredState);

        var poppedResult = false;
        final router = GoRouter(
          initialLocation: '/passenger',
          routes: <RouteBase>[
            GoRoute(
              path: '/passenger',
              builder: (BuildContext context, _) => Scaffold(
                body: ElevatedButton(
                  key: const Key('push_review'),
                  onPressed: () async {
                    final res = await context.push('/review');
                    if (res == true) {
                      poppedResult = true;
                    }
                  },
                  child: const Text('Push'),
                ),
              ),
            ),
            GoRoute(
              path: '/review',
              builder: (_, _) => const BookingReviewPage(args: directArgs),
            ),
          ],
        );

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(
              AppConstants.designWidth,
              AppConstants.designHeight,
            ),
            builder: (_, _) => BlocProvider<LocaleBloc>.value(
              value: localeBloc,
              child: MaterialApp.router(
                routerConfig: router,
                theme: AppTheme.light,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('push_review')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('booking_review_hold_expired_view')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('booking_review_select_seats_again_button')),
        );
        await tester.pumpAndSettle();

        expect(poppedResult, isTrue);
      },
    );

    testWidgets(
      'Proceed to Payment dispatches BookingReviewProceedRequested, invokes boundary callback/acknowledge, and stays within Step 4',
      (WidgetTester tester) async {
        final controller = StreamController<BookingReviewState>.broadcast();
        addTearDown(controller.close);
        final loaded = buildDirectLoadedState();
        final ready = buildDirectLoadedState(
          status: BookingReviewStatus.readyForPayment,
        );
        when(() => reviewBloc.state).thenReturn(loaded);
        when(() => reviewBloc.stream).thenAnswer((_) => controller.stream);

        BookingReviewState? capturedState;
        await pumpPage(
          tester,
          onProceedToPayment: (BookingReviewState state) {
            capturedState = state;
          },
        );

        await tester.tap(find.byKey(const Key('booking_review_proceed_button')));
        await tester.pump();
        verify(
          () => reviewBloc.add(const BookingReviewProceedRequested()),
        ).called(1);

        when(() => reviewBloc.state).thenReturn(ready);
        controller.add(ready);
        await tester.pump();

        expect(capturedState?.status, BookingReviewStatus.readyForPayment);
        verify(
          () => reviewBloc.add(const BookingReviewAcknowledgedPaymentBoundary()),
        ).called(1);
      },
    );

    testWidgets(
      'renders cleanly in Dark theme, Bangla locale, and across compact, landscape, and tablet viewports',
      (WidgetTester tester) async {
        when(() => reviewBloc.state).thenReturn(buildConnectingLoadedState());

        const viewports = <Size>[
          Size(320, 640),
          Size(375, 812),
          Size(430, 932),
          Size(640, 360),
          Size(800, 1280),
        ];

        for (final size in viewports) {
          await pumpPage(
            tester,
            args: connectingArgs,
            viewportSize: size,
            themeMode: ThemeMode.dark,
            languageCode: 'bn',
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or layout exception at viewport $size',
          );
          expect(
            find.byKey(const Key('booking_review_proceed_button')),
            findsOneWidget,
          );
          expect(find.text('বুকিং পর্যালোচনা'), findsOneWidget);
        }
      },
    );
  });
}
