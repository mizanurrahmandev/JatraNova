import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/language_selection_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_1.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_2.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_3.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/splash_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/widgets/onboarding_dots_indicator.dart';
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

  Future<void> pumpToOnboarding(
    WidgetTester tester, {
    Size size = const Size(1125, 2436),
    double dpr = 3.0,
  }) async {
    setViewport(tester, size: size, dpr: dpr);
    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    expect(find.byType(SplashPage), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingPage1), findsOneWidget);
  }

  void expectActiveDot(WidgetTester tester, int expectedActiveIndex) {
    final indicator = tester.widget<OnboardingDotsIndicator>(
      find.byType(OnboardingDotsIndicator),
    );
    expect(indicator.totalDots, 3);
    expect(indicator.activeIndex, expectedActiveIndex);

    final dotContainers = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(OnboardingDotsIndicator),
            matching: find.byType(Container),
          ),
        )
        .toList();
    expect(dotContainers.length, 3);
    for (var i = 0; i < 3; i++) {
      expect(
        (dotContainers[i].decoration! as BoxDecoration).color,
        i == expectedActiveIndex
            ? AppColors.onboardingButtonNavy
            : AppColors.onboardingDotInactive,
      );
    }
  }

  Future<void> swipeLeft(WidgetTester tester) async {
    await tester.fling(
      find.byKey(const Key('onboarding_content_page_view')),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();
  }

  Future<void> swipeRight(WidgetTester tester) async {
    await tester.fling(
      find.byKey(const Key('onboarding_content_page_view')),
      const Offset(300, 0),
      1000,
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'only illustration/text swipe in PageView while background, Skip, dots, and bottom button stay stationary',
    (WidgetTester tester) async {
      await pumpToOnboarding(tester);

      final pageViewFinder = find.byKey(
        const Key('onboarding_content_page_view'),
      );
      final bgFinder = find.byKey(
        const Key('onboarding_stationary_background'),
      );
      final skipFinder = find.byKey(const Key('onboarding_skip_button'));
      final dotsFinder = find.byKey(const Key('onboarding_dots_indicator'));
      final buttonFinder = find.byKey(const Key('onboarding_primary_button'));

      // Stationary elements must NOT be descendants of PageView.
      expect(
        find.descendant(of: pageViewFinder, matching: bgFinder),
        findsNothing,
      );
      expect(
        find.descendant(of: pageViewFinder, matching: skipFinder),
        findsNothing,
      );
      expect(
        find.descendant(of: pageViewFinder, matching: dotsFinder),
        findsNothing,
      );
      expect(
        find.descendant(of: pageViewFinder, matching: buttonFinder),
        findsNothing,
      );

      final bgPos0 = tester.getTopLeft(bgFinder);
      final skipPos0 = tester.getTopLeft(skipFinder);
      final dotsPos0 = tester.getTopLeft(dotsFinder);
      final buttonPos0 = tester.getTopLeft(buttonFinder);

      // Page 1 shows Next and dot 0.
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Get Started'), findsNothing);
      expectActiveDot(tester, 0);

      // Boundary: swipe right on Page 1 stays on Page 1.
      await swipeRight(tester);
      expect(find.byType(OnboardingPage1), findsOneWidget);
      expectActiveDot(tester, 0);
      expect(getIt<IPreferencesService>().onboardingCompleted, isFalse);

      // Swipe left: Page 1 -> Page 2.
      await swipeLeft(tester);
      expect(find.byType(OnboardingPage1), findsNothing);
      expect(find.byType(OnboardingPage2), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Get Started'), findsNothing);
      expectActiveDot(tester, 1);
      expect(getIt<IPreferencesService>().onboardingCompleted, isFalse);

      // Verify stationary elements did not move.
      expect(tester.getTopLeft(bgFinder), bgPos0);
      expect(tester.getTopLeft(skipFinder), skipPos0);
      expect(tester.getTopLeft(dotsFinder), dotsPos0);
      expect(tester.getTopLeft(buttonFinder), buttonPos0);

      // Swipe left: Page 2 -> Page 3.
      await swipeLeft(tester);
      expect(find.byType(OnboardingPage2), findsNothing);
      expect(find.byType(OnboardingPage3), findsOneWidget);
      expect(find.text('Next'), findsNothing);
      expect(find.text('Get Started'), findsOneWidget);
      expectActiveDot(tester, 2);
      expect(getIt<IPreferencesService>().onboardingCompleted, isFalse);

      // Verify stationary elements did not move on Page 3.
      expect(tester.getTopLeft(bgFinder), bgPos0);
      expect(tester.getTopLeft(skipFinder), skipPos0);
      expect(tester.getTopLeft(dotsFinder), dotsPos0);
      expect(tester.getTopLeft(buttonFinder), buttonPos0);

      // Boundary: swipe left on Page 3 stays on Page 3.
      await swipeLeft(tester);
      expect(find.byType(OnboardingPage3), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
      expectActiveDot(tester, 2);
      expect(getIt<IPreferencesService>().onboardingCompleted, isFalse);

      // Swipe right: Page 3 -> Page 2 -> Page 1.
      await swipeRight(tester);
      expect(find.byType(OnboardingPage2), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expectActiveDot(tester, 1);

      await swipeRight(tester);
      expect(find.byType(OnboardingPage1), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
      expectActiveDot(tester, 0);
      expect(getIt<IPreferencesService>().onboardingCompleted, isFalse);
    },
  );

  testWidgets(
    'tapping stationary Next advances pages and Get Started completes onboarding',
    (WidgetTester tester) async {
      await pumpToOnboarding(tester);

      await tester.tap(find.byKey(const Key('onboarding_primary_button')));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingPage2), findsOneWidget);
      expectActiveDot(tester, 1);
      expect(getIt<IPreferencesService>().onboardingCompleted, isFalse);

      await tester.tap(find.byKey(const Key('onboarding_primary_button')));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingPage3), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
      expectActiveDot(tester, 2);
      expect(getIt<IPreferencesService>().onboardingCompleted, isFalse);

      await tester.tap(find.byKey(const Key('onboarding_primary_button')));
      await tester.pumpAndSettle();
      expect(find.byType(LanguageSelectionPage), findsOneWidget);
      expect(
        getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
        RoutePath.languageSelection,
      );
      expect(getIt<IPreferencesService>().onboardingCompleted, isTrue);
    },
  );

  testWidgets(
    'stationary Skip persists onboarding completion and navigates to language selection',
    (WidgetTester tester) async {
      await pumpToOnboarding(tester);

      await swipeLeft(tester);
      expect(find.byType(OnboardingPage2), findsOneWidget);
      expect(getIt<IPreferencesService>().onboardingCompleted, isFalse);

      await tester.tap(find.byKey(const Key('onboarding_skip_button')));
      await tester.pumpAndSettle();

      expect(find.byType(LanguageSelectionPage), findsOneWidget);
      expect(
        getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
        RoutePath.languageSelection,
      );
      expect(getIt<IPreferencesService>().onboardingCompleted, isTrue);
    },
  );

  testWidgets(
    'small device (320x640) renders OnboardingPage across all 3 swiped pages without overflow',
    (WidgetTester tester) async {
      await pumpToOnboarding(tester, size: const Size(320, 640), dpr: 1.0);
      expect(tester.takeException(), isNull);

      await swipeLeft(tester);
      expect(find.byType(OnboardingPage2), findsOneWidget);
      expect(tester.takeException(), isNull);

      await swipeLeft(tester);
      expect(find.byType(OnboardingPage3), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
