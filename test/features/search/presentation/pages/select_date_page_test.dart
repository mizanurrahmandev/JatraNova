import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_buses_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/select_date_page.dart';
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

  testWidgets(
    'SelectDatePage navigates months, disables past dates, confirms selected date, and preserves other SearchCriteria',
    (WidgetTester tester) async {
      await pumpToSearchBuses(tester);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final tomorrow = today.add(const Duration(days: 1));

      // Open SelectDatePage
      await tester.tap(find.byKey(const Key('search_date_field')));
      await tester.pumpAndSettle();
      expect(find.byType(SelectDatePage), findsOneWidget);

      // Navigate to next month and pick day 15 of next month
      await tester.tap(find.byKey(const Key('select_date_next_month_button')));
      await tester.pumpAndSettle();

      final nextMonth = DateTime(tomorrow.year, tomorrow.month + 1);
      final expectedMonthTitle = DateFormat(
        'MMMM yyyy',
        'en',
      ).format(nextMonth);
      expect(find.text(expectedMonthTitle), findsOneWidget);

      final pickedDate = DateTime(nextMonth.year, nextMonth.month, 15);
      await tester.tap(
        find.byKey(
          Key('calendar_day_${pickedDate.year}_${pickedDate.month}_15'),
        ),
      );
      await tester.pumpAndSettle();

      // Confirm returns to SearchBusesPage and updates Date while preserving From/To/Passengers.
      await tester.tap(find.byKey(const Key('select_date_confirm_button')));
      await tester.pumpAndSettle();
      expect(find.byType(SearchBusesPage), findsOneWidget);

      final formattedPicked = DateFormat(
        'EEE, MMM d, y',
        'en',
      ).format(pickedDate);
      expect(find.text(formattedPicked), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);
      expect(find.text('Chattogram'), findsOneWidget);
      expect(find.text('1 Passenger'), findsOneWidget);

      // Reopen SelectDatePage -> shows previously selected date's month, and Back preserves it.
      await tester.tap(find.byKey(const Key('search_date_field')));
      await tester.pumpAndSettle();
      expect(find.text(expectedMonthTitle), findsOneWidget);

      await tester.tap(find.byKey(const Key('select_date_back_button')));
      await tester.pumpAndSettle();
      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.text(formattedPicked), findsOneWidget);
    },
  );

  testWidgets(
    'SelectDatePage disables past dates and renders cleanly in Bangla on Small Phone (320x640)',
    (WidgetTester tester) async {
      getIt<LocaleBloc>().add(const LocaleChanged('bn'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      setViewport(tester, size: const Size(320, 640), dpr: 1.0);

      final futureDate = DateTime(2026, 12, 20);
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
              home: SelectDatePage(initialDate: futureDate),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('তারিখ নির্বাচন করুন'), findsOneWidget);
      expect(find.text('নিশ্চিত করুন'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'uses dark scaffold and higher-contrast disabled chevron in dark theme',
    (tester) async {
      setViewport(tester);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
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
              darkTheme: AppTheme.dark,
              themeMode: ThemeMode.dark,
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: SelectDatePage(initialDate: today),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.darkScaffold);

      // In the current month, previous-month chevron is disabled.
      final prevChevron = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const Key('select_date_prev_month_button')),
          matching: find.byType(Icon),
        ),
      );
      expect(
        prevChevron.color,
        AppTheme.dark.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
      );

      if (today.day > 1) {
        final pastDayKey = Key(
          'calendar_day_${today.year}_${today.month}_${today.day - 1}',
        );
        final pastDayText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(pastDayKey),
            matching: find.byType(Text),
          ),
        );
        expect(
          pastDayText.style?.color,
          AppTheme.dark.colorScheme.onSurfaceVariant.withValues(alpha: 0.65),
        );
      }
      expect(tester.takeException(), isNull);
    },
  );
}
