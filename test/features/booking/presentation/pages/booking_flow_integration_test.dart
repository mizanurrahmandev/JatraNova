import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/domain/services/i_bus_layout_catalog.dart';
import 'package:jatra_nova/features/booking/presentation/pages/booking_review_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/bus_details_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/connection_details_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/passenger_information_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/seat_selection_page.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/payment/presentation/pages/demo_payment_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/e_ticket_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/my_tickets_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FixedBookingClock implements IBookingClock {
  _FixedBookingClock(this.nowUtcMsValue);

  int nowUtcMsValue;

  @override
  int nowUtcMs() => nowUtcMsValue;
}

class _FailFirstCatalog implements IBusLayoutCatalog {
  _FailFirstCatalog(this._delegate);

  final IBusLayoutCatalog _delegate;
  int resolveCallCount = 0;

  @override
  Future<Either<Failure, BusLayout>> resolveLayoutForCoachType(String busType) {
    resolveCallCount++;
    if (resolveCallCount == 1) {
      return Future<Either<Failure, BusLayout>>.value(
        const Left<Failure, BusLayout>(
          Failure(type: FailureType.validation, code: 'parse_invalid_json'),
        ),
      );
    }
    return _delegate.resolveLayoutForCoachType(busType);
  }
}

void main() {
  // Deterministic 00:30 AM local anchor (crosses UTC calendar date in UTC+6
  // without depending on the wall-clock time of the test runner).
  final fixedAnchorUtcMs = DateTime(
    2026,
    12,
    11,
    0,
    30,
  ).toUtc().millisecondsSinceEpoch;
  late _FixedBookingClock clock;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await getIt.reset();
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
      seedNowUtcMs: fixedAnchorUtcMs,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await configureInjection();
    clock = _FixedBookingClock(fixedAnchorUtcMs);
    await getIt.unregister<IBookingClock>();
    getIt.registerSingleton<IBookingClock>(clock);
    getIt<LocaleBloc>().add(const LocaleInitialized());
    getIt<ThemeBloc>().add(const ThemeInitialized());
    getIt<SessionBloc>().add(const SessionRestored());
  });

  tearDown(() async {
    rootBundle.clear();
    await getIt.reset();
    await AppDatabase.resetConfiguration();
  });

  void setViewport(
    WidgetTester tester, {
    Size size = const Size(1125, 2436),
    double dpr = 3.0,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> pumpToHome(
    WidgetTester tester, {
    Size size = const Size(1125, 2436),
    double dpr = 3.0,
  }) async {
    await getIt<IPreferencesService>().setOnboardingCompleted(true);
    setViewport(tester, size: size, dpr: dpr);

    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  }

  Future<void> settleAsync(WidgetTester tester, [int ms = 200]) async {
    await tester.pump();
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: ms)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> waitUntilSeatSelectionLoaded(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find
              .byKey(const Key('seat_selection_loading_view'))
              .evaluate()
              .isEmpty &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    if (find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
      fail(
        'Still showing CircularProgressIndicator after 2s: '
        'loadingView=${find.byKey(const Key('seat_selection_loading_view')).evaluate().length}, '
        'seatPage=${find.byType(SeatSelectionPage).evaluate().length}, '
        'busDetails=${find.byType(BusDetailsPage).evaluate().length}',
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> waitUntilPassengerInfoLoaded(WidgetTester tester) async {
    for (var i = 0; i < 60; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.byType(PassengerInformationPage).evaluate().isNotEmpty &&
          find
              .byKey(const Key('passenger_info_loading_view'))
              .evaluate()
              .isEmpty &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    if (find.byType(PassengerInformationPage).evaluate().isEmpty ||
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
      fail(
        'PassengerInformationPage did not finish loading within 3s: '
        'passengerPage=${find.byType(PassengerInformationPage).evaluate().length}, '
        'loadingView=${find.byKey(const Key('passenger_info_loading_view')).evaluate().length}, '
        'seatPage=${find.byType(SeatSelectionPage).evaluate().length}',
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> waitUntilBookingReviewLoaded(WidgetTester tester) async {
    for (var i = 0; i < 60; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.byType(BookingReviewPage).evaluate().isNotEmpty &&
          find
              .byKey(const Key('booking_review_loading_view'))
              .evaluate()
              .isEmpty &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    if (find.byType(BookingReviewPage).evaluate().isEmpty ||
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
      fail(
        'BookingReviewPage did not finish loading within 3s: '
        'reviewPage=${find.byType(BookingReviewPage).evaluate().length}, '
        'loadingView=${find.byKey(const Key('booking_review_loading_view')).evaluate().length}',
      );
    }
    await tester.pumpAndSettle();
  }

  group('Phase 2.4B Booking Flow Integration', () {
    testWidgets(
      'Direct Search Result navigates directly to SeatSelectionPage while Details action opens BusDetailsPage, acquiring hold and preserving countdown on Back nav',
      (WidgetTester tester) async {
        await pumpToHome(tester);

        // Search Dhaka -> Chattogram (Non-AC 2+2 Grid layout)
        await tester.tap(find.byKey(const Key('home_search_button')));
        await settleAsync(tester, 250);
        expect(find.byType(SearchResultsPage), findsOneWidget);

        // Optional Details action opens BusDetailsPage (with Ticket Flex info hidden by default)
        await tester.tap(
          find.byKey(const Key('search_result_details_trip_dac_cgp_d0')),
        );
        await settleAsync(tester, 250);
        expect(find.byType(BusDetailsPage), findsOneWidget);
        expect(find.text('Demo Coastal Non-AC'), findsOneWidget);
        expect(find.text('100% Demo Refund'), findsOneWidget);
        expect(
          find.byKey(const Key('bus_details_ticket_flex_checkbox')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('bus_details_ticket_flex_info_text')),
          findsNothing,
        );

        await tester.tap(
          find.byKey(const Key('bus_details_select_seats_button')),
        );
        await waitUntilSeatSelectionLoaded(tester);
        expect(find.byType(SeatSelectionPage), findsOneWidget);
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsNothing,
        );

        // Tap A2 -> countdown must NOT start before hold acquisition
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_A2')),
        );
        await tester.pump();
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsNothing,
        );

        // Confirm hold -> navigates directly to PassengerInformationPage with active timer
        await tester.tap(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
        );
        await waitUntilPassengerInfoLoaded(tester);
        expect(
          find.byKey(const Key('passenger_info_hold_timer_banner')),
          findsOneWidget,
        );

        // Return to SeatSelectionPage -> active hold & Continue CTA remain visible
        await tester.tap(
          find.byKey(const Key('passenger_info_back_button')),
        );
        await settleAsync(tester, 250);
        expect(find.byType(SeatSelectionPage), findsOneWidget);
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seat_selection_hold_confirmed_banner')),
          findsOneWidget,
        );

        // Read DB hold_expiry before back nav
        final firstHoldExpiry = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          final rows = await db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} = ?',
            whereArgs: const <Object?>['trip_dac_cgp_d0_seat_A2'],
          );
          return rows.first[TripSeatsCols.holdExpiry] as int?;
        }))!;

        // Back to BusDetailsPage -> return to SeatSelectionPage -> hold_expiry preserved (BK-04)
        await tester.tap(find.byKey(const Key('seat_selection_back_button')));
        await settleAsync(tester, 200);
        expect(find.byType(BusDetailsPage), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('bus_details_select_seats_button')),
        );
        await waitUntilSeatSelectionLoaded(tester);
        expect(find.byType(SeatSelectionPage), findsOneWidget);
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsOneWidget,
        );

        final secondHoldExpiry = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          final rows = await db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} = ?',
            whereArgs: const <Object?>['trip_dac_cgp_d0_seat_A2'],
          );
          return rows.first[TripSeatsCols.holdExpiry] as int?;
        }))!;
        expect(secondHoldExpiry, firstHoldExpiry);

        // Release Hold cleans up banner and SQLite status
        await tester.tap(
          find.byKey(const Key('seat_selection_release_hold_button')),
        );
        await settleAsync(tester, 250);
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Connecting Search Result (with infant) -> ConnectionDetailsPage -> SeatSelectionPage acquires atomic 2-leg hold',
      (WidgetTester tester) async {
        await pumpToHome(tester);

        // Set destination to Bogura and passengers to 2 Adults + 1 Infant (= 2 Seats, 1 Infant)
        await tester.tap(find.byKey(const Key('home_to_field')));
        await settleAsync(tester, 200);
        await tester.tap(find.byKey(const Key('city_tile_stop_bgr')));
        await settleAsync(tester, 200);

        await tester.tap(find.byKey(const Key('home_passengers_field')));
        await settleAsync(tester, 200);
        await tester.tap(find.byKey(const Key('adults_plus_button')));
        await tester.tap(find.byKey(const Key('infants_plus_button')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('passengers_apply_button')));
        await settleAsync(tester, 200);
        expect(find.text('2 Seats • 1 Infant'), findsOneWidget);

        await tester.tap(find.byKey(const Key('home_search_button')));
        await settleAsync(tester, 250);
        expect(find.byType(SearchResultsPage), findsOneWidget);
        expect(
          find.byKey(const Key('search_results_find_transit_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const Key('search_result_card_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
          ),
          findsNothing,
        );

        await tester.ensureVisible(
          find.byKey(const Key('search_results_find_transit_button')),
        );
        await tester.tap(
          find.byKey(const Key('search_results_find_transit_button')),
        );
        await settleAsync(tester, 300);

        await tester.ensureVisible(
          find.byKey(const Key('transit_search_button')),
        );
        await tester.tap(find.byKey(const Key('transit_search_button')));
        await settleAsync(tester, 300);
        expect(find.byType(SearchResultsPage), findsOneWidget);

        await tester.tap(
          find.byKey(
            const Key('search_result_details_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
          ),
        );
        await settleAsync(tester, 250);
        expect(find.byType(ConnectionDetailsPage), findsOneWidget);
        expect(find.text('Transit Details'), findsOneWidget);
        expect(find.text('2 Seats • 1 Infant'), findsOneWidget);
        expect(find.text('Transfer Point: Rangpur'), findsOneWidget);

        // Verify Transfer Point heading uses high-contrast onSurface in Dark Mode.
        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.dark));
        await settleAsync(tester, 200);
        final darkHubText = tester.widget<Text>(
          find.text('Transfer Point: Rangpur'),
        );
        expect(darkHubText.style?.color, AppTheme.dark.colorScheme.onSurface);
        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.light));
        await settleAsync(tester, 200);

        await tester.tap(
          find.byKey(const Key('connection_details_select_seats_button')),
        );
        await settleAsync(tester, 250);
        expect(find.byType(SeatSelectionPage), findsOneWidget);
        expect(find.text('Select 2 Seats'), findsOneWidget);
        expect(
          find.byKey(const Key('seat_selection_infants_badge')),
          findsOneWidget,
        );

        // Leg 1: pick B1 & C1 -> conditional Next: Leg 2 helper button appears
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_rnp_d0_seat_B1')),
        );
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_rnp_d0_seat_C1')),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('seat_selection_next_leg2_button')),
          findsOneWidget,
        );

        // Tap Next: Leg 2 helper button -> switches to Leg 2 without altering hold/selection
        await tester.tap(
          find.byKey(const Key('seat_selection_next_leg2_button')),
        );
        await settleAsync(tester, 100);
        expect(
          find.byKey(const Key('seat_selection_next_leg2_button')),
          findsNothing,
        );
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_rnp_bgr_d0_seat_D1')),
        );
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_rnp_bgr_d0_seat_A2')),
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
        );
        await waitUntilPassengerInfoLoaded(tester);

        expect(
          find.byKey(const Key('passenger_info_hold_timer_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('passenger_info_infants_badge')),
          findsOneWidget,
        );
        expect(find.textContaining('B1'), findsWidgets);
        expect(find.textContaining('D1'), findsWidgets);

        // Verify Leg 1 & Leg 2 holds and original expiry timestamp in SQLite.
        const heldConnectingIds = <String>[
          'trip_dac_rnp_d0_seat_B1',
          'trip_dac_rnp_d0_seat_C1',
          'trip_rnp_bgr_d0_seat_D1',
          'trip_rnp_bgr_d0_seat_A2',
        ];
        final initialHoldExpiries = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          final rows = await db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} IN (?, ?, ?, ?)',
            whereArgs: heldConnectingIds,
          );
          return <String, Map<String, Object?>>{
            for (final row in rows) row[TripSeatsCols.id] as String: row,
          };
        }))!;
        final initialExpiry =
            initialHoldExpiries['trip_dac_rnp_d0_seat_B1']![TripSeatsCols
                    .holdExpiry]
                as int?;
        expect(initialExpiry, isNotNull);
        for (final id in heldConnectingIds) {
          expect(initialHoldExpiries[id]![TripSeatsCols.status], 'held');
          expect(
            initialHoldExpiries[id]![TripSeatsCols.holdExpiry],
            initialExpiry,
          );
        }

        // Navigate back from PassengerInformationPage -> SeatSelectionPage -> ConnectionDetailsPage, advance clock 90s, and return.
        await tester.tap(find.byKey(const Key('passenger_info_back_button')));
        await settleAsync(tester, 250);
        await tester.tap(find.byKey(const Key('seat_selection_back_button')));
        await settleAsync(tester, 200);
        expect(find.byType(ConnectionDetailsPage), findsOneWidget);

        clock.nowUtcMsValue += 90000;

        await tester.tap(
          find.byKey(const Key('connection_details_select_seats_button')),
        );
        await settleAsync(tester, 250);
        expect(find.byType(SeatSelectionPage), findsOneWidget);
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsOneWidget,
        );
        // Remaining countdown must reflect elapsed 90s (~3:30), never reset to 5:00.
        expect(
          find.descendant(
            of: find.byKey(const Key('seat_selection_hold_timer_banner')),
            matching: find.textContaining(RegExp(r'\b3:(2[89]|30)\b')),
          ),
          findsOneWidget,
        );

        // SQLite hold_expiry must remain identical to the original expiry.
        final resumedHoldExpiries = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          final rows = await db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} IN (?, ?, ?, ?)',
            whereArgs: heldConnectingIds,
          );
          return <String, int?>{
            for (final row in rows)
              row[TripSeatsCols.id] as String:
                  row[TripSeatsCols.holdExpiry] as int?,
          };
        }))!;
        for (final id in heldConnectingIds) {
          expect(resumedHoldExpiries[id], initialExpiry);
        }

        // Verify Leg 1 & Leg 2 selections switch independently.
        expect(
          find.descendant(
            of: find.byKey(const Key('seat_selection_leg1_tab')),
            matching: find.textContaining('(2/2)'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('seat_selection_leg2_tab')));
        await settleAsync(tester, 100);
        expect(
          find.descendant(
            of: find.byKey(const Key('seat_selection_leg2_tab')),
            matching: find.textContaining('(2/2)'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('seat_selection_leg1_tab')));
        await settleAsync(tester, 100);

        // Release holds and verify SQLite + UI leave no stale selections or timers.
        await tester.tap(
          find.byKey(const Key('seat_selection_release_hold_button')),
        );
        await settleAsync(tester, 250);
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('seat_selection_leg1_tab')),
            matching: find.textContaining('(0/2)'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('seat_selection_leg2_tab')),
            matching: find.textContaining('(0/2)'),
          ),
          findsOneWidget,
        );

        final releasedRows = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          return db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} IN (?, ?, ?, ?)',
            whereArgs: heldConnectingIds,
          );
        }))!;
        for (final row in releasedRows) {
          expect(row[TripSeatsCols.status], 'available');
          expect(row[TripSeatsCols.holdExpiry], isNull);
        }
      },
    );

    testWidgets(
      'Multi-Deck Position Sleeper coach (Dhaka -> Sylhet) renders cleanly on 320x640 in EN/BN and Light/Dark without overflow',
      (WidgetTester tester) async {
        await pumpToHome(tester, size: const Size(320, 640), dpr: 1.0);

        await tester.tap(find.byKey(const Key('home_to_field')));
        await settleAsync(tester, 200);
        await tester.tap(find.byKey(const Key('city_tile_stop_zyl')));
        await settleAsync(tester, 200);

        await tester.tap(find.byKey(const Key('home_search_button')));
        await settleAsync(tester, 250);

        await tester.tap(
          find.byKey(const Key('search_result_card_trip_dac_zyl_d0')),
        );
        await waitUntilSeatSelectionLoaded(tester);
        expect(find.byType(SeatSelectionPage), findsOneWidget);
        expect(
          find.byKey(const Key('seat_layout_deck_tab_deck_lower')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seat_layout_deck_tab_deck_upper')),
          findsOneWidget,
        );

        // Switch to Upper Deck and verify Dark + Bangla without overflow
        await tester.tap(
          find.byKey(const Key('seat_layout_deck_tab_deck_upper')),
        );
        await tester.pump();
        getIt<LocaleBloc>().add(const LocaleChanged('bn'));
        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.dark));
        await settleAsync(tester, 350);
        await settleAsync(tester, 200);

        expect(find.text('দোতলা ডেক'), findsOneWidget);

        // Confirm hold on Upper Deck seat A3 and verify Dark hold-confirmed icon contrast.
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_zyl_d0_seat_A3')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
        );
        await waitUntilPassengerInfoLoaded(tester);
        expect(
          find.byKey(const Key('passenger_info_hold_timer_banner')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('passenger_info_back_button')),
        );
        await settleAsync(tester, 250);

        final holdCheckIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byKey(const Key('seat_selection_hold_confirmed_banner')),
            matching: find.byType(Icon),
          ),
        );
        expect(
          holdCheckIcon.color,
          AppTheme.dark.colorScheme.onPrimaryContainer,
        );

        await tester.tap(
          find.byKey(const Key('seat_selection_release_hold_button')),
        );
        await settleAsync(tester, 250);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Direct AC Business 2+1 (trip_dac_rjh_d0) resolves ac_business_2x1.json geometry, holds/releases SQLite seat, switches EN/BN, and follows ThemeMode.system brightness',
      (WidgetTester tester) async {
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await pumpToHome(tester);

        // Search Dhaka -> Rajshahi (AC Business 2+1 Grid layout)
        await tester.tap(find.byKey(const Key('home_to_field')));
        await settleAsync(tester, 200);
        await tester.tap(find.byKey(const Key('city_tile_stop_rjh')));
        await settleAsync(tester, 200);

        await tester.tap(find.byKey(const Key('home_search_button')));
        await settleAsync(tester, 250);
        expect(find.byType(SearchResultsPage), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('search_result_card_trip_dac_rjh_d0')),
        );
        await waitUntilSeatSelectionLoaded(tester);
        expect(find.byType(SeatSelectionPage), findsOneWidget);

        // Verify 2+1 geometry from ac_business_2x1.json:
        // Row 1 has A1 (left), B1 (left-center), aisle+empty gap, C1 (right),
        // while back row 4 has A4..D4.
        final a1Box = tester.getRect(
          find.byKey(const Key('seat_tile_trip_dac_rjh_d0_seat_A1')),
        );
        final b1Box = tester.getRect(
          find.byKey(const Key('seat_tile_trip_dac_rjh_d0_seat_B1')),
        );
        final c1Box = tester.getRect(
          find.byKey(const Key('seat_tile_trip_dac_rjh_d0_seat_C1')),
        );
        expect(b1Box.left, greaterThan(a1Box.right));
        expect(c1Box.left - b1Box.right, greaterThan(b1Box.left - a1Box.right));
        expect(
          find.byKey(const Key('seat_tile_trip_dac_rjh_d0_seat_D4')),
          findsOneWidget,
        );

        // Acquire hold on B1 and verify SQLite state.
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_rjh_d0_seat_B1')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
        );
        await waitUntilPassengerInfoLoaded(tester);
        expect(
          find.byKey(const Key('passenger_info_hold_timer_banner')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('passenger_info_back_button')));
        await settleAsync(tester, 250);
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsOneWidget,
        );

        final heldRow = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          final rows = await db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} = ?',
            whereArgs: const <Object?>['trip_dac_rjh_d0_seat_B1'],
          );
          return rows.first;
        }))!;
        expect(heldRow[TripSeatsCols.status], 'held');
        expect(heldRow[TripSeatsCols.holdExpiry], isNotNull);

        // Verify EN -> BN -> EN localization labels on SeatSelectionPage.
        expect(find.text('Select 1 Seat'), findsOneWidget);
        getIt<LocaleBloc>().add(const LocaleChanged('bn'));
        await settleAsync(tester, 200);
        expect(find.text('১টি আসন নির্বাচন করুন'), findsOneWidget);
        getIt<LocaleBloc>().add(const LocaleChanged('en'));
        await settleAsync(tester, 200);
        expect(find.text('Select 1 Seat'), findsOneWidget);

        // Verify ThemeMode.system reacts to platform brightness changes.
        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.system));
        await settleAsync(tester, 150);

        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await settleAsync(tester, 200);
        final darkTheme = Theme.of(
          tester.element(find.byKey(const Key('seat_selection_scroll_view'))),
        );
        expect(darkTheme.brightness, Brightness.dark);
        expect(
          darkTheme.scaffoldBackgroundColor,
          AppTheme.dark.scaffoldBackgroundColor,
        );

        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        await settleAsync(tester, 200);
        final lightTheme = Theme.of(
          tester.element(find.byKey(const Key('seat_selection_scroll_view'))),
        );
        expect(lightTheme.brightness, Brightness.light);
        expect(
          lightTheme.scaffoldBackgroundColor,
          AppTheme.light.scaffoldBackgroundColor,
        );

        // Release hold and verify SQLite returns seat to available.
        await tester.tap(
          find.byKey(const Key('seat_selection_release_hold_button')),
        );
        await settleAsync(tester, 250);
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsNothing,
        );

        final releasedRow = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          final rows = await db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} = ?',
            whereArgs: const <Object?>['trip_dac_rjh_d0_seat_B1'],
          );
          return rows.first;
        }))!;
        expect(releasedRow[TripSeatsCols.status], 'available');
        expect(releasedRow[TripSeatsCols.holdExpiry], isNull);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Fail-closed catalog failure renders ErrorView with zero bookable seats and recovers on Retry',
      (WidgetTester tester) async {
        final realCatalog = getIt<IBusLayoutCatalog>();
        final controlledCatalog = _FailFirstCatalog(realCatalog);
        await getIt.unregister<IBusLayoutCatalog>();
        getIt.registerSingleton<IBusLayoutCatalog>(controlledCatalog);

        await pumpToHome(tester);

        await tester.tap(find.byKey(const Key('home_search_button')));
        await settleAsync(tester, 250);
        expect(find.byType(SearchResultsPage), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('search_result_card_trip_dac_cgp_d0')),
        );
        await waitUntilSeatSelectionLoaded(tester);
        expect(find.byType(SeatSelectionPage), findsOneWidget);

        // First attempt failed -> ErrorView shown, zero seats or hold controls rendered.
        expect(controlledCatalog.resolveCallCount, 1);
        expect(
          find.byKey(const Key('seat_selection_error_view')),
          findsOneWidget,
        );
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget.key is ValueKey<String> &&
                (widget.key! as ValueKey<String>).value.startsWith(
                  'seat_tile_',
                ),
          ),
          findsNothing,
        );
        expect(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
          findsNothing,
        );

        // Retry triggers fresh load and renders valid JSON layout.
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('seat_selection_error_view')),
            matching: find.text('Retry'),
          ),
        );
        await waitUntilSeatSelectionLoaded(tester);

        expect(controlledCatalog.resolveCallCount, 2);
        expect(
          find.byKey(const Key('seat_selection_error_view')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_A2')),
          findsOneWidget,
        );

        // Hold acquisition & release remain consistent after recovery.
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_A2')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
        );
        await waitUntilPassengerInfoLoaded(tester);
        expect(
          find.byKey(const Key('passenger_info_hold_timer_banner')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('passenger_info_back_button')),
        );
        await settleAsync(tester, 250);
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('seat_selection_release_hold_button')),
        );
        await settleAsync(tester, 250);
        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'End-to-end Guest SeatSelection -> PassengerInfo -> BookingReview -> Back preservation -> Expired Proceed recovery',
      (WidgetTester tester) async {
        await pumpToHome(tester);

        await tester.tap(find.byKey(const Key('home_search_button')));
        await settleAsync(tester, 250);
        await tester.tap(
          find.byKey(const Key('search_result_card_trip_dac_cgp_d0')),
        );
        await waitUntilSeatSelectionLoaded(tester);

        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_A2')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
        );
        await waitUntilPassengerInfoLoaded(tester);

        // Fill guest passenger 1 and continue to BookingReviewPage
        await tester.enterText(
          find.byKey(const Key('passenger_slot_1_name_field')),
          'Tariq Mahmud',
        );
        await tester.enterText(
          find.byKey(const Key('passenger_slot_1_mobile_field')),
          '01755555555',
        );
        await settleAsync(tester, 150);

        await tester.tap(
          find.byKey(const Key('passenger_info_review_booking_button')),
        );
        await waitUntilBookingReviewLoaded(tester);

        expect(find.byType(BookingReviewPage), findsOneWidget);
        expect(find.text('Tariq Mahmud'), findsOneWidget);
        expect(find.textContaining('01755555555'), findsOneWidget);
        expect(find.textContaining('A2'), findsWidgets);
        expect(
          find.byKey(const Key('booking_review_hold_timer_banner')),
          findsOneWidget,
        );

        // Record authoritative hold_expiry before Back navigation
        final initialHoldExpiry = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          final rows = await db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} = ?',
            whereArgs: const <Object?>['trip_dac_cgp_d0_seat_A2'],
          );
          return rows.first[TripSeatsCols.holdExpiry] as int?;
        }))!;

        // Back to PassengerInformationPage preserves entered passenger fields
        await tester.tap(find.byKey(const Key('booking_review_back_button')));
        await settleAsync(tester, 250);
        expect(find.text('Tariq Mahmud'), findsOneWidget);
        expect(find.text('01755555555'), findsOneWidget);

        // Advance clock by 60s and return to BookingReviewPage -> hold_expiry preserved
        clock.nowUtcMsValue += 60000;
        await tester.tap(
          find.byKey(const Key('passenger_info_review_booking_button')),
        );
        await waitUntilBookingReviewLoaded(tester);

        final secondHoldExpiry = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          final rows = await db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} = ?',
            whereArgs: const <Object?>['trip_dac_cgp_d0_seat_A2'],
          );
          return rows.first[TripSeatsCols.holdExpiry] as int?;
        }))!;
        expect(secondHoldExpiry, initialHoldExpiry);
        expect(
          find.descendant(
            of: find.byKey(const Key('booking_review_hold_timer_banner')),
            matching: find.textContaining(RegExp(r'\b3:59\b|\b4:00\b')),
          ),
          findsOneWidget,
        );

        // Advance past 5-minute TTL -> Proceed fails closed & Select Seats Again returns to SeatSelectionPage
        clock.nowUtcMsValue += 300000;
        await tester.tap(find.byKey(const Key('booking_review_proceed_button')));
        await settleAsync(tester, 250);
        expect(
          find.byKey(const Key('booking_review_hold_expired_view')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('booking_review_select_seats_again_button')),
        );
        await settleAsync(tester, 250);
        expect(find.byType(SeatSelectionPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Step 5 end-to-end: BookingReview -> DemoPayment Failed -> Try Again -> Confirmed -> MyTickets',
      (WidgetTester tester) async {
        FlutterSecureStorage.setMockInitialValues(<String, String>{});
        await pumpToHome(tester);

        await tester.tap(find.byKey(const Key('home_search_button')));
        await settleAsync(tester, 250);
        await tester.tap(
          find.byKey(const Key('search_result_card_trip_dac_cgp_d0')),
        );
        await waitUntilSeatSelectionLoaded(tester);

        await tester.ensureVisible(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_A2')),
        );
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_A2')),
        );
        await settleAsync(tester, 150);

        await tester.tap(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
        );
        await waitUntilPassengerInfoLoaded(tester);

        await tester.enterText(
          find.byKey(const Key('passenger_slot_1_name_field')),
          'Tariq Mahmud',
        );
        await tester.enterText(
          find.byKey(const Key('passenger_slot_1_mobile_field')),
          '01755555555',
        );
        await settleAsync(tester, 150);

        await tester.tap(
          find.byKey(const Key('passenger_info_review_booking_button')),
        );
        await waitUntilBookingReviewLoaded(tester);

        // Helper to wait until the target view renders without an active spinner.
        Future<void> waitUntilVisibleAndSettled(
          Finder targetFinder,
          String label,
        ) async {
          for (var i = 0; i < 60; i++) {
            await tester.pump();
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)),
            );
            await tester.pump();
            if (targetFinder.evaluate().isNotEmpty &&
                find.byType(CircularProgressIndicator).evaluate().isEmpty) {
              break;
            }
          }
          if (targetFinder.evaluate().isEmpty ||
              find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
            fail(
              '$label did not settle within 3s: '
              'target=${targetFinder.evaluate().length}, '
              'spinners=${find.byType(CircularProgressIndicator).evaluate().length}',
            );
          }
          await tester.pumpAndSettle();
        }

        // Proceed to Demo Payment
        await tester.tap(find.byKey(const Key('booking_review_proceed_button')));
        await waitUntilVisibleAndSettled(
          find.byKey(const Key('demo_payment_notice_banner')),
          'DemoPaymentSelectionView',
        );

        expect(find.byType(DemoPaymentPage), findsOneWidget);
        expect(find.byKey(const Key('demo_payment_notice_banner')), findsOneWidget);

        // First attempt: Failed simulation preserves seat hold
        await tester.ensureVisible(find.byKey(const Key('demo_outcome_failed')));
        await tester.tap(find.byKey(const Key('demo_outcome_failed')));
        await settleAsync(tester, 100);

        await tester.tap(find.byKey(const Key('demo_payment_confirm_button')));
        await waitUntilVisibleAndSettled(
          find.byKey(const Key('demo_payment_failed_view')),
          'DemoPaymentFailedView',
        );
        expect(find.byKey(const Key('demo_payment_failed_view')), findsOneWidget);

        final holdStatusAfterFail = await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          final rows = await db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} = ?',
            whereArgs: const <Object?>['trip_dac_cgp_d0_seat_A2'],
          );
          return rows.single[TripSeatsCols.status];
        });
        expect(holdStatusAfterFail, 'held');

        // Retry with Card + Success
        await tester.ensureVisible(
          find.byKey(const Key('demo_payment_try_again_button')),
        );
        await tester.tap(find.byKey(const Key('demo_payment_try_again_button')));
        await waitUntilVisibleAndSettled(
          find.byKey(const Key('demo_payment_notice_banner')),
          'DemoPaymentRetryReadyView',
        );
        await tester.ensureVisible(find.byKey(const Key('payment_method_card')));
        await tester.tap(find.byKey(const Key('payment_method_card')));
        await settleAsync(tester, 100);
        await tester.tap(find.byKey(const Key('demo_payment_confirm_button')));
        await waitUntilVisibleAndSettled(
          find.byKey(const Key('demo_payment_success_view')),
          'DemoPaymentSuccessView',
        );

        expect(find.byKey(const Key('demo_payment_success_view')), findsOneWidget);
        expect(
          find.byKey(const Key('demo_payment_committed_booking_number')),
          findsOneWidget,
        );
        expect(find.textContaining('TKT-'), findsWidgets);

        final dbVerify = await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          final seatRows = await db.query(
            DbTables.tripSeats,
            where: '${TripSeatsCols.id} = ?',
            whereArgs: const <Object?>['trip_dac_cgp_d0_seat_A2'],
          );
          final ticketRows = await db.query(DbTables.tickets);
          final qrRows = await db.query(DbTables.ticketQrTokens);
          return <String, Object?>{
            'seatStatus': seatRows.single[TripSeatsCols.status],
            'qrCount': qrRows.length,
            'tokenHash': qrRows.single[TicketQrTokensCols.tokenHash],
            'ticketNumber': ticketRows.single[TicketsCols.ticketNumber],
          };
        });
        expect(dbVerify?['seatStatus'], 'booked');
        expect(dbVerify?['qrCount'], 1);
        final issuedTicketNumber = dbVerify!['ticketNumber']! as String;
        final initialTokenHash = dbVerify['tokenHash']! as String;

        // Open E-Ticket from Demo Payment Success
        await tester.ensureVisible(
          find.byKey(const Key('demo_payment_view_e_ticket_button')),
        );
        await tester.tap(
          find.byKey(const Key('demo_payment_view_e_ticket_button')),
        );
        await waitUntilVisibleAndSettled(
          find.byKey(const Key('e_ticket_qr_custom_paint')),
          'ETicketFromPayment',
        );
        expect(find.byType(ETicketPage), findsOneWidget);
        expect(find.byKey(const Key('e_ticket_qr_custom_paint')), findsOneWidget);
        expect(find.textContaining(issuedTicketNumber), findsWidgets);

        // Back returns to Demo Payment Success without recreating QR token
        await tester.tap(find.byKey(const Key('e_ticket_back_button')));
        await settleAsync(tester, 200);
        expect(find.byType(DemoPaymentPage), findsOneWidget);

        // Navigate to My Tickets, look up the guest ticket, and reopen E-Ticket
        await tester.ensureVisible(
          find.byKey(const Key('demo_payment_go_to_tickets_button')),
        );
        await tester.tap(
          find.byKey(const Key('demo_payment_go_to_tickets_button')),
        );
        await settleAsync(tester, 250);
        expect(find.byType(MyTicketsPage), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          issuedTicketNumber,
        );
        await tester.enterText(
          find.byKey(const Key('my_tickets_mobile_field')),
          '01755555555',
        );
        await tester.tap(find.byKey(const Key('my_tickets_lookup_button')));
        await waitUntilVisibleAndSettled(
          find.byKey(const Key('my_tickets_view_e_ticket_button')),
          'GuestTicketLookupFound',
        );
        await tester.ensureVisible(
          find.byKey(const Key('my_tickets_view_e_ticket_button')),
        );
        await tester.tap(
          find.byKey(const Key('my_tickets_view_e_ticket_button')),
        );
        await waitUntilVisibleAndSettled(
          find.byKey(const Key('e_ticket_qr_custom_paint')),
          'ETicketReopenedFromMyTickets',
        );
        expect(find.byType(ETicketPage), findsOneWidget);
        expect(find.byKey(const Key('e_ticket_qr_custom_paint')), findsOneWidget);

        final qrRowsAfterReopen = await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          return db.query(DbTables.ticketQrTokens);
        });
        expect(qrRowsAfterReopen?.length, 1);
        expect(qrRowsAfterReopen?.single[TicketQrTokensCols.tokenHash], initialTokenHash);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Streamlined flow: SearchResults -> SeatSelection -> PassengerInfo -> DemoPayment refreshes summary after back-nav seat & passenger updates',
      (WidgetTester tester) async {
        await pumpToHome(tester);

        await tester.tap(find.byKey(const Key('home_search_button')));
        await settleAsync(tester, 250);

        // Default card tap skips BusDetailsPage and lands directly on SeatSelectionPage.
        await tester.tap(
          find.byKey(const Key('search_result_card_trip_dac_cgp_d0')),
        );
        await waitUntilSeatSelectionLoaded(tester);
        expect(find.byType(BusDetailsPage), findsNothing);
        expect(find.byType(SeatSelectionPage), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_A2')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
        );
        await waitUntilPassengerInfoLoaded(tester);

        // Fill passenger details and proceed directly to DemoPayment (skipping BookingReview).
        await tester.enterText(
          find.byKey(const Key('passenger_slot_1_name_field')),
          'Tariq Mahmud',
        );
        await tester.enterText(
          find.byKey(const Key('passenger_slot_1_mobile_field')),
          '01755555555',
        );
        await settleAsync(tester, 150);

        Future<void> waitUntilVisibleAndSettled(
          Finder targetFinder,
          String label,
        ) async {
          for (var i = 0; i < 60; i++) {
            await tester.pump();
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)),
            );
            await tester.pump();
            if (targetFinder.evaluate().isNotEmpty &&
                find.byType(CircularProgressIndicator).evaluate().isEmpty) {
              break;
            }
          }
          if (targetFinder.evaluate().isEmpty ||
              find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
            fail(
              '$label did not settle within 3s: '
              'target=${targetFinder.evaluate().length}, '
              'spinners=${find.byType(CircularProgressIndicator).evaluate().length}',
            );
          }
          await tester.pumpAndSettle();
        }

        await tester.tap(
          find.byKey(const Key('passenger_info_continue_button')),
        );
        await waitUntilVisibleAndSettled(
          find.byKey(const Key('demo_payment_notice_banner')),
          'InitialDemoPayment',
        );
        expect(find.byType(BookingReviewPage), findsNothing);
        expect(find.byType(DemoPaymentPage), findsOneWidget);
        expect(find.byKey(const Key('demo_payment_summary_card')), findsOneWidget);
        expect(find.textContaining('A2'), findsWidgets);
        expect(find.textContaining('Tariq Mahmud'), findsWidgets);
        expect(find.text('৳750'), findsOneWidget);

        // Navigate back to PassengerDetails -> SeatSelection, switch seat to B1, update passenger name.
        await tester.tap(find.byKey(const Key('demo_payment_back_button')));
        await waitUntilPassengerInfoLoaded(tester);
        expect(find.byType(PassengerInformationPage), findsOneWidget);

        await tester.tap(find.byKey(const Key('passenger_info_back_button')));
        await waitUntilSeatSelectionLoaded(tester);
        expect(find.byType(SeatSelectionPage), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_A2')),
        );
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_A2')),
        );
        await tester.ensureVisible(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_B1')),
        );
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_cgp_d0_seat_B1')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
        );
        await waitUntilPassengerInfoLoaded(tester);

        await tester.enterText(
          find.byKey(const Key('passenger_slot_1_name_field')),
          'Arif Hasan',
        );
        await settleAsync(tester, 150);

        await tester.tap(
          find.byKey(const Key('passenger_info_continue_button')),
        );
        await waitUntilVisibleAndSettled(
          find.byKey(const Key('demo_payment_notice_banner')),
          'UpdatedDemoPayment',
        );

        expect(find.byType(DemoPaymentPage), findsOneWidget);
        expect(find.textContaining('B1'), findsWidgets);
        expect(find.textContaining('Arif Hasan'), findsWidgets);
        expect(find.textContaining('Tariq Mahmud'), findsNothing);
        expect(find.text('৳750'), findsOneWidget);
      },
    );
  });
}
