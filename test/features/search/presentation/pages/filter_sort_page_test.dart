import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_search_buses_usecase.dart';
import 'package:jatra_nova/features/search/presentation/pages/filter_sort_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockSearchBusesUsecase extends Mock implements ISearchBusesUsecase {}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    registerFallbackValue(SearchJourneyMode.direct);
    registerFallbackValue(
      SearchCriteria(
        originStop: const StopEntity(
          id: 'stop_dac',
          cityCode: 'DAC',
          name: 'Dhaka',
          isPopular: true,
          isTransferHub: false,
        ),
        destinationStop: const StopEntity(
          id: 'stop_cgp',
          cityCode: 'CGP',
          name: 'Chattogram',
          isPopular: true,
          isTransferHub: false,
        ),
        journeyDate: DateTime(2026, 12, 1),
      ),
    );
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

  testWidgets(
    'FilterSortPage applies filters without re-querying SQLite, preserves on close, restores on reopen, and resets',
    (WidgetTester tester) async {
      setViewport(tester);
      final mockUsecase = _MockSearchBusesUsecase();

      final acTrip = SearchResultItem(
        id: 't1',
        operatorId: 'op_green',
        operatorName: 'Green Line',
        busType: 'ac',
        totalFareMinor: 120000,
        minAvailableSeats: 18,
        legs: <SearchTripLegEntity>[
          SearchTripLegEntity(
            tripId: 't1',
            operatorId: 'op_green',
            operatorName: 'Green Line',
            busName: 'Coach 1',
            busType: 'ac',
            originStopId: 'stop_dac',
            originName: 'Dhaka',
            destinationStopId: 'stop_cgp',
            destinationName: 'Chattogram',
            departureAt: DateTime(2026, 12, 1, 8, 0),
            arrivalAt: DateTime(2026, 12, 1, 12, 0),
            fareMinor: 120000,
            availableSeats: 18,
          ),
        ],
      );
      final nonAcTrip = SearchResultItem(
        id: 't2',
        operatorId: 'op_shohagh',
        operatorName: 'Shohagh',
        busType: 'non_ac',
        totalFareMinor: 70000,
        minAvailableSeats: 12,
        legs: <SearchTripLegEntity>[
          SearchTripLegEntity(
            tripId: 't2',
            operatorId: 'op_shohagh',
            operatorName: 'Shohagh',
            busName: 'Coach 2',
            busType: 'non_ac',
            originStopId: 'stop_dac',
            originName: 'Dhaka',
            destinationStopId: 'stop_cgp',
            destinationName: 'Chattogram',
            departureAt: DateTime(2026, 12, 1, 9, 0),
            arrivalAt: DateTime(2026, 12, 1, 13, 0),
            fareMinor: 70000,
            availableSeats: 12,
          ),
        ],
      );

      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
          journeyMode: any(named: 'journeyMode'),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
          acTrip,
          nonAcTrip,
        ]),
      );

      await getIt.unregister<ISearchBusesUsecase>();
      getIt.registerFactory<ISearchBusesUsecase>(() => mockUsecase);

      final criteria = SearchCriteria(
        originStop: const StopEntity(
          id: 'stop_dac',
          cityCode: 'DAC',
          name: 'Dhaka',
          isPopular: true,
          isTransferHub: false,
        ),
        destinationStop: const StopEntity(
          id: 'stop_cgp',
          cityCode: 'CGP',
          name: 'Chattogram',
          isPopular: true,
          isTransferHub: false,
        ),
        journeyDate: DateTime(2026, 12, 1),
        passengers: const PassengerBreakdown(
          adults: 2,
          children: 0,
          infants: 1,
        ),
      );

      final router = GoRouter(
        initialLocation: RoutePath.searchResults,
        routes: <RouteBase>[
          GoRoute(
            path: RoutePath.searchResults,
            builder: (_, _) => SearchResultsPage(criteria: criteria),
          ),
          GoRoute(
            path: RoutePath.searchFilter,
            builder: (_, GoRouterState state) =>
                FilterSortPage(args: state.extra! as SearchFilterArgs),
          ),
        ],
      );

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(
            AppConstants.designWidth,
            AppConstants.designHeight,
          ),
          minTextAdapt: true,
          builder: (_, _) => BlocProvider<LocaleBloc>.value(
            value: getIt<LocaleBloc>(),
            child: MaterialApp.router(
              theme: AppTheme.light,
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              routerConfig: router,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Green Line'), findsOneWidget);
      expect(find.text('Shohagh'), findsOneWidget);

      // Open Filter & Sort (Journey Type hidden when launched from SearchResultsPage), select Non-AC and Lowest Fare, then close WITHOUT applying.
      await tester.tap(find.byKey(const Key('search_results_filter_button')));
      await tester.pumpAndSettle();
      expect(find.byType(FilterSortPage), findsOneWidget);
      expect(find.byKey(const Key('filter_mode_connecting')), findsNothing);
      expect(find.text('৳ 700 – ৳ 1,200'), findsOneWidget);

      await tester.tap(find.byKey(const Key('bus_type_non_ac')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter_close_button')));
      await tester.pumpAndSettle();

      // Both still visible because close did not apply.
      expect(find.text('Green Line'), findsOneWidget);
      expect(find.text('Shohagh'), findsOneWidget);

      // Reopen, select Non-AC + Apply Filters -> filters in-memory without re-querying usecase.
      await tester.tap(find.byKey(const Key('search_results_filter_button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('bus_type_non_ac')));
      await tester.tap(find.byKey(const Key('bus_type_non_ac')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('sort_lowest_fare')));
      await tester.tap(find.byKey(const Key('sort_lowest_fare')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('filter_apply_filters_button')),
      );
      await tester.tap(find.byKey(const Key('filter_apply_filters_button')));
      await tester.pumpAndSettle();

      expect(find.byType(FilterSortPage), findsNothing);
      expect(find.text('Shohagh'), findsOneWidget);
      expect(find.text('Green Line'), findsNothing);
      verify(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
          journeyMode: SearchJourneyMode.direct,
        ),
      ).called(1);

      // Reopen -> persisted filter values are restored; tap Reset + Apply -> both return.
      await tester.tap(find.byKey(const Key('search_results_filter_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter_reset_button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('filter_apply_filters_button')),
      );
      await tester.tap(find.byKey(const Key('filter_apply_filters_button')));
      await tester.pumpAndSettle();

      expect(find.text('Green Line'), findsOneWidget);
      expect(find.text('Shohagh'), findsOneWidget);
    },
  );

  testWidgets(
    'FilterSortPage renders Bangla localization and dark theme on small phone (320x640) without overflow',
    (WidgetTester tester) async {
      getIt<LocaleBloc>().add(const LocaleChanged('bn'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      setViewport(tester, size: const Size(320, 640), dpr: 1.0);

      await tester.pumpWidget(
        BlocProvider<LocaleBloc>.value(
          value: getIt<LocaleBloc>(),
          child: ScreenUtilInit(
            designSize: const Size(
              AppConstants.designWidth,
              AppConstants.designHeight,
            ),
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (_, _) => MaterialApp(
              theme: ThemeData.dark(useMaterial3: true),
              locale: const Locale('bn'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const FilterSortPage(
                args: SearchFilterArgs(options: SearchFilterOptions()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ফিল্টার ও সাজান'), findsOneWidget);
      expect(find.text('এসি'), findsOneWidget);
      expect(find.text('নন-এসি'), findsOneWidget);
      expect(find.text('ফিল্টার প্রয়োগ করুন'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'FilterSortPage uses darkScaffold, hides light background, and uses colorScheme.primary for selected chips & Apply CTA in AppTheme.dark',
    (WidgetTester tester) async {
      setViewport(tester, size: const Size(375, 812), dpr: 1.0);

      await tester.pumpWidget(
        BlocProvider<LocaleBloc>.value(
          value: getIt<LocaleBloc>(),
          child: ScreenUtilInit(
            designSize: const Size(
              AppConstants.designWidth,
              AppConstants.designHeight,
            ),
            minTextAdapt: true,
            builder: (_, _) => MaterialApp(
              theme: AppTheme.dark,
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const FilterSortPage(
                args: SearchFilterArgs(options: SearchFilterOptions()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.darkScaffold);
      expect(find.byKey(const Key('filter_sort_background')), findsNothing);

      final selectedChipMaterial = tester.widget<Material>(
        find.descendant(
          of: find.byKey(const Key('filter_mode_all')),
          matching: find.byType(Material),
        ),
      );
      expect(selectedChipMaterial.color, AppTheme.dark.colorScheme.primary);

      final applyButton = tester.widget<FilledButton>(
        find.byKey(const Key('filter_apply_filters_button')),
      );
      expect(
        applyButton.style?.backgroundColor?.resolve(<WidgetState>{}),
        AppTheme.dark.colorScheme.primary,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
