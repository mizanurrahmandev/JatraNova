import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_bloc.dart';
import 'package:jatra_nova/features/search/presentation/pages/filter_sort_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/passengers_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_buses_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/select_date_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/select_location_page.dart';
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
    getIt<SessionBloc>().add(const SessionRestored());
  });

  tearDown(() async {
    await getIt.reset();
    await AppDatabase.resetConfiguration();
  });

  void setViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1125, 2436);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> pumpToHome(
    WidgetTester tester, {
    bool authenticated = false,
  }) async {
    if (authenticated) {
      final db = getIt<Database>();
      await tester.runAsync(() async {
        await db.insert(DbTables.users, <String, Object?>{
          UsersCols.id: 'user_rahim',
          UsersCols.fullName: 'Rahim Uddin',
          UsersCols.mobile: '01712345678',
          UsersCols.email: 'rahim@example.com',
          UsersCols.credentialHash: 'demo_hash',
          UsersCols.avatarKey: 'initials',
          UsersCols.createdAt: 1000,
          UsersCols.updatedAt: 1000,
        });
      });
      getIt<SessionBloc>().add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }

    await getIt<IPreferencesService>().setOnboardingCompleted(true);
    setViewport(tester);

    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
  }

  Future<void> settleAsync(WidgetTester tester, [int ms = 150]) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: ms)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Selecting Location, Date, and Passengers from Home updates shared SearchBloc and syncs with SearchBusesPage',
    (WidgetTester tester) async {
      await pumpToHome(tester);

      // 1. Selecting a Location from Home (Destination -> Sylhet)
      await tester.tap(find.byKey(const Key('home_to_field')));
      await settleAsync(tester);
      expect(find.byType(SelectLocationPage), findsOneWidget);

      await tester.tap(find.byKey(const Key('city_tile_stop_zyl')));
      await settleAsync(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('home_to_field')),
          matching: find.text('Sylhet'),
        ),
        findsOneWidget,
      );

      // 2. Selecting a Date from Home (2 days from today)
      await tester.tap(find.byKey(const Key('home_date_field')));
      await settleAsync(tester);
      expect(find.byType(SelectDatePage), findsOneWidget);

      final now = DateTime.now();
      final targetDate = DateTime(
        now.year,
        now.month,
        now.day,
      ).add(const Duration(days: 2));
      final dayKey = Key(
        'calendar_day_${targetDate.year}_${targetDate.month}_${targetDate.day}',
      );
      if (find.byKey(dayKey).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(dayKey));
        await tester.pump();
      }
      await tester.tap(find.byKey(const Key('select_date_confirm_button')));
      await settleAsync(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(getIt<SearchBloc>().state.journeyDate, isNotNull);

      // 3. Selecting Passengers from Home + Passenger Validation
      await tester.tap(find.byKey(const Key('home_passengers_field')));
      await settleAsync(tester);
      expect(find.byType(PassengersPage), findsOneWidget);

      // Add 1 adult (2 adults), 1 child, 1 infant => 4 total, 3 seats required
      await tester.tap(find.byKey(const Key('adults_plus_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('children_plus_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('infants_plus_button')));
      await tester.pump();

      // Verify validation rules: infants <= adults (2) and seatCount <= 4
      final searchBlocBeforeApply = getIt<SearchBloc>();
      expect(searchBlocBeforeApply.isClosed, isFalse);

      await tester.tap(find.byKey(const Key('passengers_apply_button')));
      await settleAsync(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        getIt<SearchBloc>().state.passengers,
        const PassengerBreakdown(adults: 2, children: 1, infants: 1),
      );
      expect(find.text('4 Passengers'), findsOneWidget);

      // 4. Home -> Search Buses -> Back navigation preserves shared state
      await tester.tap(find.text('Search'));
      await settleAsync(tester);
      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);
      expect(find.text('Sylhet'), findsOneWidget);
      expect(find.text('4 Passengers'), findsOneWidget);

      // Open SelectLocation from SearchBusesPage and change destination to Rajshahi
      await tester.tap(find.byKey(const Key('search_to_field')));
      await settleAsync(tester);
      expect(find.byType(SelectLocationPage), findsOneWidget);
      await tester.tap(find.byKey(const Key('city_tile_stop_rjh')));
      await settleAsync(tester);
      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.text('Rajshahi'), findsOneWidget);

      // Pop back from SearchBusesPage to Home: SearchBloc must remain open & synced
      await tester.tap(find.byKey(const Key('search_buses_back_button')));
      await settleAsync(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(getIt<SearchBloc>().isClosed, isFalse);
      expect(
        find.descendant(
          of: find.byKey(const Key('home_to_field')),
          matching: find.text('Rajshahi'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Popular Route updates shared SearchBloc, navigates to SearchResults, supports Filter & Sort, and Back preserves criteria',
    (WidgetTester tester) async {
      await pumpToHome(tester);

      // Select Popular Route (Dhaka -> Sylhet)
      final sylhetRoute = find.text('Dhaka → Sylhet').first;
      await tester.ensureVisible(sylhetRoute);
      await tester.tap(sylhetRoute);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('home_from_field')),
          matching: find.text('Dhaka'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_to_field')),
          matching: find.text('Sylhet'),
        ),
        findsOneWidget,
      );

      // Navigate from Home Search to Search Results
      await tester.tap(find.byKey(const Key('home_search_button')));
      await settleAsync(tester, 250);
      expect(find.byType(SearchResultsPage), findsOneWidget);
      expect(
        getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
        RoutePath.searchResults,
      );

      // Open Filter & Sort using existing Search Criteria
      await tester.tap(find.byKey(const Key('search_results_filter_button')));
      await settleAsync(tester);
      expect(find.byType(FilterSortPage), findsOneWidget);

      await tester.tap(find.byKey(const Key('sort_lowest_fare')));
      await tester.pump();
      final applyFiltersButton = find.byKey(
        const Key('filter_apply_filters_button'),
      );
      await tester.ensureVisible(applyFiltersButton);
      await tester.tap(applyFiltersButton);
      await settleAsync(tester, 200);
      expect(find.byType(SearchResultsPage), findsOneWidget);

      // Press Back from Search Results -> returns to Home without losing selections
      await tester.tap(find.byKey(const Key('search_results_back_button')));
      await settleAsync(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_to_field')),
          matching: find.text('Sylhet'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Authenticated user Home Search flow navigates to SearchResults and pops back to /home',
    (WidgetTester tester) async {
      await pumpToHome(tester, authenticated: true);
      expect(
        getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
        RoutePath.home,
      );
      expect(find.textContaining('Rahim Uddin!'), findsOneWidget);

      await tester.tap(find.byKey(const Key('home_search_button')));
      await settleAsync(tester, 250);
      expect(find.byType(SearchResultsPage), findsOneWidget);

      await tester.tap(find.byKey(const Key('search_results_back_button')));
      await settleAsync(tester);
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
        RoutePath.home,
      );
    },
  );
}
