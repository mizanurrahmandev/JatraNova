import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/widgets/app_bottom_nav_bar.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/profile_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/my_tickets_page.dart';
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
    Size size = const Size(375, 812),
    double dpr = 1.0,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> pumpAppToHome(
    WidgetTester tester, {
    bool authenticated = false,
    String languageCode = 'en',
    String themeMode = 'light',
    Size size = const Size(375, 812),
  }) async {
    final prefs = getIt<IPreferencesService>();
    await prefs.setOnboardingCompleted(true);
    await prefs.setSelectedLanguage(languageCode);
    await prefs.setThemeMode(themeMode);
    getIt<LocaleBloc>().add(const LocaleInitialized());
    getIt<ThemeBloc>().add(const ThemeInitialized());
    if (authenticated) {
      getIt<SessionBloc>().add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }

    setViewport(tester, size: size);
    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
  }

  group('AppBottomNavBar', () {
    testWidgets(
      'displays 3 items without Search and switches root tabs cleanly for Guest',
      (WidgetTester tester) async {
        await pumpAppToHome(tester);

        final router = getIt<AppRoute>().router;
        expect(find.byType(AppBottomNavBar), findsOneWidget);
        expect(find.byType(HomePage), findsOneWidget);
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          0,
        );
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .destinations
              .length,
          3,
        );
        expect(find.text('Search'), findsNothing);

        // Home -> My Tickets
        await tester.tap(find.text('My Tickets'));
        await tester.pumpAndSettle();
        expect(find.byType(MyTicketsPage), findsOneWidget);
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.myTickets,
        );
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          1,
        );
        expect(router.canPop(), isFalse);

        // My Tickets -> Profile
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.byType(ProfilePage), findsOneWidget);
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.profile,
        );
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          2,
        );
        expect(router.canPop(), isFalse);

        // Profile -> Home (Guest Home, not redirected to Login)
        await tester.tap(find.text('Home'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(HomePage), findsOneWidget);
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.guestHome,
        );
        expect(router.canPop(), isFalse);
      },
    );

    testWidgets(
      'switches root tabs cleanly for Authenticated users including Home -> RoutePath.home',
      (WidgetTester tester) async {
        await pumpAppToHome(tester, authenticated: true);

        final router = getIt<AppRoute>().router;
        expect(router.routeInformationProvider.value.uri.path, RoutePath.home);

        await tester.tap(find.text('Profile'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ProfilePage), findsOneWidget);

        await tester.tap(find.text('Home'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(HomePage), findsOneWidget);
        expect(router.routeInformationProvider.value.uri.path, RoutePath.home);
        expect(router.canPop(), isFalse);
      },
    );

    testWidgets(
      'renders Bangla & English labels cleanly in Light and Dark themes on 320x640 and 375x812',
      (WidgetTester tester) async {
        final prefs = getIt<IPreferencesService>();
        await prefs.setOnboardingCompleted(true);

        for (final size in const <Size>[Size(320, 640), Size(375, 812)]) {
          for (final themeMode in const <String>['light', 'dark']) {
            for (final lang in const <String>['en', 'bn']) {
              await prefs.setSelectedLanguage(lang);
              await prefs.setThemeMode(themeMode);
              getIt<LocaleBloc>().add(const LocaleInitialized());
              getIt<ThemeBloc>().add(const ThemeInitialized());

              setViewport(tester, size: size);
              await tester.pumpWidget(const JatraNovaApp());
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 1600));
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 150)),
              );
              getIt<AppRoute>().router.go(RoutePath.profile);
              await tester.pumpAndSettle();

              final profileLabel = lang == 'bn' ? 'প্রোফাইল' : 'Profile';
              final ticketsLabel = lang == 'bn' ? 'আমার টিকিট' : 'My Tickets';
              final homeLabel = lang == 'bn' ? 'হোম' : 'Home';

              expect(find.byType(ProfilePage), findsOneWidget);
              final navFinder = find.byType(AppBottomNavBar);
              expect(navFinder, findsOneWidget);
              expect(
                find.descendant(of: navFinder, matching: find.text(homeLabel)),
                findsOneWidget,
              );
              expect(
                find.descendant(
                  of: navFinder,
                  matching: find.text(ticketsLabel),
                ),
                findsOneWidget,
              );
              expect(
                find.descendant(
                  of: navFinder,
                  matching: find.text(profileLabel),
                ),
                findsOneWidget,
              );
              expect(tester.takeException(), isNull);
            }
          }
        }
      },
    );
  });
}
