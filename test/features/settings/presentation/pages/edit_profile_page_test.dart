import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/login_page.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';
import 'package:jatra_nova/features/settings/presentation/pages/edit_profile_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/personal_information_page.dart';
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

  Future<void> pumpToAuthenticatedProfile(
    WidgetTester tester, {
    String userId = 'user_rahim',
    Size size = const Size(1125, 2436),
    double dpr = 3.0,
  }) async {
    await getIt<IPreferencesService>().setOnboardingCompleted(true);
    getIt<SessionBloc>().add(SessionStarted(userId: userId, rememberMe: true));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );

    setViewport(tester, size: size, dpr: dpr);
    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    getIt<AppRoute>().router.go(RoutePath.profile);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePage), findsOneWidget);
  }

  Future<void> openEditProfileFromProfile(WidgetTester tester) async {
    await tester.ensureVisible(
      find.byKey(const Key('profile_edit_profile_tile')),
    );
    await tester.tap(find.byKey(const Key('profile_edit_profile_tile')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EditProfilePage), findsOneWidget);
  }

  group('EditProfilePage & PersonalInformationPage', () {
    testWidgets(
      'guest cannot access EditProfilePage or PersonalInformationPage',
      (WidgetTester tester) async {
        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        setViewport(tester);
        await tester.pumpWidget(const JatraNovaApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1600));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        final router = getIt<AppRoute>().router;
        for (final path in const <String>[
          RoutePath.editProfile,
          RoutePath.personalInfo,
        ]) {
          router.go(path);
          await tester.pumpAndSettle();
          expect(find.byType(LoginPage), findsOneWidget);
          expect(
            router.routeInformationProvider.value.uri.path,
            RoutePath.login,
          );
        }
      },
    );

    testWidgets(
      'displays preset avatars, read-only mobile, validates inputs, handles duplicate email conflict, saves changes, and syncs ProfilePage & navigation reload',
      (WidgetTester tester) async {
        await pumpToAuthenticatedProfile(tester);
        await openEditProfileFromProfile(tester);

        expect(
          find.byKey(const Key('edit_profile_mobile_readonly')),
          findsOneWidget,
        );
        expect(find.text('01711000001'), findsOneWidget);
        expect(find.byType(TextField), findsNWidgets(2));
        expect(find.text('RA'), findsWidgets);

        // Validation: empty full name & invalid email
        await tester.enterText(
          find.byKey(const Key('edit_profile_full_name_field')),
          '   ',
        );
        await tester.enterText(
          find.byKey(const Key('edit_profile_email_field')),
          'bad-email',
        );
        await tester.ensureVisible(
          find.byKey(const Key('edit_profile_save_button')),
        );
        await tester.tap(find.byKey(const Key('edit_profile_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Please enter your full name.'), findsOneWidget);
        expect(
          find.text('Please enter a valid email address.'),
          findsOneWidget,
        );

        // Duplicate email conflict with Karim
        await tester.enterText(
          find.byKey(const Key('edit_profile_full_name_field')),
          'Rahim New',
        );
        await tester.enterText(
          find.byKey(const Key('edit_profile_email_field')),
          'karim@jatranova.demo',
        );
        await tester.tap(find.byKey(const Key('edit_profile_save_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('edit_profile_error_banner')),
          findsOneWidget,
        );
        expect(
          find.text('An account with this email already exists.'),
          findsOneWidget,
        );

        // Select preset avatar & save valid values (empty optional email clears email)
        await tester.ensureVisible(
          find.byKey(
            const Key('edit_profile_avatar_${ProfileAvatarPresets.traveler}'),
          ),
        );
        await tester.tap(
          find.byKey(
            const Key('edit_profile_avatar_${ProfileAvatarPresets.traveler}'),
          ),
        );
        await tester.enterText(
          find.byKey(const Key('edit_profile_full_name_field')),
          'Rahim   Ahmed Jr',
        );
        await tester.enterText(
          find.byKey(const Key('edit_profile_email_field')),
          '',
        );
        await tester.ensureVisible(
          find.byKey(const Key('edit_profile_save_button')),
        );
        await tester.tap(find.byKey(const Key('edit_profile_save_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        // Returned to ProfilePage and immediately reflects updated name, cleared email, and preset avatar
        expect(find.byType(ProfilePage), findsOneWidget);
        expect(find.text('Rahim   Ahmed Jr'), findsOneWidget);
        expect(find.byKey(const Key('profile_user_email')), findsNothing);
        expect(
          find.byKey(
            const Key('profile_avatar_preset_${ProfileAvatarPresets.traveler}'),
          ),
          findsOneWidget,
        );

        // Navigate away to My Tickets and back to ProfilePage: data stays updated from SQLite
        getIt<AppRoute>().router.go(RoutePath.myTickets);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
        getIt<AppRoute>().router.go(RoutePath.profile);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ProfilePage), findsOneWidget);
        expect(find.text('Rahim   Ahmed Jr'), findsOneWidget);
        expect(
          find.byKey(
            const Key('profile_avatar_preset_${ProfileAvatarPresets.traveler}'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PersonalInformationPage displays SQLite details, navigates to EditProfilePage, and refreshes on save or cancel',
      (WidgetTester tester) async {
        await pumpToAuthenticatedProfile(tester);

        await tester.ensureVisible(
          find.byKey(const Key('profile_personal_info_tile')),
        );
        await tester.tap(find.byKey(const Key('profile_personal_info_tile')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PersonalInformationPage), findsOneWidget);
        expect(find.text('Rahim Ahmed'), findsOneWidget);
        expect(find.text('01711000001'), findsOneWidget);
        expect(find.text('rahim@jatranova.demo'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('personal_info_edit_button')),
        );
        await tester.tap(find.byKey(const Key('personal_info_edit_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(EditProfilePage), findsOneWidget);

        // Cancel returns to PersonalInformationPage without saving
        await tester.enterText(
          find.byKey(const Key('edit_profile_full_name_field')),
          'Cancelled Name',
        );
        await tester.ensureVisible(
          find.byKey(const Key('edit_profile_cancel_button')),
        );
        await tester.tap(find.byKey(const Key('edit_profile_cancel_button')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PersonalInformationPage), findsOneWidget);
        expect(find.text('Rahim Ahmed'), findsOneWidget);
        expect(find.text('Cancelled Name'), findsNothing);
      },
    );

    testWidgets(
      'renders EditProfilePage cleanly in English & Bangla and Light & Dark themes on 320x640 and 375x812 without overflow',
      (WidgetTester tester) async {
        await pumpToAuthenticatedProfile(
          tester,
          size: const Size(320, 640),
          dpr: 1.0,
        );
        await openEditProfileFromProfile(tester);

        for (final size in const <Size>[Size(320, 640), Size(375, 812)]) {
          setViewport(tester, size: size, dpr: 1.0);
          for (final lang in const <String>['en', 'bn']) {
            for (final themeMode in const <ThemeMode>[
              ThemeMode.light,
              ThemeMode.dark,
            ]) {
              getIt<LocaleBloc>().add(LocaleChanged(lang));
              getIt<ThemeBloc>().add(ThemeChanged(themeMode));
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 80)),
              );
              await tester.pumpAndSettle();

              expect(find.byType(EditProfilePage), findsOneWidget);
              expect(tester.takeException(), isNull);
            }
          }
        }
      },
    );

    testWidgets(
      'avatar choice chip uses readable selected label colors in light and dark themes',
      (tester) async {
        await pumpToAuthenticatedProfile(tester);
        await openEditProfileFromProfile(tester);

        getIt<LocaleBloc>().add(const LocaleChanged('en'));
        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.dark));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        final initialsChip = find.byKey(
          const Key('edit_profile_avatar_${ProfileAvatarPresets.initials}'),
        );
        expect(initialsChip, findsOneWidget);
        final darkText = tester.widget<Text>(
          find.descendant(of: initialsChip, matching: find.text('Initials')),
        );
        expect(
          darkText.style?.color,
          anyOf(
            AppTheme.dark.colorScheme.onPrimaryContainer,
            AppTheme.dark.colorScheme.onSurface,
          ),
        );

        // Switch to Light Theme at runtime and verify contrast.
        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.light));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        final lightText = tester.widget<Text>(
          find.descendant(of: initialsChip, matching: find.text('Initials')),
        );
        expect(
          lightText.style?.color,
          anyOf(
            AppTheme.light.colorScheme.onPrimaryContainer,
            AppTheme.light.colorScheme.onSurface,
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
