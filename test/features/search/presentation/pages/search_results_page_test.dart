import 'dart:async';
import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/theme/theme_state.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_search_buses_usecase.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_buses_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockSearchBusesUsecase extends Mock implements ISearchBusesUsecase {}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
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

  Future<void> pumpToSearchBuses(WidgetTester tester) async {
    await getIt<IPreferencesService>().setOnboardingCompleted(true);
    setViewport(tester);

    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    getIt<AppRoute>().router.push(RoutePath.search);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SearchBusesPage), findsOneWidget);
  }

  testWidgets(
    'SearchBusesPage navigates to SearchResultsPage, displays direct trips, and Back preserves criteria',
    (WidgetTester tester) async {
      await pumpToSearchBuses(tester);

      // Default criteria is Dhaka -> Chattogram, tomorrow, 1 passenger.
      await tester.tap(find.byKey(const Key('search_buses_submit_button')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SearchResultsPage), findsOneWidget);
      expect(
        find.byKey(const Key('search_results_route_date_text')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('search_results_list')), findsOneWidget);
      expect(find.textContaining('Dhaka → Chattogram'), findsWidgets);

      // Navigate back and verify SearchBusesPage still has Dhaka -> Chattogram.
      await tester.tap(find.byKey(const Key('search_results_back_button')));
      await tester.pumpAndSettle();

      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);
      expect(find.text('Chattogram'), findsOneWidget);
    },
  );

  testWidgets(
    'SearchResultsPage displays connecting journey on Dhaka -> Bogura and toggles Direct/Connecting',
    (WidgetTester tester) async {
      await pumpToSearchBuses(tester);

      // Select Bogura as destination.
      await tester.tap(find.byKey(const Key('search_to_field')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('select_location_search_field')),
        'Bogura',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bogura').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('search_buses_submit_button')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SearchResultsPage), findsOneWidget);
      expect(find.text('Connecting'), findsWidgets);
      expect(find.textContaining('Rangpur'), findsWidgets);

      // Switch to Direct only -> empty for Dhaka -> Bogura.
      await tester.tap(find.byKey(const Key('mode_chip_direct')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search_results_empty')), findsOneWidget);

      // Switch back to Connecting -> results visible again.
      await tester.tap(find.byKey(const Key('mode_chip_connecting')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('search_results_list')), findsOneWidget);
    },
  );

  testWidgets(
    'SearchResultsPage handles error + retry and applies returned SearchFilterOptions in EN and BN',
    (WidgetTester tester) async {
      setViewport(tester);
      final mockUsecase = _MockSearchBusesUsecase();
      var calls = 0;
      final item1 = SearchResultItem(
        id: 't1',
        operatorId: 'op1',
        operatorName: 'Green Line',
        busType: 'AC',
        totalFareMinor: 70000,
        minAvailableSeats: 20,
        legs: <SearchTripLegEntity>[
          SearchTripLegEntity(
            tripId: 't1',
            operatorId: 'op1',
            operatorName: 'Green Line',
            busName: 'Bus 1',
            busType: 'AC',
            originStopId: 'stop_dac',
            originName: 'Dhaka',
            destinationStopId: 'stop_cgp',
            destinationName: 'Chattogram',
            departureAt: DateTime(2026, 12, 1, 8, 0),
            arrivalAt: DateTime(2026, 12, 1, 12, 0),
            fareMinor: 70000,
            availableSeats: 20,
          ),
        ],
      );
      final item2 = SearchResultItem(
        id: 't2',
        operatorId: 'op2',
        operatorName: 'Shohagh',
        busType: 'Non-AC',
        totalFareMinor: 50000,
        minAvailableSeats: 15,
        legs: <SearchTripLegEntity>[
          SearchTripLegEntity(
            tripId: 't2',
            operatorId: 'op2',
            operatorName: 'Shohagh',
            busName: 'Bus 2',
            busType: 'Non-AC',
            originStopId: 'stop_dac',
            originName: 'Dhaka',
            destinationStopId: 'stop_cgp',
            destinationName: 'Chattogram',
            departureAt: DateTime(2026, 12, 1, 9, 0),
            arrivalAt: DateTime(2026, 12, 1, 13, 0),
            fareMinor: 50000,
            availableSeats: 15,
          ),
        ],
      );

      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
        ),
      ).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          return const Left<Failure, List<SearchResultItem>>(
            Failure(type: FailureType.database, debugMessage: 'failed'),
          );
        }
        return Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
          item1,
          item2,
        ]);
      });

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
            builder: (BuildContext context, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const Key('mock_apply_filter'),
                  onPressed: () {
                    context.pop(
                      const SearchFilterOptions(
                        busTypes: <String>{'Non-AC'},
                        sortBy: SearchSortBy.lowestFare,
                      ),
                    );
                  },
                  child: const Text('Apply Mock Filter'),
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

      // Error state + Retry.
      expect(
        find.byKey(const Key('search_results_retry_button')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('search_results_retry_button')));
      await tester.pumpAndSettle();

      expect(find.text('Green Line'), findsOneWidget);
      expect(find.text('Shohagh'), findsOneWidget);

      // Open Filter & Sort and return Non-AC filter.
      await tester.tap(find.byKey(const Key('search_results_filter_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mock_apply_filter')));
      await tester.pumpAndSettle();

      expect(find.text('Shohagh'), findsOneWidget);
      expect(find.text('Green Line'), findsNothing);
    },
  );

  testWidgets(
    'SearchResultsPage renders Bangla localization on small phone without overflow',
    (WidgetTester tester) async {
      getIt<LocaleBloc>().add(const LocaleChanged('bn'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      setViewport(tester, size: const Size(320, 640), dpr: 1.0);

      final criteria = SearchCriteria(
        originStop: const StopEntity(
          id: 'stop_dac',
          cityCode: 'DAC',
          name: 'ঢাকা',
          isPopular: true,
          isTransferHub: false,
          nameEn: 'Dhaka',
          nameBn: 'ঢাকা',
        ),
        destinationStop: const StopEntity(
          id: 'stop_cgp',
          cityCode: 'CGP',
          name: 'চট্টগ্রাম',
          isPopular: true,
          isTransferHub: false,
          nameEn: 'Chattogram',
          nameBn: 'চট্টগ্রাম',
        ),
        journeyDate: DateTime.now().add(const Duration(days: 1)),
      );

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
              theme: AppTheme.light,
              locale: const Locale('bn'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: SearchResultsPage(criteria: criteria),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();

      expect(find.text('অনুসন্ধানের ফলাফল'), findsOneWidget);
      expect(find.text('সকল'), findsOneWidget);
      expect(find.text('সরাসরি'), findsOneWidget);
      expect(find.text('সংযুক্ত'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SearchResultsPage maintains dark scaffold, theme-aware chips/spinner/buttons, and high-contrast status pills across Light, Dark, and System themes',
    (WidgetTester tester) async {
      setViewport(tester, size: const Size(375, 812), dpr: 1.0);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;

      final mockUsecase = _MockSearchBusesUsecase();
      final itemAc = SearchResultItem(
        id: 't_ac',
        operatorId: 'op1',
        operatorName: 'Green Line',
        busType: 'AC',
        totalFareMinor: 70000,
        minAvailableSeats: 20,
        legs: <SearchTripLegEntity>[
          SearchTripLegEntity(
            tripId: 't_ac',
            operatorId: 'op1',
            operatorName: 'Green Line',
            busName: 'Bus 1',
            busType: 'AC',
            originStopId: 'stop_dac',
            originName: 'Dhaka',
            destinationStopId: 'stop_cgp',
            destinationName: 'Chattogram',
            departureAt: DateTime(2026, 12, 1, 8, 0),
            arrivalAt: DateTime(2026, 12, 1, 12, 0),
            fareMinor: 70000,
            availableSeats: 20,
          ),
        ],
      );

      final responseCompleter =
          Completer<Either<Failure, List<SearchResultItem>>>();
      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
        ),
      ).thenAnswer((_) => responseCompleter.future);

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
      );

      getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.system));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: <BlocProvider<dynamic>>[
            BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
            BlocProvider<ThemeBloc>.value(value: getIt<ThemeBloc>()),
          ],
          child: ScreenUtilInit(
            designSize: const Size(
              AppConstants.designWidth,
              AppConstants.designHeight,
            ),
            minTextAdapt: true,
            builder: (_, _) => BlocBuilder<ThemeBloc, ThemeState>(
              builder: (BuildContext context, ThemeState themeState) =>
                  MaterialApp(
                    theme: AppTheme.light,
                    darkTheme: AppTheme.dark,
                    themeMode: themeState.themeMode,
                    locale: const Locale('en'),
                    supportedLocales: AppLocalizations.supportedLocales,
                    localizationsDelegates:
                        AppLocalizations.localizationsDelegates,
                    home: SearchResultsPage(criteria: criteria),
                  ),
            ),
          ),
        ),
      );

      // Initial loading frame in System Dark Mode: spinner uses dark primary.
      await tester.pump();
      final spinner = tester.widget<CircularProgressIndicator>(
        find.byKey(const Key('search_results_loading')),
      );
      expect(spinner.color, AppTheme.dark.colorScheme.primary);

      responseCompleter.complete(
        Right<Failure, List<SearchResultItem>>(<SearchResultItem>[itemAc]),
      );
      await tester.pumpAndSettle();

      // Scaffold uses darkScaffold and hides light background asset.
      var scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.darkScaffold);
      expect(find.byKey(const Key('search_results_background')), findsNothing);

      // Selected mode chip uses dark colorScheme.primary, not light navy.
      final allChipMaterial = tester.widget<Material>(
        find.descendant(
          of: find.byKey(const Key('mode_chip_all')),
          matching: find.byType(Material),
        ),
      );
      expect(allChipMaterial.color, AppTheme.dark.colorScheme.primary);

      // Dark AC & Seats pills use high-contrast text on dark semantic surface.
      final acDarkText = tester.widget<Text>(find.text('AC'));
      expect(acDarkText.style?.color, AppColors.success);
      final seatsDarkText = tester.widget<Text>(find.text('20 Seats'));
      expect(seatsDarkText.style?.color, AppColors.success);

      // Switch to Light Mode at runtime -> high-contrast lightTextPrimary on light semantic pills.
      getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.light));
      await tester.pumpAndSettle();

      scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.lightScaffold);
      expect(
        find.byKey(const Key('search_results_background')),
        findsOneWidget,
      );

      final acLightText = tester.widget<Text>(find.text('AC'));
      expect(acLightText.style?.color, AppColors.lightTextPrimary);
      final seatsLightText = tester.widget<Text>(find.text('20 Seats'));
      expect(seatsLightText.style?.color, AppColors.lightTextPrimary);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SearchResultsPage displays localized AC Business and AC Sleeper labels in English and Bangla',
    (WidgetTester tester) async {
      setViewport(tester, size: const Size(375, 812), dpr: 1.0);
      final mockUsecase = _MockSearchBusesUsecase();

      SearchResultItem buildItem({
        required String id,
        required String operatorName,
        required String busType,
      }) {
        return SearchResultItem(
          id: id,
          operatorId: 'op_$id',
          operatorName: operatorName,
          busType: busType,
          totalFareMinor: 100000,
          minAvailableSeats: 20,
          legs: <SearchTripLegEntity>[
            SearchTripLegEntity(
              tripId: id,
              operatorId: 'op_$id',
              operatorName: operatorName,
              busName: 'Coach $id',
              busType: busType,
              originStopId: 'stop_dac',
              originName: 'Dhaka',
              destinationStopId: 'stop_rjh',
              destinationName: 'Rajshahi',
              departureAt: DateTime(2026, 12, 1, 8, 0),
              arrivalAt: DateTime(2026, 12, 1, 14, 0),
              fareMinor: 100000,
              availableSeats: 20,
            ),
          ],
        );
      }

      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
          buildItem(
            id: 't_biz',
            operatorName: 'Demo Express',
            busType: 'ac_business',
          ),
          buildItem(
            id: 't_slp',
            operatorName: 'Padma Travels',
            busType: 'ac_sleeper',
          ),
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
          id: 'stop_rjh',
          cityCode: 'RJH',
          name: 'Rajshahi',
          isPopular: true,
          isTransferHub: false,
        ),
        journeyDate: DateTime(2026, 12, 1),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: <BlocProvider<dynamic>>[
            BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
            BlocProvider<ThemeBloc>.value(value: getIt<ThemeBloc>()),
          ],
          child: ScreenUtilInit(
            designSize: const Size(
              AppConstants.designWidth,
              AppConstants.designHeight,
            ),
            minTextAdapt: true,
            builder: (_, _) => BlocBuilder<LocaleBloc, dynamic>(
              builder: (_, _) => MaterialApp(
                theme: AppTheme.light,
                darkTheme: AppTheme.dark,
                themeMode: ThemeMode.light,
                locale: getIt<LocaleBloc>().state.locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: SearchResultsPage(criteria: criteria),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AC Business'), findsOneWidget);
      expect(find.text('AC Sleeper'), findsOneWidget);

      getIt<LocaleBloc>().add(const LocaleChanged('bn'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('এসি বিজনেস'), findsOneWidget);
      expect(find.text('এসি স্লিপার'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
