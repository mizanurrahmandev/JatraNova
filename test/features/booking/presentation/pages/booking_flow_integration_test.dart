import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/booking/presentation/pages/bus_details_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/connection_details_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/seat_selection_page.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await getIt.reset();
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await configureInjection();
    getIt<LocaleBloc>().add(const LocaleInitialized());
    getIt<ThemeBloc>().add(const ThemeInitialized());
    getIt<SessionBloc>().add(const SessionRestored());
  });

  tearDown(() async {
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

  group('Phase 2.4B Booking Flow Integration', () {
    testWidgets(
      'Direct Search Result -> BusDetailsPage -> SeatSelectionPage acquires hold, preserves countdown on Back nav, and releases hold',
      (WidgetTester tester) async {
        await pumpToHome(tester);

        // Search Dhaka -> Chattogram (Non-AC 2+2 Grid layout)
        await tester.tap(find.byKey(const Key('home_search_button')));
        await settleAsync(tester, 250);
        expect(find.byType(SearchResultsPage), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('search_result_card_trip_dac_cgp_d0')),
        );
        await settleAsync(tester, 250);
        expect(find.byType(BusDetailsPage), findsOneWidget);
        expect(find.text('Demo Coastal Non-AC'), findsOneWidget);
        expect(find.text('100% Demo Refund'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('bus_details_select_seats_button')),
        );
        await settleAsync(tester, 250);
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

        // Confirm hold -> timer starts and Passenger Information placeholder notice shows
        await tester.tap(
          find.byKey(const Key('seat_selection_confirm_hold_button')),
        );
        await settleAsync(tester, 250);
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
        await settleAsync(tester, 250);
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

        await tester.tap(
          find.byKey(
            const Key('search_result_card_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
          ),
        );
        await settleAsync(tester, 250);
        expect(find.byType(ConnectionDetailsPage), findsOneWidget);
        expect(find.text('2 Seats • 1 Infant'), findsOneWidget);
        expect(find.text('Transfer Hub: Rangpur'), findsOneWidget);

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

        // Leg 1: pick B1 & C1
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_rnp_d0_seat_B1')),
        );
        await tester.tap(
          find.byKey(const Key('seat_tile_trip_dac_rnp_d0_seat_C1')),
        );
        await tester.pump();

        // Switch to Leg 2: pick D1 & A2
        await tester.tap(find.byKey(const Key('seat_selection_leg2_tab')));
        await settleAsync(tester, 100);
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
        await settleAsync(tester, 250);

        expect(
          find.byKey(const Key('seat_selection_hold_timer_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seat_selection_hold_confirmed_banner')),
          findsOneWidget,
        );

        // Release holds before test finishes to clean timers safely
        await tester.tap(
          find.byKey(const Key('seat_selection_release_hold_button')),
        );
        await settleAsync(tester, 250);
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
        await settleAsync(tester, 250);
        expect(find.byType(BusDetailsPage), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(
          find.byKey(const Key('bus_details_select_seats_button')),
        );
        await settleAsync(tester, 250);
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
        expect(tester.takeException(), isNull);
      },
    );
  });
}
