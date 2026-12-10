import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/widgets/main_shell_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/forgot_password_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/login_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/register_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/welcome_page.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/language_selection_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_1.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_2.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_3.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/splash_page.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_bloc.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ViewportSpec {
  const _ViewportSpec(this.name, this.size);

  final String name;
  final Size size;
}

const List<_ViewportSpec> _portraitViewports = <_ViewportSpec>[
  _ViewportSpec('Small Phone (320x640)', Size(320, 640)),
  _ViewportSpec('Compact Phone (360x740)', Size(360, 740)),
  _ViewportSpec('Standard Phone (375x812)', Size(375, 812)),
  _ViewportSpec('Large Phone (393x873)', Size(393, 873)),
  _ViewportSpec('Large Display Phone (430x932)', Size(430, 932)),
];

const List<_ViewportSpec> _landscapeViewports = <_ViewportSpec>[
  _ViewportSpec('Compact Landscape (640x360)', Size(640, 360)),
  _ViewportSpec('Standard Landscape (812x375)', Size(812, 375)),
];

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

  Future<void> pumpScreen(
    WidgetTester tester, {
    required Widget child,
    required Size size,
    Locale locale = const Locale('en'),
    bool withKeyboard = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    if (withKeyboard) {
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
    } else {
      tester.view.resetViewInsets();
    }

    final router = GoRouter(
      initialLocation: '/test',
      routes: <RouteBase>[
        GoRoute(path: '/test', builder: (_, _) => child),
        GoRoute(
          path: RoutePath.onboarding,
          builder: (_, _) => const SizedBox(),
        ),
        GoRoute(path: RoutePath.guestHome, builder: (_, _) => const SizedBox()),
        GoRoute(path: RoutePath.home, builder: (_, _) => const SizedBox()),
        GoRoute(
          path: RoutePath.languageSelection,
          builder: (_, _) => const SizedBox(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
          BlocProvider<SessionBloc>.value(value: getIt<SessionBloc>()),
          BlocProvider<SearchBloc>.value(value: getIt<SearchBloc>()),
        ],
        child: ScreenUtilInit(
          designSize: const Size(
            AppConstants.designWidth,
            AppConstants.designHeight,
          ),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (_, _) => MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    if (child is SplashPage) {
      await tester.pump(const Duration(milliseconds: 1600));
    }
    await tester.pump();
  }

  final screens = <String, Widget Function()>{
    'SplashPage': () => const SplashPage(),
    'OnboardingPage1': () => const OnboardingPage1(),
    'OnboardingPage2': () => const OnboardingPage2(),
    'OnboardingPage3': () => const OnboardingPage3(),
    'LanguageSelectionPage': () => const LanguageSelectionPage(),
    'WelcomePage': () => const WelcomePage(),
    'LoginPage': () => const LoginPage(),
    'RegisterPage': () => const RegisterPage(),
    'ForgotPasswordPage': () => const ForgotPasswordPage(),
    'HomePage': () => const HomePage(),
  };

  for (final viewport in _portraitViewports) {
    testWidgets(
      '${viewport.name} renders all 10 screens in English and Bangla without overflow',
      (WidgetTester tester) async {
        for (final locale in const <Locale>[Locale('en'), Locale('bn')]) {
          for (final entry in screens.entries) {
            await pumpScreen(
              tester,
              child: entry.value(),
              size: viewport.size,
              locale: locale,
            );
            final exception = tester.takeException();
            expect(
              exception,
              isNull,
              reason:
                  '${entry.key} threw exception on ${viewport.name} (${locale.languageCode}): $exception',
            );
          }
        }
      },
    );
  }

  for (final viewport in _landscapeViewports) {
    testWidgets('${viewport.name} renders all 10 screens without overflow', (
      WidgetTester tester,
    ) async {
      for (final entry in screens.entries) {
        await pumpScreen(tester, child: entry.value(), size: viewport.size);
        final exception = tester.takeException();
        expect(
          exception,
          isNull,
          reason:
              '${entry.key} threw exception on ${viewport.name}: $exception',
        );
      }
    });
  }

  testWidgets(
    'LoginPage, RegisterPage, and ForgotPasswordPage handle open keyboard on Small Phone (320x640) without overflow',
    (WidgetTester tester) async {
      for (final entry in <String, Widget Function()>{
        'LoginPage': () => const LoginPage(),
        'RegisterPage': () => const RegisterPage(),
        'ForgotPasswordPage': () => const ForgotPasswordPage(),
      }.entries) {
        await pumpScreen(
          tester,
          child: entry.value(),
          size: const Size(320, 640),
          withKeyboard: true,
        );
        final exception = tester.takeException();
        expect(
          exception,
          isNull,
          reason:
              '${entry.key} threw exception with keyboard open on 320x640: $exception',
        );
      }
    },
  );

  testWidgets(
    'MainShellPage with Authenticated HomePage renders centralized Bottom Navigation without overflow on Small Phone (320x640) in English and Bangla',
    (WidgetTester tester) async {
      getIt<SessionBloc>().add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      for (final locale in const <Locale>[Locale('en'), Locale('bn')]) {
        await pumpScreen(
          tester,
          child: MainShellPage.preview(
            body: const HomePage(),
            selectedIndex: 0,
            onDestinationSelected: (_) {},
          ),
          size: const Size(320, 640),
          locale: locale,
        );
        expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
