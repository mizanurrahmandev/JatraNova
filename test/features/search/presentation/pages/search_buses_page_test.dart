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
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/theme/theme_state.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_bloc.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_buses_page.dart';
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

  testWidgets(
    'SearchBusesPage renders reference elements, assets, and navigates to Search Results on submit',
    (WidgetTester tester) async {
      await getIt<IPreferencesService>().setOnboardingCompleted(true);
      setViewport(tester);

      await tester.pumpWidget(const JatraNovaApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();

      // Open Search Buses route directly (Search tab removed from Bottom Nav).
      getIt<AppRoute>().router.push(RoutePath.search);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.byKey(const Key('search_buses_background')), findsOneWidget);
      expect(
        find.byKey(const Key('search_buses_illustration')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('search_from_field')), findsOneWidget);
      expect(find.byKey(const Key('search_to_field')), findsOneWidget);
      expect(find.byKey(const Key('search_date_field')), findsOneWidget);
      expect(find.byKey(const Key('search_passengers_field')), findsOneWidget);
      expect(find.text('Search Buses'), findsNWidgets(2));
      expect(find.text('Travel Smart\nwith JatraNova'), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);
      expect(find.text('Chattogram'), findsOneWidget);
      expect(find.text('1 Passenger'), findsOneWidget);

      await tester.tap(find.byKey(const Key('search_buses_submit_button')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();

      expect(
        getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
        RoutePath.searchResults,
      );
    },
  );

  testWidgets(
    'SearchBusesPage renders cleanly in Bangla and on Small Phone (320x640) without overflow',
    (WidgetTester tester) async {
      getIt<LocaleBloc>().add(const LocaleChanged('bn'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      setViewport(tester, size: const Size(320, 640), dpr: 1.0);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: <BlocProvider<dynamic>>[
            BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
            BlocProvider<SearchBloc>.value(value: getIt<SearchBloc>()),
          ],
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
              home: const SearchBusesPage(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.text('ঢাকা'), findsOneWidget);
      expect(find.text('চট্টগ্রাম'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SearchBusesPage switches Light, Dark, and System themes cleanly with dark-framed illustration and scaffold background',
    (WidgetTester tester) async {
      setViewport(tester, size: const Size(375, 812), dpr: 1.0);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;

      getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.system));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );

      await tester.pumpWidget(
        MultiBlocProvider(
          providers: <BlocProvider<dynamic>>[
            BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
            BlocProvider<ThemeBloc>.value(value: getIt<ThemeBloc>()),
            BlocProvider<SearchBloc>.value(value: getIt<SearchBloc>()),
          ],
          child: ScreenUtilInit(
            designSize: const Size(
              AppConstants.designWidth,
              AppConstants.designHeight,
            ),
            minTextAdapt: true,
            splitScreenMode: true,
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
                    home: const SearchBusesPage(),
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

      // System Dark Mode: uses darkScaffold, hides light bg, frames illustration.
      var scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.darkScaffold);
      expect(find.byKey(const Key('search_buses_background')), findsNothing);
      expect(
        find.byKey(const Key('search_buses_illustration_dark_frame')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('search_buses_illustration')),
        findsOneWidget,
      );

      // Switch to Light at runtime -> restores light bg & unframed illustration.
      getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.light));
      await tester.pumpAndSettle();

      scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.lightScaffold);
      expect(find.byKey(const Key('search_buses_background')), findsOneWidget);
      expect(
        find.byKey(const Key('search_buses_illustration_dark_frame')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('search_buses_illustration')),
        findsOneWidget,
      );

      // Switch to Dark explicitly -> dark frame returns without restart.
      getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.dark));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('search_buses_illustration_dark_frame')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
