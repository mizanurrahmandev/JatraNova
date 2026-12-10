import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/widgets/app_bottom_nav_bar.dart';
import 'package:jatra_nova/core/widgets/main_shell_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/login_page.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/splash_page.dart';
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

  Future<void> pumpToHomePage(
    WidgetTester tester, {
    String languageCode = 'en',
    Size size = const Size(1125, 2436),
    double dpr = 3.0,
  }) async {
    await getIt<IPreferencesService>().setOnboardingCompleted(true);
    await getIt<IPreferencesService>().setSelectedLanguage(languageCode);
    getIt<LocaleBloc>().add(const LocaleInitialized());
    setViewport(tester, size: size, dpr: dpr);

    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    expect(find.byType(SplashPage), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(
      getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
      RoutePath.guestHome,
    );
  }

  testWidgets(
    'HomePage renders guest greeting, search card, popular routes, popular buses with seats, and feature cards under MainShellPage in English',
    (WidgetTester tester) async {
      await pumpToHomePage(tester);

      expect(find.byKey(const Key('home_greeting_text')), findsOneWidget);
      expect(
        find.byKey(const Key('home_hero_bus_illustration')),
        findsOneWidget,
      );
      final busTopLeft = tester.getTopLeft(
        find.byKey(const Key('home_hero_bus_illustration')),
      );
      final searchCardTopLeft = tester.getTopLeft(
        find.byKey(const Key('home_from_field')),
      );
      expect(busTopLeft.dy, lessThan(searchCardTopLeft.dy));
      expect(find.textContaining('Traveler!'), findsOneWidget);
      expect(find.byKey(const Key('home_from_field')), findsOneWidget);
      expect(find.byKey(const Key('home_to_field')), findsOneWidget);
      expect(find.text('Dhaka'), findsOneWidget);
      expect(find.text('Chattogram'), findsOneWidget);
      expect(find.byKey(const Key('home_swap_button')), findsOneWidget);
      expect(find.byKey(const Key('home_date_field')), findsOneWidget);
      expect(find.byKey(const Key('home_passengers_field')), findsOneWidget);
      expect(find.text('1 Passenger'), findsOneWidget);
      expect(find.byKey(const Key('home_search_button')), findsOneWidget);
      expect(find.text('Search Buses'), findsOneWidget);

      expect(find.text('Popular Routes'), findsOneWidget);
      expect(find.text('Popular Buses'), findsOneWidget);
      expect(find.text('Demo'), findsOneWidget);
      expect(find.textContaining('Seats Available'), findsWidgets);

      expect(
        find.byKey(const Key('home_connecting_journey_card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('home_ticket_exchange_card')),
        findsOneWidget,
      );

      expect(find.byKey(const Key('home_profile_avatar_button')), findsNothing);
      expect(find.byType(MainShellPage), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(HomePage),
          matching: find.byType(AppBottomNavBar),
        ),
        findsNothing,
      );
      expect(find.byKey(const Key('home_bottom_nav')), findsNothing);
      final bottomNavFinder = find.byKey(const Key('app_bottom_nav'));
      expect(bottomNavFinder, findsOneWidget);
      expect(
        tester.widget<NavigationBar>(bottomNavFinder).destinations.length,
        3,
      );
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('My Tickets'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Search'), findsNothing);
      expect(find.text('Login'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('HomePage renders expected localized text in Bangla', (
    WidgetTester tester,
  ) async {
    await pumpToHomePage(tester, languageCode: 'bn');

    expect(find.textContaining('ভ্রমণকারী!'), findsOneWidget);
    expect(find.text('ঢাকা'), findsOneWidget);
    expect(find.text('চট্টগ্রাম'), findsOneWidget);
    expect(find.text('1 জন যাত্রী'), findsOneWidget);
    expect(find.text('বাস খুঁজুন'), findsOneWidget);
    expect(find.text('জনপ্রিয় রুট'), findsOneWidget);
    expect(find.text('জনপ্রিয় বাস'), findsOneWidget);
    expect(find.text('ডেমো'), findsOneWidget);
    expect(find.byType(MainShellPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HomePage),
        matching: find.byType(AppBottomNavBar),
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
    expect(find.text('হোম'), findsOneWidget);
    expect(find.text('আমার টিকিট'), findsOneWidget);
    expect(find.text('প্রোফাইল'), findsOneWidget);
    expect(find.text('খুঁজুন'), findsNothing);
    expect(find.text('লগইন'), findsNothing);
    expect(find.byKey(const Key('home_profile_avatar_button')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomePage displays authenticated passenger name when signed in', (
    WidgetTester tester,
  ) async {
    getIt<SessionBloc>().add(
      const SessionStarted(userId: 'user_rahim', rememberMe: false),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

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
    expect(find.textContaining('Rahim Ahmed!'), findsOneWidget);
    expect(find.byKey(const Key('home_profile_avatar_button')), findsNothing);
    expect(find.byType(MainShellPage), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HomePage),
        matching: find.byType(AppBottomNavBar),
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('home_bottom_nav')), findsNothing);
    expect(
      tester
          .widget<NavigationBar>(find.byKey(const Key('app_bottom_nav')))
          .destinations
          .length,
      3,
    );
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('My Tickets'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Search'), findsNothing);
    expect(find.text('Login'), findsNothing);
  });

  testWidgets(
    'swapping locations and selecting passengers update search card',
    (WidgetTester tester) async {
      await pumpToHomePage(tester);

      await tester.tap(find.byKey(const Key('home_swap_button')));
      await tester.pumpAndSettle();

      // After swap, From is Chattogram and To is Dhaka.
      expect(
        find.descendant(
          of: find.byKey(const Key('home_from_field')),
          matching: find.text('Chattogram'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('home_to_field')),
          matching: find.text('Dhaka'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('home_passengers_field')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('adults_plus_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('passengers_apply_button')));
      await tester.pumpAndSettle();

      expect(find.text('2 Passengers'), findsOneWidget);
    },
  );

  testWidgets(
    'guest tapping My Tickets or Profile opens public destinations via MainShellPage and Search Buses opens SearchResults',
    (WidgetTester tester) async {
      await pumpToHomePage(tester);

      final router = getIt<AppRoute>().router;
      await tester.tap(find.text('My Tickets'));
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.myTickets,
      );
      expect(find.byType(LoginPage), findsNothing);

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, RoutePath.profile);
      expect(find.byKey(const Key('profile_login_button')), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);

      await tester.tap(find.text('Home'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );
      await tester.tap(find.byKey(const Key('home_search_button')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.searchResults,
      );
    },
  );

  testWidgets(
    'HomePage renders without overflow on small and landscape viewports',
    (WidgetTester tester) async {
      for (final size in const <Size>[Size(320, 568), Size(800, 600)]) {
        setViewport(tester, size: size, dpr: 1.0);
        await tester.pumpWidget(const JatraNovaApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1600));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        getIt<AppRoute>().router.go(RoutePath.guestHome);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(HomePage), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'HomePage preserves approved Light Theme tokens and uses Dark Theme tokens with CTA states',
    (WidgetTester tester) async {
      await pumpToHomePage(tester, size: const Size(375, 812), dpr: 1.0);

      // Verify Light Theme visual source-of-truth tokens
      Scaffold homeScaffold() => tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(HomePage),
          matching: find.byType(Scaffold),
        ),
      );
      Container searchCardContainer() => tester.widget<Container>(
        find
            .descendant(
              of: find.byKey(const Key('home_search_card')),
              matching: find.byType(Container),
            )
            .first,
      );
      ElevatedButton searchCtaButton() => tester.widget<ElevatedButton>(
        find.byKey(const Key('home_search_button')),
      );
      Material shortcutMaterial(Key cardKey) => tester.widget<Material>(
        find
            .ancestor(of: find.byKey(cardKey), matching: find.byType(Material))
            .first,
      );
      Container shortcutBorderContainer(Key cardKey) =>
          tester.widget<Container>(
            find
                .descendant(
                  of: find.byKey(cardKey),
                  matching: find.byType(Container),
                )
                .first,
          );

      expect(homeScaffold().backgroundColor, AppColors.lightScaffold);

      final lightSearchDecoration =
          searchCardContainer().decoration! as BoxDecoration;
      expect(lightSearchDecoration.color, AppColors.lightSurface);
      expect(lightSearchDecoration.border, isNull);
      expect(lightSearchDecoration.boxShadow, isNotNull);
      expect(lightSearchDecoration.boxShadow!.length, 1);

      final lightCtaStyle = searchCtaButton().style!;
      expect(
        lightCtaStyle.backgroundColor?.resolve(<WidgetState>{}),
        AppColors.onboardingButtonNavy,
      );
      expect(
        lightCtaStyle.foregroundColor?.resolve(<WidgetState>{}),
        AppColors.white,
      );
      expect(
        lightCtaStyle.backgroundColor?.resolve(<WidgetState>{
          WidgetState.disabled,
        }),
        AppColors.lightCardBorder,
      );
      expect(
        lightCtaStyle.foregroundColor?.resolve(<WidgetState>{
          WidgetState.disabled,
        }),
        AppColors.lightTextMuted,
      );

      expect(
        shortcutMaterial(const Key('home_connecting_journey_card')).color,
        AppColors.lightSurface,
      );
      final lightShortcutDeco =
          shortcutBorderContainer(
                const Key('home_connecting_journey_card'),
              ).decoration!
              as BoxDecoration;
      expect(
        (lightShortcutDeco.border! as Border).top.color,
        AppColors.lightCardBorder,
      );
      expect(lightShortcutDeco.boxShadow, isNull);

      // Switch dynamically to Dark Theme via ThemeBloc (no restart)
      getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.dark));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      expect(homeScaffold().backgroundColor, AppColors.darkScaffold);

      final darkSearchDecoration =
          searchCardContainer().decoration! as BoxDecoration;
      expect(darkSearchDecoration.color, AppColors.darkSurface);
      expect(darkSearchDecoration.border, isNotNull);
      expect(
        (darkSearchDecoration.border! as Border).top.color,
        AppColors.darkCardBorder,
      );
      expect(darkSearchDecoration.boxShadow, isNull);

      final darkCtaStyle = searchCtaButton().style!;
      expect(
        darkCtaStyle.backgroundColor?.resolve(<WidgetState>{}),
        AppColors.secondary,
      );
      expect(
        darkCtaStyle.foregroundColor?.resolve(<WidgetState>{}),
        AppColors.white,
      );
      expect(
        darkCtaStyle.backgroundColor?.resolve(<WidgetState>{
          WidgetState.disabled,
        }),
        AppColors.darkCardBorder,
      );
      expect(
        darkCtaStyle.foregroundColor?.resolve(<WidgetState>{
          WidgetState.disabled,
        }),
        AppColors.darkTextMuted,
      );

      expect(
        shortcutMaterial(const Key('home_connecting_journey_card')).color,
        AppColors.darkSurface,
      );
      expect(
        shortcutMaterial(const Key('home_ticket_exchange_card')).color,
        AppColors.darkSurface,
      );
      final darkShortcutDeco =
          shortcutBorderContainer(
                const Key('home_ticket_exchange_card'),
              ).decoration!
              as BoxDecoration;
      expect(
        (darkShortcutDeco.border! as Border).top.color,
        AppColors.darkCardBorder,
      );
      expect(darkShortcutDeco.boxShadow, isNull);

      final connectingTitle = tester.widget<Text>(
        find
            .descendant(
              of: find.byKey(const Key('home_connecting_journey_card')),
              matching: find.byType(Text),
            )
            .first,
      );
      expect(connectingTitle.style?.color, AppColors.darkTextPrimary);

      // Switch back to Light Theme dynamically
      getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.light));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(homeScaffold().backgroundColor, AppColors.lightScaffold);
    },
  );

  testWidgets(
    'HomePage respects ThemeMode.system Light and Dark device brightness dynamically',
    (WidgetTester tester) async {
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;

      await pumpToHomePage(tester, size: const Size(375, 812), dpr: 1.0);
      getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.system));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.themeMode, ThemeMode.system);

      Scaffold homeScaffold() => tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(HomePage),
          matching: find.byType(Scaffold),
        ),
      );

      expect(homeScaffold().backgroundColor, AppColors.lightScaffold);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byType(HomePage))).brightness,
        Brightness.dark,
      );
      expect(homeScaffold().backgroundColor, AppColors.darkScaffold);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      await tester.pumpAndSettle();
      expect(homeScaffold().backgroundColor, AppColors.lightScaffold);
    },
  );

  testWidgets(
    'HomePage renders cleanly in Light/Dark, EN/BN across 320x640, 375x812, and 1080x2340',
    (WidgetTester tester) async {
      const viewports = <({Size size, double dpr})>[
        (size: Size(320, 640), dpr: 1.0),
        (size: Size(375, 812), dpr: 1.0),
        (size: Size(1080, 2340), dpr: 3.0),
      ];

      await pumpToHomePage(
        tester,
        languageCode: 'en',
        size: viewports.first.size,
        dpr: viewports.first.dpr,
      );

      for (final lang in const <String>['en', 'bn']) {
        getIt<LocaleBloc>().add(LocaleChanged(lang));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        for (final mode in const <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
          getIt<ThemeBloc>().add(ThemeChanged(mode));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          for (final vp in viewports) {
            tester.view.physicalSize = vp.size;
            tester.view.devicePixelRatio = vp.dpr;
            await tester.pumpAndSettle();

            final scaffold = tester.widget<Scaffold>(
              find.descendant(
                of: find.byType(HomePage),
                matching: find.byType(Scaffold),
              ),
            );
            expect(
              scaffold.backgroundColor,
              mode == ThemeMode.dark
                  ? AppColors.darkScaffold
                  : AppColors.lightScaffold,
            );
            expect(find.byType(HomePage), findsOneWidget);
            expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
            expect(find.byKey(const Key('home_search_card')), findsOneWidget);
            expect(find.byKey(const Key('home_search_button')), findsOneWidget);
            expect(tester.takeException(), isNull);
          }
        }
      }
    },
  );
}
