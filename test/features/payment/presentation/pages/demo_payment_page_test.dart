import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_fare_summary.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_args.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_bloc.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_event.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_state.dart';
import 'package:jatra_nova/features/payment/presentation/pages/demo_payment_page.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockDemoPaymentBloc extends Mock implements DemoPaymentBloc {}

class _MockLocaleBloc extends Mock implements LocaleBloc {}

class _FakeDemoPaymentEvent extends Fake implements DemoPaymentEvent {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeDemoPaymentEvent());
  });

  late _MockDemoPaymentBloc paymentBloc;
  late _MockLocaleBloc localeBloc;

  final nowUtc = DateTime.utc(2026, 12, 16, 10, 0);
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
    departureAt: DateTime.utc(2026, 12, 20, 8, 0),
    arrivalAt: DateTime.utc(2026, 12, 20, 12, 0),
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

  DemoPaymentState readyState({bool isAuth = false}) => DemoPaymentState(
    status: DemoPaymentViewStatus.ready,
    args: directArgs,
    bookingId: 'bk_1',
    currentIdempotencyKey: 'idem_1',
    isAuthenticated: isAuth,
    passengerBreakdown: directArgs.passengerBreakdown,
    leg1Trip: leg1Trip,
    fareSummary: BookingFareSummary.forDirect(
      trip: leg1Trip,
      passengerBreakdown: directArgs.passengerBreakdown,
    ),
    activeHoldExpiry: nowUtc.add(const Duration(minutes: 5)),
    remainingHoldSeconds: 295,
  );

  setUp(() async {
    await getIt.reset();
    paymentBloc = _MockDemoPaymentBloc();
    localeBloc = _MockLocaleBloc();
    getIt.registerFactory<DemoPaymentBloc>(() => paymentBloc);
    when(() => paymentBloc.add(any())).thenReturn(null);
    when(() => paymentBloc.close()).thenAnswer((_) async {});
    when(() => localeBloc.state).thenReturn(
      const LocaleState(
        locale: Locale(AppConstants.defaultLanguageCode),
        banglaNumeralsEnabled: false,
      ),
    );
    when(() => localeBloc.stream).thenAnswer(
      (_) => const Stream<LocaleState>.empty(),
    );
  });

  tearDown(() async {
    await getIt.reset();
  });

  Widget buildApp(
    DemoPaymentState initialState, {
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('en'),
    void Function(ConfirmedTicketSummary ticket)? onViewETicket,
    VoidCallback? onMyTickets,
    VoidCallback? onHome,
  }) {
    final controller = StreamController<DemoPaymentState>.broadcast();
    addTearDown(controller.close);
    when(() => paymentBloc.state).thenReturn(initialState);
    when(() => paymentBloc.stream).thenAnswer((_) => controller.stream);
    when(() => localeBloc.state).thenReturn(
      LocaleState(locale: locale, banglaNumeralsEnabled: locale.languageCode == 'bn'),
    );

    return ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, _) => BlocProvider<LocaleBloc>.value(
        value: localeBloc,
        child: MaterialApp(
          locale: locale,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: DemoPaymentPage(
            args: directArgs,
            onNavigateToETicket: onViewETicket,
            onNavigateToMyTickets: onMyTickets,
            onNavigateToHome: onHome,
          ),
        ),
      ),
    );
  }

  testWidgets('renders payment methods, outcome selector, summary, and triggers confirm/cancel',
      (WidgetTester tester) async {
    await tester.pumpWidget(buildApp(readyState()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('demo_payment_notice_banner')), findsOneWidget);
    expect(find.byKey(const Key('payment_method_mobile_banking')), findsOneWidget);
    expect(find.byKey(const Key('payment_method_card')), findsOneWidget);
    expect(find.byKey(const Key('payment_method_cash_demo')), findsOneWidget);
    expect(find.byKey(const Key('demo_outcome_success')), findsOneWidget);
    expect(find.byKey(const Key('demo_outcome_failed')), findsOneWidget);
    expect(find.byKey(const Key('demo_outcome_cancelled')), findsOneWidget);
    expect(find.text('৳650'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('payment_method_card')),
    );
    await tester.tap(find.byKey(const Key('payment_method_card')));
    verify(
      () => paymentBloc.add(const DemoPaymentMethodSelected(DemoPaymentMethod.card)),
    ).called(1);

    await tester.ensureVisible(
      find.byKey(const Key('demo_outcome_failed')),
    );
    await tester.tap(find.byKey(const Key('demo_outcome_failed')));
    verify(
      () => paymentBloc.add(const DemoPaymentOutcomeSelected(DemoPaymentOutcome.failed)),
    ).called(1);

    await tester.tap(find.byKey(const Key('demo_payment_confirm_button')));
    verify(() => paymentBloc.add(const DemoPaymentConfirmed())).called(1);

    await tester.tap(find.byKey(const Key('demo_payment_cancel_button')));
    verify(() => paymentBloc.add(const DemoPaymentCancelled())).called(1);
  });

  testWidgets('renders processing view without throwing',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      buildApp(readyState().copyWith(status: DemoPaymentViewStatus.processing)),
    );
    await tester.pump();
    expect(find.byKey(const Key('demo_payment_processing_view')), findsOneWidget);
  });

  testWidgets('renders confirmed guest view with booking number, tickets, and navigation actions',
      (WidgetTester tester) async {
    ConfirmedTicketSummary? viewedTicket;
    var ticketsTapped = false;
    var homeTapped = false;
    final confirmedState = readyState().copyWith(
      status: DemoPaymentViewStatus.confirmed,
      result: () => DemoPaymentResult(
        bookingId: 'bk_1',
        bookingNumber: 'JN-20261216-ABCDE',
        paymentId: 'pay_1',
        idempotencyKey: 'idem_1',
        method: DemoPaymentMethod.mobileBanking,
        outcome: DemoPaymentOutcome.success,
        bookingStatus: 'confirmed',
        paymentStatus: 'paid',
        totalAmountMinor: 65000,
        isConnecting: false,
        originCity: 'Dhaka',
        destinationCity: 'Chattogram',
        departureAt: leg1Trip.departureAt,
        arrivalAt: leg1Trip.arrivalAt,
        leg1BusName: 'Coastal Express',
        createdAt: nowUtc,
        completedAt: nowUtc,
        tickets: const <ConfirmedTicketSummary>[
          ConfirmedTicketSummary(
            ticketId: 'tkt_1',
            ticketNumber: 'TKT-20261216-99999',
            passengerGroupIndex: 1,
            holderName: 'Guest User',
            holderMobile: '+8801711111111',
            originalTicketPriceMinor: 65000,
            leg1SeatNumber: 'A1',
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      buildApp(
        confirmedState,
        onViewETicket: (t) => viewedTicket = t,
        onMyTickets: () => ticketsTapped = true,
        onHome: () => homeTapped = true,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('demo_payment_success_view')), findsOneWidget);
    expect(find.text('JN-20261216-ABCDE'), findsOneWidget);
    expect(find.text('TKT-20261216-99999'), findsOneWidget);
    expect(find.byKey(const Key('demo_payment_guest_lookup_notice')), findsOneWidget);
    expect(find.byKey(const Key('demo_payment_view_e_ticket_button')), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('demo_payment_view_e_ticket_button')),
    );
    await tester.tap(find.byKey(const Key('demo_payment_view_e_ticket_button')));
    expect(viewedTicket?.ticketNumber, 'TKT-20261216-99999');

    await tester.ensureVisible(
      find.byKey(const Key('demo_payment_go_to_tickets_button')),
    );
    await tester.tap(find.byKey(const Key('demo_payment_go_to_tickets_button')));
    expect(ticketsTapped, isTrue);

    await tester.ensureVisible(
      find.byKey(const Key('demo_payment_back_home_button')),
    );
    await tester.tap(find.byKey(const Key('demo_payment_back_home_button')));
    expect(homeTapped, isTrue);
  });

  testWidgets('renders failed Bangla dark view cleanly and triggers retry',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      buildApp(
        readyState().copyWith(status: DemoPaymentViewStatus.failed),
        themeMode: ThemeMode.dark,
        locale: const Locale('bn'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('demo_payment_failed_view')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('demo_payment_try_again_button')),
    );
    await tester.tap(find.byKey(const Key('demo_payment_try_again_button')));
    verify(() => paymentBloc.add(const DemoPaymentRetryRequested())).called(1);
  });

  testWidgets('renders hold expired recovery view cleanly',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      buildApp(
        readyState().copyWith(
          status: DemoPaymentViewStatus.holdExpired,
          activeHoldExpiry: () => null,
          remainingHoldSeconds: 0,
          bannerFailure: () => const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('demo_payment_hold_expired_view')), findsOneWidget);
  });
}
