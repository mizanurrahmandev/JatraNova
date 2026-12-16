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
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/presentation/pages/passengers_page.dart';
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
    'PassengersPage enforces seat & infant rules, Apply updates SearchBusesPage, and Back preserves prior values',
    (WidgetTester tester) async {
      await pumpToSearchBuses(tester);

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

      await tester.tap(find.byKey(const Key('search_passengers_field')));
      await tester.pumpAndSettle();
      expect(find.byType(PassengersPage), findsOneWidget);

      // Default: 1 Adult, 0 Children, 0 Infants
      expect(
        tester
            .widget<Text>(find.byKey(const Key('passengers_summary_text')))
            .data,
        '1 Adult (1 Seat)',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('adults_count_text'))).data,
        '1',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('children_count_text'))).data,
        '0',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('infants_count_text'))).data,
        '0',
      );

      // Adults 2, Children 2, Infants 2 -> 4 seats, 6 total
      await tester.tap(find.byKey(const Key('adults_plus_button')));
      await tester.tap(find.byKey(const Key('children_plus_button')));
      await tester.tap(find.byKey(const Key('children_plus_button')));
      await tester.tap(find.byKey(const Key('infants_plus_button')));
      await tester.tap(find.byKey(const Key('infants_plus_button')));
      await tester.pumpAndSettle();

      // Extra child/adult/infant taps are blocked by limits.
      await tester.tap(find.byKey(const Key('children_plus_button')));
      await tester.tap(find.byKey(const Key('adults_plus_button')));
      await tester.tap(find.byKey(const Key('infants_plus_button')));
      await tester.pumpAndSettle();

      expect(
        tester.widget<Text>(find.byKey(const Key('adults_count_text'))).data,
        '2',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('children_count_text'))).data,
        '2',
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('infants_count_text'))).data,
        '2',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('passengers_summary_text')))
            .data,
        '2 Adults • 2 Children • 2 Infants (4 Seats)',
      );
      expect(
        find.byKey(const Key('passengers_limit_feedback_text')),
        findsOneWidget,
      );

      // Apply updates SearchBusesPage while preserving From, To, Date.
      await tester.tap(find.byKey(const Key('passengers_apply_button')));
      await tester.pumpAndSettle();
      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.text('4 Seats • 2 Infants'), findsOneWidget);
      expect(find.text('6 Passengers'), findsNothing);
      expect(find.text('Dhaka'), findsOneWidget);
      expect(find.text('Chattogram'), findsOneWidget);
      expect(find.text(initialDateText!), findsOneWidget);

      // Reopen -> shows 2, 2, 2; change and tap Back without Apply -> preserves 4 Seats • 2 Infants.
      await tester.tap(find.byKey(const Key('search_passengers_field')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('adults_count_text'))).data,
        '2',
      );
      await tester.tap(find.byKey(const Key('children_minus_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('passengers_back_button')));
      await tester.pumpAndSettle();
      expect(find.byType(SearchBusesPage), findsOneWidget);
      expect(find.text('4 Seats • 2 Infants'), findsOneWidget);
    },
  );

  testWidgets(
    'PassengersPage renders cleanly in Bangla on Small Phone (320x640) without overflow',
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
              home: const PassengersPage(
                initialBreakdown: PassengerBreakdown(
                  adults: 2,
                  children: 1,
                  infants: 1,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('প্রাপ্তবয়স্ক'), findsOneWidget);
      expect(find.text('শিশু'), findsOneWidget);
      expect(find.text('নবজাতক'), findsOneWidget);
      expect(find.text('প্রয়োগ করুন'), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('passengers_summary_text')))
            .data,
        '2 জন প্রাপ্তবয়স্ক • 1 জন শিশু • 1 জন নবজাতক (3টি আসন)',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PassengersPage formats singular and plural Adults, Children, Infants, and Seats in English and Bangla',
    (WidgetTester tester) async {
      setViewport(tester);

      Future<void> pumpBreakdown(
        Locale locale,
        PassengerBreakdown breakdown,
      ) async {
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
                locale: locale,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: PassengersPage(
                  key: UniqueKey(),
                  initialBreakdown: breakdown,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pumpBreakdown(const Locale('en'), const PassengerBreakdown());
      expect(
        tester
            .widget<Text>(find.byKey(const Key('passengers_summary_text')))
            .data,
        '1 Adult (1 Seat)',
      );

      await pumpBreakdown(
        const Locale('en'),
        const PassengerBreakdown(adults: 2),
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('passengers_summary_text')))
            .data,
        '2 Adults (2 Seats)',
      );

      await pumpBreakdown(
        const Locale('en'),
        const PassengerBreakdown(adults: 1, children: 1, infants: 1),
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('passengers_summary_text')))
            .data,
        '1 Adult • 1 Child • 1 Infant (2 Seats)',
      );

      await pumpBreakdown(const Locale('bn'), const PassengerBreakdown());
      expect(
        tester
            .widget<Text>(find.byKey(const Key('passengers_summary_text')))
            .data,
        '1 জন প্রাপ্তবয়স্ক (1টি আসন)',
      );
    },
  );

  testWidgets(
    'uses dark scaffold and higher-contrast disabled counter in dark theme',
    (tester) async {
      setViewport(tester);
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
              home: const PassengersPage(
                initialBreakdown: PassengerBreakdown(adults: 1),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(scaffold.backgroundColor, AppColors.darkScaffold);

      // Adult count is 1 (minimum), so the first decrement icon is disabled.
      final firstMinusIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const Key('adults_minus_button')),
          matching: find.byType(Icon),
        ),
      );
      expect(
        firstMinusIcon.color,
        AppColors.darkDisabledForeground.withValues(alpha: 0.65),
      );

      final firstIncrementIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const Key('adults_plus_button')),
          matching: find.byType(Icon),
        ),
      );
      expect(firstIncrementIcon.color, AppTheme.dark.colorScheme.primary);
      expect(tester.takeException(), isNull);
    },
  );
}
