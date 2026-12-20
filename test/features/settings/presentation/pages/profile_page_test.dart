import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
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
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/login_required_dialog.dart';
import 'package:jatra_nova/core/widgets/main_shell_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/login_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/register_page.dart';
import 'package:jatra_nova/features/handover/presentation/pages/ticket_flex_hub_page.dart';
import 'package:jatra_nova/features/handover/presentation/pages/ticket_flex_incoming_page.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/pages/saved_passengers_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/profile_page.dart';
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

  Future<void> pumpToProfile(
    WidgetTester tester, {
    Size size = const Size(1125, 2436),
    double dpr = 3.0,
  }) async {
    await getIt<IPreferencesService>().setOnboardingCompleted(true);
    setViewport(tester, size: size, dpr: dpr);
    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePage), findsOneWidget);
  }

  Future<void> insertCustomUser({
    required String id,
    required String fullName,
    required String mobile,
    String? email,
    String avatarKey = 'initials',
  }) async {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.insert(DbTables.users, <String, Object?>{
      UsersCols.id: id,
      UsersCols.fullName: fullName,
      UsersCols.mobile: mobile,
      UsersCols.email: email,
      UsersCols.credentialHash: 'salt:hash',
      UsersCols.avatarKey: avatarKey,
      UsersCols.createdAt: now,
      UsersCols.updatedAt: now,
    });
  }

  group('ProfilePage - Guest Profile', () {
    testWidgets(
      'renders guest header, App Preferences, Login/Register card, and hides Account Features and Support & Info without extra vertical spacing',
      (WidgetTester tester) async {
        await pumpToProfile(tester);

        expect(find.byKey(const Key('profile_guest_header')), findsOneWidget);
        expect(find.text('Guest User'), findsOneWidget);
        expect(find.byKey(const Key('profile_login_button')), findsOneWidget);
        expect(
          find.byKey(const Key('profile_register_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_app_preferences_section')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('profile_theme_tile')), findsOneWidget);
        expect(find.byKey(const Key('profile_language_tile')), findsOneWidget);
        expect(
          find.byKey(const Key('profile_guest_account_access_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_account_features_section')),
          findsNothing,
        );
        expect(find.text('Account Features'), findsNothing);
        expect(find.text('Login Required'), findsNothing);
        expect(
          find.byKey(const Key('profile_support_info_section')),
          findsNothing,
        );
        expect(find.text('Support & Information'), findsNothing);
        expect(
          find.byKey(const Key('profile_help_support_tile')),
          findsNothing,
        );
        expect(find.byKey(const Key('profile_about_tile')), findsNothing);
        expect(
          find.byKey(const Key('profile_privacy_policy_tile')),
          findsNothing,
        );
        expect(find.byKey(const Key('profile_terms_tile')), findsNothing);
        expect(find.byKey(const Key('profile_logout_button')), findsNothing);
        expect(find.byType(MainShellPage), findsOneWidget);
        expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(ProfilePage),
            matching: find.byType(AppBottomNavBar),
          ),
          findsNothing,
        );
        expect(find.byKey(const Key('profile_bottom_nav')), findsNothing);
        expect(find.byKey(const Key('profile_back_button')), findsNothing);
        expect(find.byIcon(Icons.arrow_back), findsNothing);

        final accessCardBottom = tester
            .getBottomLeft(
              find.byKey(const Key('profile_guest_account_access_card')),
            )
            .dy;
        final footerTop = tester
            .getTopLeft(find.byKey(const Key('profile_footer_skyline')))
            .dy;
        expect(footerTop - accessCardBottom, lessThanOrEqualTo(32.0));
      },
    );

    testWidgets(
      'tapping Login/Register navigates to auth flows cleanly on Guest Profile',
      (WidgetTester tester) async {
        await pumpToProfile(tester);

        expect(
          find.byKey(const Key('profile_restricted_saved_passengers')),
          findsNothing,
        );
        expect(find.byType(LoginRequiredDialog), findsNothing);

        await tester.ensureVisible(
          find.byKey(const Key('profile_register_button')),
        );
        await tester.tap(find.byKey(const Key('profile_register_button')));
        await tester.pumpAndSettle();
        expect(find.byType(RegisterPage), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(ProfilePage), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('profile_login_button')),
        );
        await tester.tap(find.byKey(const Key('profile_login_button')));
        await tester.pumpAndSettle();
        expect(find.byType(LoginPage), findsOneWidget);
      },
    );

    testWidgets(
      'guest profile hides Ticket Flex entries while protected Ticket Flex routes remain blocked',
      (WidgetTester tester) async {
        await pumpToProfile(tester);

        expect(
          find.byKey(const Key('profile_ticket_flex_hub_tile')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('profile_ticket_flex_incoming_tile')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('profile_demo_operator_tile')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('profile_restricted_ticket_flex')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('profile_account_features_section')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('profile_support_info_section')),
          findsNothing,
        );

        final router = getIt<AppRoute>().router;
        for (final protectedRoute in const <String>[
          RoutePath.exchange,
          RoutePath.ticketFlexIncoming,
          RoutePath.demoOperator,
          RoutePath.savedPassengers,
        ]) {
          router.go(protectedRoute);
          await tester.pumpAndSettle();
          expect(find.byType(LoginPage), findsOneWidget);
          expect(find.byType(TicketFlexHubPage), findsNothing);
        }
      },
    );

    testWidgets(
      'switching theme via selector sheet updates MaterialApp and persists preference',
      (WidgetTester tester) async {
        await pumpToProfile(tester);

        MaterialApp app() =>
            tester.widget<MaterialApp>(find.byType(MaterialApp));
        expect(app().themeMode, ThemeMode.light);

        for (final item in <({Key key, ThemeMode mode, String pref})>[
          (
            key: const Key('profile_theme_dark'),
            mode: ThemeMode.dark,
            pref: 'dark',
          ),
          (
            key: const Key('profile_theme_system'),
            mode: ThemeMode.system,
            pref: 'system',
          ),
          (
            key: const Key('profile_theme_light'),
            mode: ThemeMode.light,
            pref: 'light',
          ),
        ]) {
          await tester.ensureVisible(
            find.byKey(const Key('profile_theme_tile')),
          );
          await tester.tap(find.byKey(const Key('profile_theme_tile')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(item.key));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pumpAndSettle();
          expect(app().themeMode, item.mode);
          expect(getIt<IPreferencesService>().themeMode, item.pref);
        }
      },
    );

    testWidgets(
      'switching language updates Guest Profile to Bangla and renders cleanly on 320x640 and 375x812 in Light and Dark themes',
      (WidgetTester tester) async {
        await pumpToProfile(tester, size: const Size(320, 640), dpr: 1.0);

        await tester.ensureVisible(
          find.byKey(const Key('profile_language_tile')),
        );
        await tester.tap(find.byKey(const Key('profile_language_tile')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_language_bn')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 400)),
        );
        await tester.pumpAndSettle();

        expect(find.text('অতিথি ব্যবহারকারী'), findsOneWidget);
        expect(find.text('অ্যাপ পছন্দসমূহ'), findsOneWidget);
        expect(find.text('অ্যাকাউন্ট অ্যাক্সেস'), findsOneWidget);
        expect(find.text('লগইন প্রয়োজন'), findsNothing);
        expect(find.text('অ্যাকাউন্ট সুবিধাসমূহ'), findsNothing);
        expect(find.text('সহায়তা ও তথ্য'), findsNothing);
        expect(getIt<IPreferencesService>().selectedLanguage, 'bn');
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.byKey(const Key('profile_theme_tile')));
        await tester.tap(find.byKey(const Key('profile_theme_tile')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_theme_dark')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Verify 375x812 in Dark & Light Bangla
        setViewport(tester, size: const Size(375, 812), dpr: 1.0);
        await tester.pumpAndSettle();
        expect(find.text('অতিথি ব্যবহারকারী'), findsOneWidget);
        expect(tester.takeException(), isNull);

        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.light));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ProfilePage - Authenticated Profile', () {
    testWidgets(
      'loads actual SQLite user data (full name, mobile, optional email, initials fallback) and hides email when absent',
      (WidgetTester tester) async {
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );

        await pumpToProfile(tester);

        expect(
          find.byKey(const Key('profile_authenticated_header')),
          findsOneWidget,
        );
        expect(find.text('Rahim Ahmed'), findsOneWidget);
        expect(find.text('01711000001'), findsOneWidget);
        expect(find.text('rahim@jatranova.demo'), findsOneWidget);
        expect(find.text('RA'), findsOneWidget);
        expect(
          find.byKey(const Key('profile_authenticated_account_section')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('profile_saved_passengers_tile')),
            matching: find.text('Soon'),
          ),
          findsNothing,
        );
        expect(find.byKey(const Key('profile_logout_button')), findsOneWidget);
        expect(find.byKey(const Key('profile_guest_header')), findsNothing);

        // User with null email and preset avatar
        await tester.runAsync(
          () => insertCustomUser(
            id: 'user_no_email',
            fullName: 'Nadia Sultana',
            mobile: '01911223344',
            email: null,
            avatarKey: 'preset_traveler',
          ),
        );
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_no_email', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Nadia Sultana'), findsOneWidget);
        expect(find.text('01911223344'), findsOneWidget);
        expect(find.byKey(const Key('profile_user_email')), findsNothing);
        expect(
          find.byKey(const Key('profile_avatar_preset_preset_traveler')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'tapping Saved Passengers navigates to real SavedPassengersPage for authenticated users',
      (WidgetTester tester) async {
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );

        await pumpToProfile(tester);

        await tester.ensureVisible(
          find.byKey(const Key('profile_saved_passengers_tile')),
        );
        await tester.tap(
          find.byKey(const Key('profile_saved_passengers_tile')),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(SavedPassengersPage), findsOneWidget);
        expect(
          find.byKey(const Key('saved_passengers_empty_view')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'tapping Ticket Flex and Incoming Ticket Flex entries navigates to TicketFlexHubPage and TicketFlexIncomingPage for authenticated users',
      (WidgetTester tester) async {
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );

        await pumpToProfile(tester);

        expect(
          find.byKey(const Key('profile_ticket_flex_hub_tile')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_ticket_flex_incoming_tile')),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('profile_ticket_flex_hub_tile')),
        );
        await tester.tap(find.byKey(const Key('profile_ticket_flex_hub_tile')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TicketFlexHubPage), findsOneWidget);

        await tester.tap(find.byKey(const Key('ticket_flex_hub_back_button')));
        await tester.pumpAndSettle();
        expect(find.byType(ProfilePage), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('profile_ticket_flex_incoming_tile')),
        );
        await tester.tap(
          find.byKey(const Key('profile_ticket_flex_incoming_tile')),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TicketFlexIncomingPage), findsOneWidget);
      },
    );

    testWidgets(
      'renders Ticket Flex entries in Bangla on Authenticated Profile without overflow',
      (WidgetTester tester) async {
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );

        await pumpToProfile(tester, size: const Size(375, 812), dpr: 1.0);
        await tester.ensureVisible(
          find.byKey(const Key('profile_language_tile')),
        );
        await tester.tap(find.byKey(const Key('profile_language_tile')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('profile_language_bn')));
        for (var i = 0; i < 2; i++) {
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 300)),
          );
        }
        await tester.pumpAndSettle();

        expect(find.text('টিকিট ফ্লেক্স'), findsOneWidget);
        expect(find.text('আসা টিকিট ফ্লেক্স অনুরোধ'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'handles missing SQLite user safely with ErrorView and Logout fallback',
      (WidgetTester tester) async {
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'deleted_user_id', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );

        await pumpToProfile(tester);

        expect(find.byType(ErrorView), findsOneWidget);
        expect(find.byKey(const Key('profile_logout_button')), findsOneWidget);
      },
    );

    testWidgets(
      'Logout Confirmation cancel preserves session, confirm clears session, returns to Guest Home, and keeps preferences',
      (WidgetTester tester) async {
        final prefs = getIt<IPreferencesService>();
        await prefs.setOnboardingCompleted(true);
        await prefs.setThemeMode('dark');
        await prefs.setSelectedLanguage('en');
        await prefs.setNotifBookingUpdatesEnabled(false);
        getIt<ThemeBloc>().add(const ThemeInitialized());
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: true),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );

        await pumpToProfile(tester);

        // Tap Logout -> ConfirmationDialog appears -> Cancel keeps session
        await tester.ensureVisible(
          find.byKey(const Key('profile_logout_button')),
        );
        await tester.tap(find.byKey(const Key('profile_logout_button')));
        await tester.pumpAndSettle();
        expect(find.byType(ConfirmationDialog), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('confirmation_dialog_cancel_button')),
        );
        await tester.pumpAndSettle();
        expect(getIt<SessionBloc>().state.isAuthenticated, isTrue);
        expect(find.byType(ProfilePage), findsOneWidget);

        // Tap Logout -> Confirm clears session and goes to Guest Home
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
          getIt<AppRoute>().router.routeInformationProvider.value.uri.path,
          RoutePath.guestHome,
        );
        expect(getIt<SessionBloc>().state.isAuthenticated, isFalse);
        expect(prefs.themeMode, 'dark');
        expect(prefs.selectedLanguage, 'en');
        expect(prefs.onboardingCompleted, isTrue);
        expect(prefs.notifBookingUpdatesEnabled, isFalse);
      },
    );

    testWidgets(
      'renders Authenticated Profile with long name in English & Bangla and Light & Dark themes on 320x640 and 375x812 without overflow',
      (WidgetTester tester) async {
        await tester.runAsync(
          () => insertCustomUser(
            id: 'user_long',
            fullName: 'Mohammad Abdullah Al Mamun Chowdhury',
            mobile: '01712345678',
            email: 'abdullah.chowdhury.traveler@jatranova.demo',
          ),
        );
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_long', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );

        await pumpToProfile(tester, size: const Size(320, 640), dpr: 1.0);
        final prefs = getIt<IPreferencesService>();

        for (final size in const <Size>[Size(320, 640), Size(375, 812)]) {
          setViewport(tester, size: size, dpr: 1.0);
          for (final lang in const <String>['en', 'bn']) {
            for (final themeMode in const <ThemeMode>[
              ThemeMode.light,
              ThemeMode.dark,
            ]) {
              await prefs.setSelectedLanguage(lang);
              getIt<LocaleBloc>().add(LocaleChanged(lang));
              getIt<ThemeBloc>().add(ThemeChanged(themeMode));
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 100)),
              );
              await tester.pumpAndSettle();
              expect(
                find.text('Mohammad Abdullah Al Mamun Chowdhury'),
                findsOneWidget,
              );
              expect(tester.takeException(), isNull);
            }
          }
        }
      },
    );

    testWidgets(
      'Guest and Registered Profile share unified AppCard hero, AppStatusBadge, footer skyline, and render cleanly across 320x640, 375x812, and 1080x2340 in Light, Dark, and System themes',
      (WidgetTester tester) async {
        // 1. Verify Guest Profile unified structure & ordering
        await pumpToProfile(tester, size: const Size(320, 640), dpr: 1.0);
        expect(find.byKey(const Key('profile_guest_header')), findsOneWidget);
        expect(
          tester.widget(find.byKey(const Key('profile_guest_header'))),
          isA<AppCard>(),
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('profile_guest_header')),
            matching: find.byType(AppStatusBadge),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('profile_footer_skyline')), findsOneWidget);

        final guestHeroY = tester
            .getTopLeft(find.byKey(const Key('profile_guest_header')))
            .dy;
        final appPrefsY = tester
            .getTopLeft(
              find.byKey(const Key('profile_app_preferences_section')),
            )
            .dy;
        final loginBtnY = tester
            .getTopLeft(find.byKey(const Key('profile_login_button')))
            .dy;
        final footerY = tester
            .getTopLeft(find.byKey(const Key('profile_footer_skyline')))
            .dy;
        expect(guestHeroY, lessThan(appPrefsY));
        expect(appPrefsY, lessThan(loginBtnY));
        expect(loginBtnY, lessThan(footerY));
        expect(
          find.byKey(const Key('profile_account_features_section')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('profile_support_info_section')),
          findsNothing,
        );

        // 2. Verify Guest Profile across viewports and themes
        for (final viewport in const <({Size size, double dpr})>[
          (size: Size(320, 640), dpr: 1.0),
          (size: Size(375, 812), dpr: 1.0),
          (size: Size(1080, 2340), dpr: 3.0),
        ]) {
          setViewport(tester, size: viewport.size, dpr: viewport.dpr);
          for (final themeMode in const <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
            ThemeMode.system,
          ]) {
            getIt<ThemeBloc>().add(ThemeChanged(themeMode));
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
            expect(find.byIcon(Icons.arrow_back), findsNothing);
            expect(tester.takeException(), isNull);
          }
        }

        // 3. Switch to Registered Profile and verify unified design family
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('profile_authenticated_header')),
          findsOneWidget,
        );
        expect(
          tester.widget(find.byKey(const Key('profile_authenticated_header'))),
          isA<AppCard>(),
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('profile_authenticated_header')),
            matching: find.byType(AppStatusBadge),
          ),
          findsOneWidget,
        );
        expect(find.text('Demo Account'), findsOneWidget);
        expect(find.text('Verified Account'), findsNothing);
        expect(
          find.byKey(const Key('profile_authenticated_account_section')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_support_info_section')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('profile_footer_skyline')), findsOneWidget);

        for (final viewport in const <({Size size, double dpr})>[
          (size: Size(320, 640), dpr: 1.0),
          (size: Size(375, 812), dpr: 1.0),
          (size: Size(1080, 2340), dpr: 3.0),
        ]) {
          setViewport(tester, size: viewport.size, dpr: viewport.dpr);
          for (final themeMode in const <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
            ThemeMode.system,
          ]) {
            getIt<ThemeBloc>().add(ThemeChanged(themeMode));
            await tester.pumpAndSettle();
            expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
            expect(find.byIcon(Icons.arrow_back), findsNothing);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );
  });
}
