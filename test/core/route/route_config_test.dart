import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:jatra_nova/features/authentication/presentation/pages/login_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/register_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/welcome_page.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/language_selection_page.dart';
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
    },
  );

  testWidgets(
    'guest attempting My Tickets, Profile, Notifications, or signed-in Home is redirected to Login without loops',
    (WidgetTester tester) async {
      await bootPastSplash(tester);

      final router = getIt<AppRoute>().router;

      for (final protectedPath in const <String>[
        RoutePath.myTickets,
        RoutePath.profile,
        RoutePath.notifications,
        RoutePath.home,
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
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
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
    'first-launch Welcome -> Login -> Back -> Welcome, Welcome -> Registration -> Back -> Welcome, and Welcome -> Guest Home -> Back -> Welcome',
    (WidgetTester tester) async {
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

      // Welcome -> Continue as Guest -> System Back -> Welcome
      await tester.tap(find.byKey(const Key('welcome_guest_button')));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, RoutePath.welcome);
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

      // Guest Home -> Login (via bottom nav) -> System Back -> Guest Home
      await tester.tap(find.text('Login'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.path, RoutePath.login);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );

      // Guest Home -> Login -> Registration -> System Back -> Login -> System Back -> Guest Home
      await tester.tap(find.text('Login'));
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
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.path,
        RoutePath.guestHome,
      );

      // Guest Home -> Login -> Forgot Password -> Back -> Login -> Back -> Guest Home
      await tester.tap(find.text('Login'));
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
}
