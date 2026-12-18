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
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/features/booking/presentation/pages/passenger_information_page.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/passenger_info/passenger_slot_card.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_args.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockPassengerInfoBloc extends Mock implements PassengerInfoBloc {}

class _MockLocaleBloc extends Mock implements LocaleBloc {}

class _FakePassengerInfoEvent extends Fake implements PassengerInfoEvent {}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakePassengerInfoEvent());
  });

  late _MockPassengerInfoBloc passengerInfoBloc;
  late _MockLocaleBloc localeBloc;

  final now = DateTime.utc(2026, 12, 16, 10, 0);
  final activeExpiry = now.add(const Duration(minutes: 5));

  const cancellationPolicy = CancellationPolicyEntity(
    gte24HoursPercent: 100,
    gte6HoursPercent: 50,
    lt6HoursPercent: 0,
  );

  const testOperator = TripOperatorEntity(
    id: 'op_1',
    name: 'Demo Coastal Line',
    isVerified: true,
    allowsExchange: true,
    exchangeCutoffMinutes: 120,
    cancellationPolicy: cancellationPolicy,
  );

  final leg1Trip = TripDetailsEntity(
    tripId: 'trip_dac_cgp_d0',
    routeId: 'route_dac_cgp',
    operator: testOperator,
    busName: 'Coastal Express',
    busType: 'AC Business',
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
    departureAt: DateTime.utc(2026, 12, 20, 8, 30),
    arrivalAt: DateTime.utc(2026, 12, 20, 14, 0),
    facilities: const <String>['ac', 'wifi'],
    fareMinor: 90000,
    totalSeats: 16,
    availableSeats: 10,
  );

  final leg2Trip = TripDetailsEntity(
    tripId: 'trip_rnp_bgr_d0',
    routeId: 'route_rnp_bgr',
    operator: testOperator,
    busName: 'North Bengal Express',
    busType: 'Non-AC',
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
    departureAt: DateTime.utc(2026, 12, 20, 15, 0),
    arrivalAt: DateTime.utc(2026, 12, 20, 17, 30),
    facilities: const <String>['water'],
    fareMinor: 45000,
    totalSeats: 16,
    availableSeats: 8,
  );

  final connectionDetails = ConnectionDetailsEntity(
    operator: testOperator,
    leg1: leg1Trip,
    leg2: leg2Trip,
    hubStopId: 'stop_rnp',
    hubStopName: 'Rangpur Hub',
    transferInstructions: 'Change bus at Rangpur Hub.',
    minBufferMinutes: 30,
    maxBufferMinutes: 240,
    bufferMinutes: 60,
    totalFareMinor: 135000,
    minAvailableSeats: 8,
  );

  final authUser = UserEntity(
    id: 'user_rahim',
    fullName: 'Rahim Uddin',
    mobile: '01711111111',
    email: 'rahim@example.com',
    createdAt: now,
    updatedAt: now,
  );

  final savedSp1 = SavedPassengerEntity(
    id: 'sp_1',
    userId: 'user_rahim',
    fullName: 'Amina Begum',
    displayName: 'Amina',
    mobile: '01811111111',
    email: 'amina@example.com',
    relationshipLabel: 'Spouse',
    createdAt: now,
    updatedAt: now,
  );

  final savedSp2 = SavedPassengerEntity(
    id: 'sp_2',
    userId: 'user_rahim',
    fullName: 'Tariq Hasan',
    displayName: 'Tariq Hasan',
    mobile: '01911111111',
    relationshipLabel: 'Child',
    createdAt: now,
    updatedAt: now,
  );

  const directArgs = PassengerInfoArgs(
    isConnecting: false,
    leg1TripId: 'trip_dac_cgp_d0',
    passengerBreakdown: PassengerBreakdown(adults: 1, children: 1, infants: 1),
    leg1SelectedSeatIds: <String>['seat_a1', 'seat_a2'],
  );

  const connectingArgs = PassengerInfoArgs(
    isConnecting: true,
    leg1TripId: 'trip_dac_cgp_d0',
    leg2TripId: 'trip_rnp_bgr_d0',
    passengerBreakdown: PassengerBreakdown(adults: 2, children: 0, infants: 1),
    leg1SelectedSeatIds: <String>['s1_1', 's1_2'],
    leg2SelectedSeatIds: <String>['s2_1', 's2_2'],
  );

  PassengerInfoState buildGuestLoadedState({
    PassengerInfoArgs args = directArgs,
    Map<int, Failure> slotErrors = const <int, Failure>{},
    Failure? submissionFailure,
    Failure? bannerFailure,
    bool draftRestored = false,
    bool isSubmitting = false,
    int remainingHoldSeconds = 275,
    PassengerInfoStatus status = PassengerInfoStatus.loaded,
    List<PassengerSlotState>? customSlots,
  }) {
    return PassengerInfoState(
      status: status,
      args: args,
      languageCode: 'en',
      isConnecting: args.isConnecting,
      leg1TripId: args.leg1TripId,
      leg2TripId: args.leg2TripId,
      leg1Trip: leg1Trip,
      leg2Trip: args.isConnecting ? leg2Trip : null,
      connectionDetails: args.isConnecting ? connectionDetails : null,
      passengerBreakdown: args.passengerBreakdown,
      slots:
          customSlots ??
          <PassengerSlotState>[
            const PassengerSlotState(
              passengerGroupIndex: 1,
              passengerType: BookingPassengerType.adult,
              isReadOnly: false,
              leg1SeatId: 'seat_a1',
              leg1SeatNumber: 'A1',
              leg2SeatId: null,
              leg2SeatNumber: null,
            ),
            const PassengerSlotState(
              passengerGroupIndex: 2,
              passengerType: BookingPassengerType.child,
              isReadOnly: false,
              leg1SeatId: 'seat_a2',
              leg1SeatNumber: 'A2',
              leg2SeatId: null,
              leg2SeatNumber: null,
            ),
          ],
      isAuthenticated: false,
      slotErrors: slotErrors,
      submissionFailure: submissionFailure,
      bannerFailure: bannerFailure,
      draftRestored: draftRestored,
      activeHoldExpiry: activeExpiry,
      remainingHoldSeconds: remainingHoldSeconds,
      isSubmitting: isSubmitting,
    );
  }

  PassengerInfoState buildAuthLoadedState({
    List<PassengerSlotState>? slots,
    List<SavedPassengerEntity>? availableSavedPassengers,
    Map<int, Failure> slotErrors = const <int, Failure>{},
    bool draftRestored = false,
    PassengerInfoArgs args = directArgs,
  }) {
    return PassengerInfoState(
      status: PassengerInfoStatus.loaded,
      args: args,
      languageCode: 'en',
      isConnecting: args.isConnecting,
      leg1TripId: args.leg1TripId,
      leg2TripId: args.leg2TripId,
      leg1Trip: leg1Trip,
      leg2Trip: args.isConnecting ? leg2Trip : null,
      connectionDetails: args.isConnecting ? connectionDetails : null,
      passengerBreakdown: args.passengerBreakdown,
      slots:
          slots ??
          <PassengerSlotState>[
            PassengerSlotState(
              passengerGroupIndex: 1,
              passengerType: BookingPassengerType.adult,
              isReadOnly: true,
              fullName: authUser.fullName,
              mobile: authUser.mobile,
              email: authUser.email,
              leg1SeatId: 'seat_a1',
              leg1SeatNumber: 'A1',
            ),
            const PassengerSlotState(
              passengerGroupIndex: 2,
              passengerType: BookingPassengerType.child,
              isReadOnly: false,
              leg1SeatId: 'seat_a2',
              leg1SeatNumber: 'A2',
            ),
          ],
      isAuthenticated: true,
      authenticatedUser: authUser,
      availableSavedPassengers:
          availableSavedPassengers ??
          <SavedPassengerEntity>[savedSp1, savedSp2],
      slotErrors: slotErrors,
      draftRestored: draftRestored,
      activeHoldExpiry: activeExpiry,
      remainingHoldSeconds: 260,
    );
  }

  setUp(() async {
    await getIt.reset();
    passengerInfoBloc = _MockPassengerInfoBloc();
    localeBloc = _MockLocaleBloc();
    when(() => localeBloc.state).thenReturn(LocaleState.initial());
    when(() => localeBloc.stream).thenAnswer((_) => const Stream<LocaleState>.empty());
    when(() => localeBloc.isClosed).thenReturn(false);
    when(() => localeBloc.close()).thenAnswer((_) async {});
    when(
      () => passengerInfoBloc.stream,
    ).thenAnswer((_) => const Stream<PassengerInfoState>.empty());
    when(() => passengerInfoBloc.isClosed).thenReturn(false);
    when(() => passengerInfoBloc.close()).thenAnswer((_) async {});
    getIt.registerFactory<PassengerInfoBloc>(() => passengerInfoBloc);
  });

  tearDown(() async {
    await getIt.reset();
  });

  Future<void> pumpPage(
    WidgetTester tester, {
    PassengerInfoArgs args = directArgs,
    Size viewportSize = const Size(390, 844),
    ThemeMode themeMode = ThemeMode.light,
    String languageCode = 'en',
    void Function(PassengerInfoState)? onContinueValidated,
  }) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    when(
      () => localeBloc.state,
    ).thenReturn(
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
            home: PassengerInformationPage(
              args: args,
              onContinueValidated: onContinueValidated,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  group('PassengerInformationPage', () {
    testWidgets(
      'renders loading and error views with retry dispatching PassengerInfoStarted',
      (WidgetTester tester) async {
        final controller = StreamController<PassengerInfoState>.broadcast();
        addTearDown(controller.close);
        when(() => passengerInfoBloc.state).thenReturn(
          const PassengerInfoState(status: PassengerInfoStatus.loading),
        );
        when(() => passengerInfoBloc.stream).thenAnswer((_) => controller.stream);

        await pumpPage(tester);
        expect(find.byKey(const Key('passenger_info_loading_view')), findsOneWidget);

        const failureState = PassengerInfoState(
          status: PassengerInfoStatus.failure,
          fatalFailure: Failure(
            type: FailureType.database,
            code: 'load_failed',
          ),
        );
        when(() => passengerInfoBloc.state).thenReturn(failureState);
        controller.add(failureState);
        await tester.pump();
        expect(find.byKey(const Key('passenger_info_error_view')), findsOneWidget);

        await tester.tap(find.text('Retry'));
        await tester.pump();

        verify(
          () => passengerInfoBloc.add(
            const PassengerInfoStarted(directArgs, languageCode: 'en'),
          ),
        ).called(2);
      },
    );

    testWidgets(
      'renders authenticated Passenger 1 as read-only and slots 2..N with Saved Passenger picker',
      (WidgetTester tester) async {
        final state = buildAuthLoadedState();
        when(() => passengerInfoBloc.state).thenReturn(state);

        await pumpPage(tester);

        expect(find.text('Passenger 1 (Account Holder)'), findsOneWidget);
        expect(
          find.byKey(const Key('passenger_slot_1_readonly_helper')),
          findsOneWidget,
        );
        expect(find.text('Rahim Uddin'), findsOneWidget);
        expect(find.text('01711111111'), findsOneWidget);
        expect(find.text('rahim@example.com'), findsOneWidget);

        // Read-only P1 never shows manual guest TextFormFields or Saved selector
        expect(find.byKey(const Key('passenger_slot_1_name_field')), findsNothing);
        expect(
          find.byKey(const Key('passenger_slot_1_select_saved_button')),
          findsNothing,
        );

        // Slot 2 renders Saved Passenger selector + read-only Child & Seat A2
        expect(find.text('Passenger 2'), findsOneWidget);
        expect(find.text('Child'), findsOneWidget);
        expect(find.text('Seat A2'), findsOneWidget);
        expect(
          find.byKey(const Key('passenger_slot_2_select_saved_button')),
          findsOneWidget,
        );

        // Infants shown separately without slot 3
        expect(find.byKey(const Key('passenger_info_infants_badge')), findsOneWidget);
        expect(find.byType(PassengerSlotCard), findsNWidgets(2));
      },
    );

    testWidgets(
      'Saved Passenger picker disables profiles already assigned to another slot, selects available profile, and clears slot',
      (WidgetTester tester) async {
        final threeSeatArgs = PassengerInfoArgs(
          isConnecting: false,
          leg1TripId: 'trip_dac_cgp_d0',
          passengerBreakdown: const PassengerBreakdown(
            adults: 2,
            children: 1,
            infants: 0,
          ),
          leg1SelectedSeatIds: const <String>['s1', 's2', 's3'],
        );
        final state = buildAuthLoadedState(
          args: threeSeatArgs,
          slots: <PassengerSlotState>[
            PassengerSlotState(
              passengerGroupIndex: 1,
              passengerType: BookingPassengerType.adult,
              isReadOnly: true,
              fullName: authUser.fullName,
              mobile: authUser.mobile,
              leg1SeatId: 's1',
              leg1SeatNumber: 'A1',
            ),
            PassengerSlotState(
              passengerGroupIndex: 2,
              passengerType: BookingPassengerType.adult,
              isReadOnly: false,
              fullName: savedSp1.fullName,
              mobile: savedSp1.mobile,
              savedPassengerId: savedSp1.id,
              isDraftSnapshot: true,
              leg1SeatId: 's2',
              leg1SeatNumber: 'A2',
            ),
            const PassengerSlotState(
              passengerGroupIndex: 3,
              passengerType: BookingPassengerType.child,
              isReadOnly: false,
              leg1SeatId: 's3',
              leg1SeatNumber: 'B1',
            ),
          ],
        );
        when(() => passengerInfoBloc.state).thenReturn(state);

        await pumpPage(tester, args: threeSeatArgs);

        // Draft snapshot note shown for slot 2
        expect(
          find.byKey(const Key('passenger_slot_2_snapshot_note')),
          findsOneWidget,
        );

        // Open picker for slot 3: sp_1 should be marked Already assigned and disabled
        final slot3Button = find.byKey(
          const Key('passenger_slot_3_select_saved_button'),
        );
        await tester.ensureVisible(slot3Button);
        await tester.tap(slot3Button);
        await tester.pumpAndSettle();

        expect(find.text('Already assigned'), findsOneWidget);

        // Tapping disabled sp_1 does not dismiss or dispatch selection
        await tester.tap(find.byKey(const Key('saved_passenger_option_sp_1')));
        await tester.pump();
        verifyNever(
          () => passengerInfoBloc.add(
            const PassengerInfoSavedPassengerSelected(
              passengerGroupIndex: 3,
              savedPassengerId: 'sp_1',
            ),
          ),
        );

        // Tapping sp_2 selects it and closes sheet
        await tester.tap(find.byKey(const Key('saved_passenger_option_sp_2')));
        await tester.pumpAndSettle();

        verify(
          () => passengerInfoBloc.add(
            const PassengerInfoSavedPassengerSelected(
              passengerGroupIndex: 3,
              savedPassengerId: 'sp_2',
            ),
          ),
        ).called(1);

        // Tapping Clear on slot 2 dispatches PassengerInfoSlotCleared(2)
        final clearButton = find.byKey(const Key('passenger_slot_2_clear_button'));
        await tester.ensureVisible(clearButton);
        await tester.tap(clearButton);
        await tester.pump();

        verify(
          () => passengerInfoBloc.add(const PassengerInfoSlotCleared(2)),
        ).called(1);
      },
    );

    testWidgets(
      'tapping Add Passenger in Saved Passenger picker navigates to AddSavedPassenger and dispatches reload on pop',
      (WidgetTester tester) async {
        final state = buildAuthLoadedState(availableSavedPassengers: const []);
        when(() => passengerInfoBloc.state).thenReturn(state);

        final router = GoRouter(
          initialLocation: '/passenger-info',
          routes: <RouteBase>[
            GoRoute(
              path: '/passenger-info',
              builder: (_, _) => PassengerInformationPage(args: directArgs),
            ),
            GoRoute(
              path: RoutePath.addSavedPassenger,
              builder: (BuildContext context, _) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const Key('mock_done_add_saved'),
                    onPressed: () => context.pop(),
                    child: const Text('Done'),
                  ),
                ),
              ),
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

        await tester.ensureVisible(
          find.byKey(const Key('passenger_slot_2_select_saved_button')),
        );
        await tester.tap(
          find.byKey(const Key('passenger_slot_2_select_saved_button')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('saved_passenger_picker_add_new_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('mock_done_add_saved')), findsOneWidget);
        await tester.tap(find.byKey(const Key('mock_done_add_saved')));
        await tester.pumpAndSettle();

        verify(
          () => passengerInfoBloc.add(
            const PassengerInfoSavedPassengersReloadRequested(),
          ),
        ).called(1);
      },
    );

    testWidgets(
      'guest booking hides Saved Passengers, accepts shared mobile numbers, and displays inline field validation errors',
      (WidgetTester tester) async {
        final stateWithErrors = buildGuestLoadedState(
          slotErrors: const <int, Failure>{
            1: Failure(
              type: FailureType.validation,
              code: 'full_name_required',
            ),
            2: Failure(type: FailureType.validation, code: 'mobile_invalid'),
          },
          submissionFailure: const Failure(
            type: FailureType.validation,
            code: 'passenger_info_required',
          ),
        );
        when(() => passengerInfoBloc.state).thenReturn(stateWithErrors);

        await pumpPage(tester);

        expect(
          find.byKey(const Key('passenger_slot_1_select_saved_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('passenger_slot_2_select_saved_button')),
          findsNothing,
        );
        expect(find.byKey(const Key('passenger_info_error_banner')), findsOneWidget);
        expect(find.text('Please enter your full name.'), findsOneWidget);
        expect(
          find.text('Please enter a valid phone number.'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('passenger_slot_1_name_field')),
          'Karim Mia',
        );
        await tester.enterText(
          find.byKey(const Key('passenger_slot_1_mobile_field')),
          '01712345678',
        );
        await tester.enterText(
          find.byKey(const Key('passenger_slot_2_mobile_field')),
          '01712345678',
        );
        await tester.pump();

        verify(
          () => passengerInfoBloc.add(
            const PassengerInfoGuestFieldChanged(
              passengerGroupIndex: 1,
              fullName: 'Karim Mia',
            ),
          ),
        ).called(1);
        verify(
          () => passengerInfoBloc.add(
            const PassengerInfoGuestFieldChanged(
              passengerGroupIndex: 1,
              mobile: '01712345678',
            ),
          ),
        ).called(1);
        verify(
          () => passengerInfoBloc.add(
            const PassengerInfoGuestFieldChanged(
              passengerGroupIndex: 2,
              mobile: '01712345678',
            ),
          ),
        ).called(1);
      },
    );

    testWidgets(
      'displays connecting journey leg seat labels and transfer hub info',
      (WidgetTester tester) async {
        final state = buildGuestLoadedState(
          args: connectingArgs,
          customSlots: const <PassengerSlotState>[
            PassengerSlotState(
              passengerGroupIndex: 1,
              passengerType: BookingPassengerType.adult,
              isReadOnly: false,
              leg1SeatId: 's1_1',
              leg1SeatNumber: 'B1',
              leg2SeatId: 's2_1',
              leg2SeatNumber: 'D1',
            ),
            PassengerSlotState(
              passengerGroupIndex: 2,
              passengerType: BookingPassengerType.adult,
              isReadOnly: false,
              leg1SeatId: 's1_2',
              leg1SeatNumber: 'C1',
              leg2SeatId: 's2_2',
              leg2SeatNumber: 'A2',
            ),
          ],
        );
        when(() => passengerInfoBloc.state).thenReturn(state);

        await pumpPage(tester, args: connectingArgs);

        expect(find.text('Dhaka → Bogura'), findsOneWidget);
        expect(find.textContaining('Rangpur Hub'), findsOneWidget);
        expect(find.text('Leg 1: B1 • Leg 2: D1'), findsOneWidget);
        expect(find.text('Leg 1: C1 • Leg 2: A2'), findsOneWidget);
      },
    );

    testWidgets(
      'dispatches PassengerInfoHoldRefreshRequested on AppLifecycleState.resumed',
      (WidgetTester tester) async {
        final state = buildGuestLoadedState();
        when(() => passengerInfoBloc.state).thenReturn(state);

        await pumpPage(tester);

        TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        verify(
          () => passengerInfoBloc.add(const PassengerInfoHoldRefreshRequested()),
        ).called(1);
      },
    );

    testWidgets(
      'renders holdExpired recovery view and navigates back to Seat Selection on Select Seats Again',
      (WidgetTester tester) async {
        final expiredState = PassengerInfoState(
          status: PassengerInfoStatus.holdExpired,
          args: directArgs,
          passengerBreakdown: directArgs.passengerBreakdown,
          fatalFailure: const Failure(
            type: FailureType.holdExpired,
            code: 'hold_expired',
          ),
        );
        when(() => passengerInfoBloc.state).thenReturn(expiredState);

        var poppedToSeats = false;
        final router = GoRouter(
          initialLocation: '/seats',
          routes: <RouteBase>[
            GoRoute(
              path: '/seats',
              builder: (BuildContext context, _) => Scaffold(
                body: ElevatedButton(
                  key: const Key('go_passenger_info'),
                  onPressed: () async {
                    final res = await context.push('/passenger-info');
                    if (res == true) {
                      poppedToSeats = true;
                    }
                  },
                  child: const Text('Go'),
                ),
              ),
            ),
            GoRoute(
              path: '/passenger-info',
              builder: (_, _) => PassengerInformationPage(args: directArgs),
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

        await tester.tap(find.byKey(const Key('go_passenger_info')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('passenger_info_hold_expired_view')),
          findsOneWidget,
        );
        expect(find.text('Seat Hold Expired'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('passenger_info_select_seats_again_button')),
        );
        await tester.pumpAndSettle();

        expect(poppedToSeats, isTrue);
        expect(find.byKey(const Key('go_passenger_info')), findsOneWidget);
      },
    );

    testWidgets(
      'Continue dispatches PassengerInfoContinueRequested, disables during submission, and invokes validated hook',
      (WidgetTester tester) async {
        final loaded = buildGuestLoadedState();
        final submitting = buildGuestLoadedState(isSubmitting: true);
        final validated = buildGuestLoadedState(
          status: PassengerInfoStatus.validated,
        );
        final controller = StreamController<PassengerInfoState>.broadcast();
        addTearDown(controller.close);
        when(() => passengerInfoBloc.state).thenReturn(loaded);
        when(() => passengerInfoBloc.stream).thenAnswer((_) => controller.stream);

        PassengerInfoState? capturedValidated;
        await pumpPage(
          tester,
          onContinueValidated: (PassengerInfoState state) {
            capturedValidated = state;
          },
        );

        await tester.tap(
          find.byKey(const Key('passenger_info_continue_button')),
        );
        await tester.pump();

        verify(
          () => passengerInfoBloc.add(const PassengerInfoContinueRequested()),
        ).called(1);

        when(() => passengerInfoBloc.state).thenReturn(submitting);
        controller.add(submitting);
        await tester.pump();
        final buttonDuringSubmit = tester.widget<ElevatedButton>(
          find.descendant(
            of: find.byKey(const Key('passenger_info_continue_button')),
            matching: find.byType(ElevatedButton),
          ),
        );
        expect(buttonDuringSubmit.onPressed, isNull);

        when(() => passengerInfoBloc.state).thenReturn(validated);
        controller.add(validated);
        await tester.pump();
        expect(capturedValidated?.status, PassengerInfoStatus.validated);
      },
    );

    testWidgets(
      'renders cleanly in Dark theme, Bangla locale, and across compact, landscape, and tablet viewports',
      (WidgetTester tester) async {
        final state = buildAuthLoadedState(draftRestored: true);
        when(() => passengerInfoBloc.state).thenReturn(state);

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
            find.byKey(const Key('passenger_info_continue_button')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('passenger_info_review_booking_button')),
            findsOneWidget,
          );
          expect(find.text('যাত্রীর বিবরণ'), findsWidgets);
        }
      },
    );

    testWidgets(
      'routes directly to Demo Payment on primary CTA and optionally to Booking Review when Review Booking is tapped',
      (WidgetTester tester) async {
        final validatedToPayment = buildGuestLoadedState(
          status: PassengerInfoStatus.validated,
        ).copyWith(
          validatedDestination: PassengerInfoNextDestination.payment,
          validatedPassengers: const <BookingDraftPassengerEntity>[
            BookingDraftPassengerEntity(
              passengerGroupIndex: 1,
              fullName: 'Arif Hasan',
              mobile: '+8801711111111',
            ),
            BookingDraftPassengerEntity(
              passengerGroupIndex: 2,
              fullName: 'Sara Hasan',
              mobile: '+8801811111111',
            ),
          ],
        );
        final validatedToReview = validatedToPayment.copyWith(
          validatedDestination: PassengerInfoNextDestination.review,
        );
        final loaded = buildGuestLoadedState();
        final controller = StreamController<PassengerInfoState>.broadcast();
        addTearDown(controller.close);
        when(() => passengerInfoBloc.state).thenReturn(loaded);
        when(() => passengerInfoBloc.stream).thenAnswer((_) => controller.stream);

        DemoPaymentArgs? pushedPaymentArgs;
        BookingReviewArgs? pushedReviewArgs;

        final router = GoRouter(
          initialLocation: RoutePath.passengerInfo,
          routes: <RouteBase>[
            GoRoute(
              path: RoutePath.passengerInfo,
              builder: (_, _) => PassengerInformationPage(args: directArgs),
            ),
            GoRoute(
              path: RoutePath.demoPayment,
              builder: (_, GoRouterState state) {
                pushedPaymentArgs = state.extra as DemoPaymentArgs?;
                return const Scaffold(
                  key: Key('stub_demo_payment'),
                  body: SizedBox.shrink(),
                );
              },
            ),
            GoRoute(
              path: RoutePath.bookingReview,
              builder: (_, GoRouterState state) {
                pushedReviewArgs = state.extra as BookingReviewArgs?;
                return const Scaffold(
                  key: Key('stub_booking_review'),
                  body: SizedBox.shrink(),
                );
              },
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

        // Tap optional Review Booking button -> dispatches review destination & navigates to BookingReview
        await tester.tap(
          find.byKey(const Key('passenger_info_review_booking_button')),
        );
        await tester.pump();
        verify(
          () => passengerInfoBloc.add(
            const PassengerInfoContinueRequested(
              destination: PassengerInfoNextDestination.review,
            ),
          ),
        ).called(1);

        when(() => passengerInfoBloc.state).thenReturn(validatedToReview);
        controller.add(validatedToReview);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('stub_booking_review')), findsOneWidget);
        expect(pushedReviewArgs?.passengers.length, 2);

        // Return to Passenger Details, then tap Proceed to Payment -> navigates directly to DemoPayment
        router.pop();
        await tester.pumpAndSettle();
        when(() => passengerInfoBloc.state).thenReturn(loaded);
        controller.add(loaded);
        await tester.pump();

        await tester.tap(
          find.byKey(const Key('passenger_info_continue_button')),
        );
        await tester.pump();
        verify(
          () => passengerInfoBloc.add(
            const PassengerInfoContinueRequested(
              destination: PassengerInfoNextDestination.payment,
            ),
          ),
        ).called(1);

        when(() => passengerInfoBloc.state).thenReturn(validatedToPayment);
        controller.add(validatedToPayment);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('stub_demo_payment')), findsOneWidget);
        expect(pushedPaymentArgs?.expectedTotalAmountMinor, 180000);
        expect(pushedPaymentArgs?.passengers.first.fullName, 'Arif Hasan');
      },
    );
  });
}
