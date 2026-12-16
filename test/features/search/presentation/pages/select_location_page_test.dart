import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_buses_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/select_location_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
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

  Future<void> settleSelectLocation(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SelectLocationPage), findsOneWidget);
  }

  testWidgets(
    'From and To open SelectLocationPage, update only the calling field, block same-city selection, and preserve Date & Passengers',
    (WidgetTester tester) async {
      await pumpToSearchBuses(tester);

      // Verify initial Date & Passengers text to confirm preservation later.
      final initialDateText = tester
          .widget<Text>(
            find
                .descendant(
                  of: find.byKey(const Key('search_date_field')),
                  matching: find.byType(Text),
                )
                .at(1),
          )
          .data;
      expect(find.text('1 Passenger'), findsOneWidget);

      // 1. Open From -> Back without selecting -> values preserved.
      await tester.tap(find.byKey(const Key('search_from_field')));
      await settleSelectLocation(tester);
      await tester.tap(find.byKey(const Key('select_location_back_button')));
      await tester.pumpAndSettle();
      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);
      expect(find.text('Chattogram'), findsOneWidget);

      // 2. Open From -> try selecting opposite city (Chattogram) -> blocked with message.
      await tester.tap(find.byKey(const Key('search_from_field')));
      await settleSelectLocation(tester);
      await tester.tap(find.byKey(const Key('city_tile_stop_cgp')));
      await tester.pumpAndSettle();
      expect(find.byType(SelectLocationPage), findsOneWidget);
      expect(
        find.text('Origin and destination cannot be the same.'),
        findsOneWidget,
      );

      // 3. Select Rajshahi for From -> returns and updates From only.
      await tester.tap(find.byKey(const Key('city_tile_stop_rjh')));
      await tester.pumpAndSettle();
      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.text('Rajshahi'), findsOneWidget);
      expect(find.text('Chattogram'), findsOneWidget);

      // 4. Open To -> select Sylhet -> returns and updates To only; Date & Passengers unchanged.
      await tester.tap(find.byKey(const Key('search_to_field')));
      await settleSelectLocation(tester);
      await tester.tap(find.byKey(const Key('city_tile_stop_zyl')));
      await tester.pumpAndSettle();
      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.text('Rajshahi'), findsOneWidget);
      expect(find.text('Sylhet'), findsOneWidget);
      expect(find.text(initialDateText!), findsOneWidget);
      expect(find.text('1 Passenger'), findsOneWidget);
    },
  );

  testWidgets(
    'SelectLocationPage supports English & Bangla search, clear query, and empty results',
    (WidgetTester tester) async {
      await pumpToSearchBuses(tester);

      await tester.tap(find.byKey(const Key('search_from_field')));
      await settleSelectLocation(tester);

      expect(find.text('Popular Cities'), findsOneWidget);
      expect(find.text('All Cities'), findsOneWidget);

      // Search English ("Rang")
      await tester.enterText(
        find.byKey(const Key('select_location_search_field')),
        'Rang',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('city_tile_stop_rnp')), findsOneWidget);
      expect(find.byKey(const Key('city_tile_stop_dac')), findsNothing);

      // Clear search
      await tester.tap(find.byKey(const Key('select_location_clear_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('city_tile_stop_dac')), findsOneWidget);

      // Search Bangla ("সিলেট")
      await tester.enterText(
        find.byKey(const Key('select_location_search_field')),
        'সিলেট',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('city_tile_stop_zyl')), findsOneWidget);
      expect(find.byKey(const Key('city_tile_stop_dac')), findsNothing);

      // Empty results
      await tester.enterText(
        find.byKey(const Key('select_location_search_field')),
        'NoSuchCityXYZ',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('select_location_empty_text')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'SelectLocationPage renders cleanly in Bangla on Small Phone (320x640) without overflow',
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
              theme: AppTheme.light,
              locale: const Locale('bn'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const SelectLocationPage(
                args: SelectLocationArgs(field: SelectLocationField.from),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();

      expect(find.text('অবস্থান নির্বাচন করুন'), findsOneWidget);
      expect(find.text('জনপ্রিয় শহর'), findsOneWidget);
      expect(find.text('সকল শহর'), findsOneWidget);
      expect(find.text('ঢাকা'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SelectLocationPage uses darkScaffold, avoids search TextField double-fill, and uses onSurfaceVariant for opposite stop in Dark Mode',
    (WidgetTester tester) async {
      setViewport(tester, size: const Size(375, 812), dpr: 1.0);
      const oppositeStop = StopEntity(
        id: 'stop_cgp',
        cityCode: 'CGP',
        name: 'Chattogram',
        isPopular: true,
        isTransferHub: false,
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
            builder: (_, _) => MaterialApp(
              theme: AppTheme.dark,
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: const SelectLocationPage(
                args: SelectLocationArgs(
                  field: SelectLocationField.from,
                  oppositeStop: oppositeStop,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.darkScaffold);
      expect(find.byKey(const Key('select_location_background')), findsNothing);

      final searchField = tester.widget<TextField>(
        find.byKey(const Key('select_location_search_field')),
      );
      expect(searchField.decoration?.filled, isFalse);

      final oppositeText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('city_tile_stop_cgp')),
          matching: find.byType(Text),
        ),
      );
      expect(
        oppositeText.style?.color,
        AppTheme.dark.colorScheme.onSurfaceVariant,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
