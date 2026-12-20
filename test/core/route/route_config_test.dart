import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/utils/app_exit_handler.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/widgets/app_bottom_nav_bar.dart';
import 'package:jatra_nova/core/widgets/main_shell_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/login_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/register_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/welcome_page.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/pages/transit_page.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/language_selection_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_buses_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/profile_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/my_tickets_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeAppExitHandler implements IAppExitHandler {
  int exitCallCount = 0;

  @override
  Future<void> exitApp() async {
    exitCallCount++;
  }
}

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

  testWidgets(
    'returning unauthenticated user skips Language Selection and Welcome and lands on Guest Home',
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

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(LanguageSelectionPage), findsNothing);
      expect(find.byType(WelcomePage), findsNothing);
      expect(
        getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );
    },
  );

  Future<void> bootPastSplash(WidgetTester tester) async {
    setViewport(tester);
    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'guest can access public Guest Home, Search, and Search Results routes without redirect',
    (WidgetTester tester) async {
      await bootPastSplash(tester);

      final router = getIt<AppRoute>().router;

      router.go(RoutePath.guestHome);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );
      expect(find.byType(HomePage), findsOneWidget);

      router.go(RoutePath.search);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, RoutePath.search);

      router.go(RoutePath.searchResults);
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.searchResults,
      );

      router.go(RoutePath.busDetails);
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.busDetails,
      );

      router.go(RoutePath.connectionDetails);
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.connectionDetails,
      );

      router.go(RoutePath.seatSelection);
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.seatSelection,
      );
    },
  );

  testWidgets(
    'guest can access public My Tickets and Profile, while protected routes redirect to Login without loops',
    (WidgetTester tester) async {
      await bootPastSplash(tester);

      final router = getIt<AppRoute>().router;

      for (final publicPath in const <String>[
        RoutePath.myTickets,
        RoutePath.profile,
        RoutePath.helpSupport,
        RoutePath.about,
        RoutePath.privacyPolicy,
        RoutePath.termsConditions,
      ]) {
        router.go(publicPath);
        await tester.pumpAndSettle();
        expect(
          router.routeInformationProvider.value.uri.path,
          publicPath,
          reason: 'Guest accessing $publicPath should not redirect to Login',
        );
        expect(find.byType(LoginPage), findsNothing);
      }

      for (final protectedPath in const <String>[
        RoutePath.notifications,
        RoutePath.home,
        RoutePath.editProfile,
        RoutePath.savedPassengers,
        RoutePath.addSavedPassenger,
        RoutePath.editSavedPassenger,
        RoutePath.myBookings,
        RoutePath.notificationPreferences,
      ]) {
        router.go(protectedPath);
        await tester.pumpAndSettle();
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.login,
          reason: 'Guest accessing $protectedPath should redirect to Login',
        );
        expect(find.byType(LoginPage), findsOneWidget);
      }
    },
  );

  testWidgets(
    'authenticated user can access protected routes without redirect',
    (WidgetTester tester) async {
      await getIt<IPreferencesService>().setOnboardingCompleted(true);
      getIt<SessionBloc>().add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );

      await bootPastSplash(tester);

      final router = getIt<AppRoute>().router;

      for (final protectedPath in const <String>[
        RoutePath.home,
        RoutePath.myTickets,
        RoutePath.profile,
        RoutePath.notifications,
      ]) {
        router.go(protectedPath);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();
        expect(
          router.routeInformationProvider.value.uri.path,
          protectedPath,
          reason: 'Authenticated user should stay on $protectedPath',
        );
      }
    },
  );

  testWidgets(
    'returning authenticated user skips Onboarding, Language Selection, and Welcome and lands on Authenticated Home',
    (WidgetTester tester) async {
      await getIt<IPreferencesService>().setOnboardingCompleted(true);
      getIt<SessionBloc>().add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      setViewport(tester);

      await tester.pumpWidget(const JatraNovaApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(LanguageSelectionPage), findsNothing);
      expect(find.byType(WelcomePage), findsNothing);
      expect(
        getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
        RoutePath.home,
      );
    },
  );

  testWidgets('subsequent launch Guest Home system back exits the app', (
    WidgetTester tester,
  ) async {
    final fakeExitHandler = _FakeAppExitHandler();
    if (getIt.isRegistered<IAppExitHandler>()) {
      getIt.unregister<IAppExitHandler>();
    }
    getIt.registerSingleton<IAppExitHandler>(fakeExitHandler);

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
    expect(
      getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
      RoutePath.guestHome,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(fakeExitHandler.exitCallCount, 1);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets(
    'subsequent launch Authenticated Home system back exits the app',
    (WidgetTester tester) async {
      final fakeExitHandler = _FakeAppExitHandler();
      if (getIt.isRegistered<IAppExitHandler>()) {
        getIt.unregister<IAppExitHandler>();
      }
      getIt.registerSingleton<IAppExitHandler>(fakeExitHandler);

      await getIt<IPreferencesService>().setOnboardingCompleted(true);
      getIt<SessionBloc>().add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      setViewport(tester);

      await tester.pumpWidget(const JatraNovaApp());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1600));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(
        getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
        RoutePath.home,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(fakeExitHandler.exitCallCount, 1);
      expect(find.byType(HomePage), findsOneWidget);
    },
  );

  testWidgets(
    'first-launch Welcome -> Login -> Back -> Welcome, Welcome -> Registration -> Back -> Welcome, and Welcome -> Guest Home -> System Back -> Exit (never returns to Welcome)',
    (WidgetTester tester) async {
      final fakeExitHandler = _FakeAppExitHandler();
      if (getIt.isRegistered<IAppExitHandler>()) {
        getIt.unregister<IAppExitHandler>();
      }
      getIt.registerSingleton<IAppExitHandler>(fakeExitHandler);

      await bootPastSplash(tester);
      final router = getIt<AppRoute>().router;

      router.go(RoutePath.welcome);
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);

      // Welcome -> Login -> System Back -> Welcome
      await tester.tap(find.byKey(const Key('welcome_login_button')));
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, RoutePath.welcome);

      // Welcome -> Registration -> System Back -> Welcome
      await tester.tap(find.byKey(const Key('welcome_register_button')));
      await tester.pumpAndSettle();
      expect(find.byType(RegisterPage), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, RoutePath.welcome);

      // Welcome -> Continue as Guest -> Guest Home as root -> System Back -> Exit
      await tester.tap(find.byKey(const Key('welcome_guest_button')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(WelcomePage), findsNothing);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );
      expect(router.canPop(), isFalse);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(fakeExitHandler.exitCallCount, 1);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(WelcomePage), findsNothing);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );
    },
  );

  testWidgets(
    'Guest Home -> Login -> Back -> Guest Home, and Guest Home -> Login -> Registration -> Back -> Login -> Back -> Guest Home',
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

      expect(find.byType(HomePage), findsOneWidget);
      final router = getIt<AppRoute>().router;
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );

      // Guest Home -> Profile -> Login -> System Back -> Profile -> System Back -> Guest Home
      await tester.tap(find.text('Profile'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile_login_button')));
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, RoutePath.login);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );

      // Guest Home -> Login -> Registration -> System Back -> Login -> System Back -> Guest Home
      router.push(RoutePath.login);
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);

      await tester.tap(find.byKey(const Key('login_register_link_button')));
      await tester.pumpAndSettle();
      expect(find.byType(RegisterPage), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.register,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, RoutePath.login);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );

      // Guest Home -> Login -> Forgot Password -> Back -> Login -> Back -> Guest Home
      router.push(RoutePath.login);
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);

      await tester.tap(find.byKey(const Key('login_forgot_password_button')));
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.forgotPassword,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, RoutePath.login);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );
    },
  );

  testWidgets('system back on Welcome invokes app exit handler', (
    WidgetTester tester,
  ) async {
    final fakeExitHandler = _FakeAppExitHandler();
    if (getIt.isRegistered<IAppExitHandler>()) {
      getIt.unregister<IAppExitHandler>();
    }
    getIt.registerSingleton<IAppExitHandler>(fakeExitHandler);

    await bootPastSplash(tester);
    final router = getIt<AppRoute>().router;
    router.go(RoutePath.welcome);
    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(fakeExitHandler.exitCallCount, 1);
    expect(find.byType(WelcomePage), findsOneWidget);
  });

  testWidgets(
    'authenticated user logs out from Profile to Guest Home, preserves prefs, and blocks protected routes',
    (WidgetTester tester) async {
      final fakeExitHandler = _FakeAppExitHandler();
      if (getIt.isRegistered<IAppExitHandler>()) {
        getIt.unregister<IAppExitHandler>();
      }
      getIt.registerSingleton<IAppExitHandler>(fakeExitHandler);

      final prefs = getIt<IPreferencesService>();
      await prefs.setOnboardingCompleted(true);
      await prefs.setSelectedLanguage('en');
      getIt<SessionBloc>().add(
        const SessionStarted(userId: 'user_rahim', rememberMe: true),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );

      await bootPastSplash(tester);
      final router = getIt<AppRoute>().router;
      expect(find.byType(HomePage), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, RoutePath.home);

      await tester.tap(find.text('Profile'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, RoutePath.profile);

      await tester.ensureVisible(
        find.byKey(const Key('profile_logout_button')),
      );
      await tester.tap(find.byKey(const Key('profile_logout_button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('confirmation_dialog_confirm_button')),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomePage), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );
      expect(getIt<SessionBloc>().state.isAuthenticated, isFalse);
      expect(getIt<SessionBloc>().state.showSessionExpiredNotice, isFalse);
      expect(find.byType(SnackBar), findsNothing);
      expect(prefs.sessionUserId, isNull);
      expect(prefs.rememberMe, isFalse);
      expect(prefs.onboardingCompleted, isTrue);
      expect(prefs.selectedLanguage, 'en');

      for (final protectedPath in <String>[
        RoutePath.notifications,
        RoutePath.home,
      ]) {
        router.go(protectedPath);
        await tester.pumpAndSettle();
        expect(find.byType(LoginPage), findsOneWidget);
        expect(router.routeInformationProvider.value.uri.path, RoutePath.login);
      }

      for (final publicPath in <String>[
        RoutePath.myTickets,
        RoutePath.profile,
      ]) {
        router.go(publicPath);
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, publicPath);
        expect(find.byType(LoginPage), findsNothing);
      }
      expect(find.byKey(const Key('profile_login_button')), findsOneWidget);

      router.go(RoutePath.guestHome);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(fakeExitHandler.exitCallCount, 1);
      expect(find.byType(ProfilePage), findsNothing);
    },
  );

  testWidgets(
    'stale persistent session shows sessionExpiredNotice once on Guest Home',
    (WidgetTester tester) async {
      await tester.runAsync(() async {
        await getIt.reset();
        await AppDatabase.resetConfiguration();
        await AppDatabase.configureForTesting(
          databaseFactory: databaseFactoryFfi,
          databasePath: inMemoryDatabasePath,
        );
        SharedPreferences.setMockInitialValues(<String, Object>{
          'onboarding_completed': true,
          'selected_language': 'en',
          'remember_me': true,
          'session_user_id': 'non_existent_user',
        });
        await configureInjection();
        getIt<LocaleBloc>().add(const LocaleInitialized());
        getIt<SessionBloc>().add(const SessionRestored());
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });

      await bootPastSplash(tester);
      final router = getIt<AppRoute>().router;
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );

      final l10n = AppLocalizations.of(tester.element(find.byType(HomePage)))!;
      expect(find.text(l10n.sessionExpiredNotice), findsOneWidget);
      expect(getIt<SessionBloc>().state.showSessionExpiredNotice, isFalse);

      // Dismiss snackbar and navigate to login and back; notice must not repeat.
      ScaffoldMessenger.of(
        tester.element(find.byType(HomePage)),
      ).removeCurrentSnackBar();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      router.push(RoutePath.login);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();

      expect(find.text(l10n.sessionExpiredNotice), findsNothing);
    },
  );

  group('StatefulShellRoute.indexedStack - Step B Integration', () {
    testWidgets(
      'router configures exactly 3 shell branches, hides bottom nav on secondary routes, and preserves branch state across tab switches',
      (WidgetTester tester) async {
        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await bootPastSplash(tester);

        final router = getIt<AppRoute>().router;
        final shellRoutes = router.configuration.routes
            .whereType<StatefulShellRoute>()
            .toList();
        expect(shellRoutes.length, 1);
        expect(shellRoutes.single.branches.length, 3);

        // Tab 0: Guest Home renders inside MainShellPage with AppBottomNavBar
        expect(find.byType(MainShellPage), findsOneWidget);
        expect(find.byType(HomePage), findsOneWidget);
        expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        expect(
          tester
              .widget<NavigationBar>(find.byKey(const Key('app_bottom_nav')))
              .selectedIndex,
          0,
        );

        // Mutate Home state (swap From/To locations)
        await tester.tap(find.byKey(const Key('home_swap_button')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('home_from_field')),
            matching: find.text('Chattogram'),
          ),
          findsOneWidget,
        );

        // Tab 1: My Tickets renders inside MainShellPage & enters text to test state preservation
        await tester.tap(find.text('My Tickets'));
        await tester.pumpAndSettle();
        expect(find.byType(MainShellPage), findsOneWidget);
        expect(find.byType(MyTicketsPage), findsOneWidget);
        expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        expect(
          tester
              .widget<NavigationBar>(find.byKey(const Key('app_bottom_nav')))
              .selectedIndex,
          1,
        );
        await tester.enterText(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          'JTN-KEEP-42',
        );
        await tester.pump();

        // Tab 2: Profile renders inside MainShellPage
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.byType(MainShellPage), findsOneWidget);
        expect(find.byType(ProfilePage), findsOneWidget);
        expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        expect(
          tester
              .widget<NavigationBar>(find.byKey(const Key('app_bottom_nav')))
              .selectedIndex,
          2,
        );

        // Switch back to My Tickets: entered ticket number is preserved by IndexedStack
        await tester.tap(find.text('My Tickets'));
        await tester.pumpAndSettle();
        final ticketField = tester.widget<TextField>(
          find.byKey(const Key('my_tickets_ticket_number_field')),
        );
        expect(ticketField.controller?.text, 'JTN-KEEP-42');

        // Switch back to Home: swapped locations are preserved by IndexedStack
        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('home_from_field')),
            matching: find.text('Chattogram'),
          ),
          findsOneWidget,
        );

        // Secondary routes sit above MainShellPage and hide AppBottomNavBar
        for (final path in const <String>[
          RoutePath.login,
          RoutePath.register,
          RoutePath.forgotPassword,
          RoutePath.search,
          RoutePath.searchResults,
          RoutePath.busDetails,
          RoutePath.connectionDetails,
          RoutePath.seatSelection,
        ]) {
          router.push(path);
          await tester.pumpAndSettle();
          expect(
            find.byType(AppBottomNavBar),
            findsNothing,
            reason: 'Bottom nav must be hidden on secondary route $path',
          );
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        }
      },
    );

    testWidgets(
      'centralized Android Back switches My Tickets & Profile to Home without exiting, and exits at Home root',
      (WidgetTester tester) async {
        final fakeExitHandler = _FakeAppExitHandler();
        if (getIt.isRegistered<IAppExitHandler>()) {
          getIt.unregister<IAppExitHandler>();
        }
        getIt.registerSingleton<IAppExitHandler>(fakeExitHandler);

        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await bootPastSplash(tester);

        final router = getIt<AppRoute>().router;
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.guestHome,
        );

        // Back from My Tickets -> switches to Home (does not exit)
        await tester.tap(find.text('My Tickets'));
        await tester.pumpAndSettle();
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.myTickets,
        );

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();
        expect(fakeExitHandler.exitCallCount, 0);
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.guestHome,
        );
        expect(
          tester
              .widget<NavigationBar>(find.byKey(const Key('app_bottom_nav')))
              .selectedIndex,
          0,
        );

        // Back from Profile -> switches to Home (does not exit)
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.profile,
        );

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();
        expect(fakeExitHandler.exitCallCount, 0);
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.guestHome,
        );

        // Back from Home root -> invokes IAppExitHandler.exitApp()
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(fakeExitHandler.exitCallCount, 1);
      },
    );

    testWidgets(
      'authenticated user normalizes /guest-home to /home, login lands on /home, and SearchBusesPage fallback respects auth',
      (WidgetTester tester) async {
        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await bootPastSplash(tester);

        final router = getIt<AppRoute>().router;

        // Guest SearchBusesPage fallback -> /guest-home
        router.go(RoutePath.search);
        await tester.pumpAndSettle();
        expect(find.byType(SearchBusesPage), findsOneWidget);
        expect(find.byType(AppBottomNavBar), findsNothing);
        await tester.tap(find.byKey(const Key('search_buses_back_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.guestHome,
        );

        // Login from Profile -> lands on /home with Home branch active
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_login_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'rahim@jatranova.demo',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Demo@1234',
        );
        await tester.ensureVisible(
          find.byKey(const Key('login_submit_button')),
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();

        expect(router.routeInformationProvider.value.uri.path, RoutePath.home);
        expect(
          tester
              .widget<NavigationBar>(find.byKey(const Key('app_bottom_nav')))
              .selectedIndex,
          0,
        );

        // Authenticated user hitting /guest-home normalizes to /home
        router.go(RoutePath.guestHome);
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, RoutePath.home);

        // Authenticated SearchBusesPage fallback -> /home
        router.go(RoutePath.search);
        await tester.pumpAndSettle();
        expect(find.byType(SearchBusesPage), findsOneWidget);
        await tester.tap(find.byKey(const Key('search_buses_back_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, RoutePath.home);
      },
    );

    testWidgets(
      'HomePage omits Transit and Ticket Flex shortcut cards, Guest Profile hides Account Features and Support & Info, and Authenticated Profile exposes Ticket Flex',
      (WidgetTester tester) async {
        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await bootPastSplash(tester);

        expect(
          find.byKey(const Key('home_connecting_journey_card')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('home_ticket_exchange_card')),
          findsNothing,
        );

        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.byType(ProfilePage), findsOneWidget);
        expect(
          find.byKey(const Key('profile_account_features_section')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('profile_support_info_section')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('profile_restricted_ticket_flex')),
          findsNothing,
        );

        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        for (var i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find
              .byKey(const Key('profile_ticket_flex_hub_tile'))
              .evaluate()
              .isNotEmpty) {
            break;
          }
        }
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('profile_ticket_flex_hub_tile')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_support_info_section')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'navigating to /ticket-details without valid TicketDetailsArgs renders validation fallback safely',
      (WidgetTester tester) async {
        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await bootPastSplash(tester);

        final router = getIt<AppRoute>().router;
        router.push(RoutePath.ticketDetails);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
        expect(find.byType(AppBottomNavBar), findsNothing);
      },
    );

    testWidgets(
      'protected /cancel-ticket and /refund-status redirect guests to /login and validate arguments when authenticated',
      (WidgetTester tester) async {
        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await bootPastSplash(tester);

        final router = getIt<AppRoute>().router;
        router.go(RoutePath.cancelTicket);
        await tester.pumpAndSettle();
        expect(find.byType(LoginPage), findsOneWidget);

        router.go(RoutePath.refundStatus);
        await tester.pumpAndSettle();
        expect(find.byType(LoginPage), findsOneWidget);

        // Log in via Demo Quick Fill / seeded credentials -> verify protected route args validation.
        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'rahim@jatranova.demo',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Demo@1234',
        );
        await tester.ensureVisible(
          find.byKey(const Key('login_submit_button')),
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, RoutePath.home);

        router.push(RoutePath.cancelTicket);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('invalid_route_args_back_button')),
        );
        await tester.pumpAndSettle();

        router.push(RoutePath.refundStatus);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'protected Ticket Flex, Incoming, and Demo Operator routes block guests and open cleanly when authenticated',
      (WidgetTester tester) async {
        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await bootPastSplash(tester);

        final router = getIt<AppRoute>().router;

        for (final protectedPath in const <String>[
          RoutePath.exchange,
          RoutePath.ticketFlexCreate,
          RoutePath.ticketFlexIncoming,
          RoutePath.demoOperator,
        ]) {
          router.go(protectedPath);
          await tester.pumpAndSettle();
          expect(
            find.byType(LoginPage),
            findsOneWidget,
            reason: 'Guest accessing $protectedPath should redirect to Login',
          );
        }

        // Authenticate Rahim
        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'rahim@jatranova.demo',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Demo@1234',
        );
        await tester.ensureVisible(
          find.byKey(const Key('login_submit_button')),
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, RoutePath.home);

        // Missing/invalid /ticket-flex/create args renders validation fallback
        router.push(RoutePath.ticketFlexCreate);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
        expect(find.byType(AppBottomNavBar), findsNothing);
        await tester.tap(
          find.byKey(const Key('invalid_route_args_back_button')),
        );
        await tester.pumpAndSettle();

        // /exchange, /ticket-flex/incoming, /settings/demo-operator, /notifications load cleanly above shell
        for (final path in const <String>[
          RoutePath.exchange,
          RoutePath.ticketFlexIncoming,
          RoutePath.demoOperator,
          RoutePath.notifications,
        ]) {
          router.push(path);
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 150)),
          );
          await tester.pumpAndSettle();
          expect(router.routeInformationProvider.value.uri.path, path);
          expect(find.byType(AppBottomNavBar), findsNothing);

          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        }

        // Navigate to Profile tab and verify Demo Operator & Ticket Flex entries
        router.go(RoutePath.profile);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('profile_demo_operator_tile')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_ticket_flex_hub_tile')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_notifications_inbox_tile')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'guest and authenticated users can open Transit Overview conditionally from zero-direct Search Results, launch Transit-filtered Search Results, and pop back cleanly',
      (WidgetTester tester) async {
        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await bootPastSplash(tester);

        final router = getIt<AppRoute>().router;

        // 1. Guest flow from Guest Home -> Search Dhaka -> Bogura -> Find Transit Journey -> TransitPage -> SearchResultsPage -> Back -> Guest Home
        await tester.tap(find.byKey(const Key('home_to_field')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('city_tile_stop_bgr')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('home_search_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('search_results_find_transit_button')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('search_results_find_transit_button')),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TransitPage), findsOneWidget);
        expect(find.byType(AppBottomNavBar), findsNothing);
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.connectingJourney,
        );

        await tester.ensureVisible(
          find.byKey(const Key('transit_search_button')),
        );
        await tester.tap(find.byKey(const Key('transit_search_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(SearchResultsPage), findsOneWidget);
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.searchResults,
        );
        expect(
          find.byKey(
            const Key('search_result_card_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
          ),
          findsOneWidget,
        );

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(TransitPage), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(SearchResultsPage), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(HomePage), findsOneWidget);
        expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        expect(
          router.routeInformationProvider.value.uri.path,
          RoutePath.guestHome,
        );

        // 2. Authenticate Rahim and verify identical conditional Transit Overview + Search flow
        router.go(RoutePath.login);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('login_email_field')),
          'rahim@jatranova.demo',
        );
        await tester.enterText(
          find.byKey(const Key('login_password_field')),
          'Demo@1234',
        );
        await tester.ensureVisible(
          find.byKey(const Key('login_submit_button')),
        );
        await tester.tap(find.byKey(const Key('login_submit_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, RoutePath.home);

        await tester.tap(find.byKey(const Key('home_to_field')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('city_tile_stop_bgr')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('home_search_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('search_results_find_transit_button')),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TransitPage), findsOneWidget);
        expect(find.byType(AppBottomNavBar), findsNothing);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, RoutePath.home);
      },
    );
  });
}
