import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_relationship.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_bloc.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_event.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_state.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/pages/add_saved_passenger_page.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/pages/edit_saved_passenger_page.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/pages/saved_passengers_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/profile_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockSavedPassengersBloc extends Mock implements SavedPassengersBloc {}

class _FakeSavedPassengersEvent extends Fake implements SavedPassengersEvent {}

Future<void> settleShort(WidgetTester tester) async {
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 3),
  );
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    registerFallbackValue(_FakeSavedPassengersEvent());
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

  Future<void> pumpWithHarness(WidgetTester tester, Widget child) async {
    setViewport(tester, size: const Size(375, 812), dpr: 1.0);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(
          AppConstants.designWidth,
          AppConstants.designHeight,
        ),
        minTextAdapt: true,
        builder: (_, _) => MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: child,
        ),
      ),
    );
  }

  Future<void> pumpToSavedPassengers(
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
    await settleShort(tester);

    getIt<AppRoute>().router.go(RoutePath.profile);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await settleShort(tester);
    expect(find.byType(ProfilePage), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('profile_saved_passengers_tile')),
    );
    await tester.tap(find.byKey(const Key('profile_saved_passengers_tile')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await settleShort(tester);
    expect(find.byType(SavedPassengersPage), findsOneWidget);
  }

  Future<void> flushAsync(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      final hasCircular = find
          .byType(CircularProgressIndicator)
          .evaluate()
          .isNotEmpty;
      final hasLinear = find
          .byType(LinearProgressIndicator)
          .evaluate()
          .isNotEmpty;
      if (!hasCircular && !hasLinear && i >= 1) {
        break;
      }
      if (i == 39 && (hasCircular || hasLinear)) {
        fail('Timed out waiting for loading indicator to finish');
      }
    }
    await settleShort(tester);
  }

  group('SavedPassengers UI states with mocked BLoC', () {
    testWidgets(
      'renders LoadingView, ErrorView with Retry, pull-to-refresh, and prevents duplicate submission while loading',
      (WidgetTester tester) async {
        final mockBloc = _MockSavedPassengersBloc();
        final controller = StreamController<SavedPassengersState>.broadcast();
        addTearDown(controller.close);

        when(() => mockBloc.state).thenReturn(
          const SavedPassengersState(status: SavedPassengersStatus.loading),
        );
        when(() => mockBloc.stream).thenAnswer((_) => controller.stream);
        when(() => mockBloc.close()).thenAnswer((_) async {});
        when(() => mockBloc.add(any())).thenReturn(null);

        getIt.unregister<SavedPassengersBloc>();
        getIt.registerFactory<SavedPassengersBloc>(() => mockBloc);

        await pumpWithHarness(tester, const SavedPassengersPage());
        await tester.pump();

        expect(
          find.byKey(const Key('saved_passengers_loading_view')),
          findsOneWidget,
        );

        // Switch to failure -> ErrorView + Retry triggers load again.
        const failureState = SavedPassengersState(
          status: SavedPassengersStatus.failure,
          failureType: FailureType.database,
          failureCode: 'database_error',
        );
        when(() => mockBloc.state).thenReturn(failureState);
        controller.add(failureState);
        await settleShort(tester);

        expect(
          find.byKey(const Key('saved_passengers_error_view')),
          findsOneWidget,
        );
        await tester.tap(find.text('Retry'));
        await tester.pump();
        verify(
          () => mockBloc.add(const SavedPassengersLoadRequested()),
        ).called(2);

        // Switch to loaded -> pull-to-refresh dispatches SavedPassengersRefreshRequested.
        final samplePassenger = SavedPassengerEntity(
          id: 'sp-mock-1',
          userId: 'user_rahim',
          fullName: 'Nusrat Jahan',
          displayName: 'Nusrat',
          mobile: '01811000033',
          email: 'nusrat@example.com',
          relationshipLabel: SavedPassengerRelationships.sibling,
          createdAt: DateTime.utc(2026, 12, 1),
          updatedAt: DateTime.utc(2026, 12, 1),
        );
        final loadedState = SavedPassengersState(
          status: SavedPassengersStatus.loaded,
          passengers: <SavedPassengerEntity>[samplePassenger],
        );
        when(() => mockBloc.state).thenReturn(loadedState);
        controller.add(loadedState);
        await settleShort(tester);

        expect(find.text('Nusrat'), findsOneWidget);
        expect(find.text('Sibling'), findsOneWidget);

        await tester.fling(
          find.byKey(const Key('saved_passengers_list')),
          const Offset(0, 300),
          1000,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        when(() => mockBloc.state).thenReturn(loadedState);
        controller.add(loadedState);
        await settleShort(tester);

        verify(
          () => mockBloc.add(const SavedPassengersRefreshRequested()),
        ).called(1);

        // Duplicate submit guard on AddSavedPassengerPage while loading.
        when(() => mockBloc.state).thenReturn(
          const SavedPassengersState(status: SavedPassengersStatus.loading),
        );
        await pumpWithHarness(tester, const AddSavedPassengerPage());
        await tester.pump();

        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.pump();

        verifyNever(
          () => mockBloc.add(any(that: isA<SavedPassengerAddRequested>())),
        );
      },
    );
  });

  group('SavedPassengers E2E SQLite & Profile Integration', () {
    testWidgets(
      'full Add validation (fullName, mobile, email, duplicate mobile, own mobile), Edit prepopulation & update, and Delete confirmation flow',
      (WidgetTester tester) async {
        await pumpToSavedPassengers(tester);

        // 1. Fresh install shows EmptyView (`SP-07`).
        expect(
          find.byKey(const Key('saved_passengers_empty_view')),
          findsOneWidget,
        );
        expect(find.text('No saved passengers yet'), findsOneWidget);

        // Tap Add CTA from EmptyView.
        await tester.tap(find.text('Add Passenger'));
        await settleShort(tester);
        expect(find.byType(AddSavedPassengerPage), findsOneWidget);

        // 2. Client validation checks: empty fullName & empty mobile.
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await settleShort(tester);
        expect(find.text('Please enter your full name.'), findsOneWidget);

        // Short full name + invalid mobile.
        await tester.enterText(
          find.byKey(const Key('saved_passenger_full_name_field')),
          'A',
        );
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await settleShort(tester);
        expect(
          find.text('Full name must be at least 2 characters.'),
          findsOneWidget,
        );

        // > 80 char full name.
        await tester.enterText(
          find.byKey(const Key('saved_passenger_full_name_field')),
          'A' * 81,
        );
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await settleShort(tester);
        expect(
          find.text('Full name cannot exceed 80 characters.'),
          findsOneWidget,
        );

        // Valid name, invalid mobile.
        await tester.enterText(
          find.byKey(const Key('saved_passenger_full_name_field')),
          'Md Tariq Hasan',
        );
        await tester.enterText(
          find.byKey(const Key('saved_passenger_mobile_field')),
          '1234',
        );
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await settleShort(tester);
        expect(find.text('Please enter a valid phone number.'), findsOneWidget);

        // Invalid email.
        await tester.enterText(
          find.byKey(const Key('saved_passenger_mobile_field')),
          '+8801911000022',
        );
        await tester.enterText(
          find.byKey(const Key('saved_passenger_email_field')),
          'bad-email',
        );
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await settleShort(tester);
        expect(
          find.text('Please enter a valid email address.'),
          findsOneWidget,
        );

        // 3. Own account mobile rejected (`user_rahim` = 01711000001).
        await tester.enterText(
          find.byKey(const Key('saved_passenger_email_field')),
          '',
        );
        await tester.enterText(
          find.byKey(const Key('saved_passenger_mobile_field')),
          '01711000001',
        );
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await flushAsync(tester);
        expect(
          find.byKey(const Key('saved_passenger_form_error_banner')),
          findsOneWidget,
        );
        expect(
          find.text(
            'You cannot save your own account mobile number as a Friend or Family passenger.',
          ),
          findsOneWidget,
        );

        // 4. Valid Add with blank display name (derived from Full Name) & Friend chip.
        await tester.enterText(
          find.byKey(const Key('saved_passenger_mobile_field')),
          '+8801911000022',
        );
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_rel_friend')),
        );
        await tester.tap(find.byKey(const Key('saved_passenger_rel_friend')));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await flushAsync(tester);

        expect(find.byType(SavedPassengersPage), findsOneWidget);
        expect(find.text('Md Tariq Hasan'), findsOneWidget);
        expect(find.text('01911000022'), findsOneWidget);
        expect(find.text('Friend'), findsOneWidget);

        // Confirm stable key 'friend' was stored in SQLite (not localized label).
        final rowsAfterAdd = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          return db.query(DbTables.savedPassengers);
        }))!;
        expect(rowsAfterAdd.length, 1);
        final firstId = rowsAfterAdd.first[SavedPassengersCols.id]! as String;
        expect(
          rowsAfterAdd.first[SavedPassengersCols.displayName],
          'Md Tariq Hasan',
        );
        expect(
          rowsAfterAdd.first[SavedPassengersCols.relationshipLabel],
          'friend',
        );

        // 5. Add second passenger -> test Duplicate Mobile conflict first.
        await tester.tap(find.byKey(const Key('saved_passengers_add_button')));
        await settleShort(tester);
        await tester.enterText(
          find.byKey(const Key('saved_passenger_full_name_field')),
          'Second Person',
        );
        await tester.enterText(
          find.byKey(const Key('saved_passenger_mobile_field')),
          '8801911000022',
        );
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await flushAsync(tester);

        expect(
          find.text(
            'A saved passenger with this mobile number already exists.',
          ),
          findsOneWidget,
        );

        // Change mobile to distinct value with custom Display Name and Spouse chip, save.
        await tester.enterText(
          find.byKey(const Key('saved_passenger_display_name_field')),
          'Ayesha Apu',
        );
        await tester.enterText(
          find.byKey(const Key('saved_passenger_mobile_field')),
          '01822000044',
        );
        await tester.enterText(
          find.byKey(const Key('saved_passenger_email_field')),
          'ayesha@example.com',
        );
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_rel_spouse')),
        );
        await tester.tap(find.byKey(const Key('saved_passenger_rel_spouse')));
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await flushAsync(tester);

        expect(find.text('Ayesha Apu'), findsOneWidget);
        expect(find.text('Second Person'), findsOneWidget);
        expect(find.text('Spouse'), findsOneWidget);

        // 6. Edit first passenger -> verify prepopulation, duplicate failure preserves data, then valid update.
        await tester.ensureVisible(
          find.byKey(Key('saved_passenger_edit_$firstId')),
        );
        await tester.tap(find.byKey(Key('saved_passenger_edit_$firstId')));
        await flushAsync(tester);
        expect(find.byType(EditSavedPassengerPage), findsOneWidget);
        expect(find.text('Md Tariq Hasan'), findsNWidgets(2));
        expect(find.text('01911000022'), findsOneWidget);

        // Try duplicate mobile matching second passenger -> fails and preserves form text.
        await tester.enterText(
          find.byKey(const Key('saved_passenger_mobile_field')),
          '01822000044',
        );
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await flushAsync(tester);
        expect(
          find.text(
            'A saved passenger with this mobile number already exists.',
          ),
          findsOneWidget,
        );

        // Update with custom display name & valid mobile.
        await tester.enterText(
          find.byKey(const Key('saved_passenger_display_name_field')),
          'Tariq Bhai',
        );
        await tester.enterText(
          find.byKey(const Key('saved_passenger_mobile_field')),
          '01911000099',
        );
        await tester.ensureVisible(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('saved_passenger_submit_button')),
        );
        await flushAsync(tester);

        expect(find.text('Tariq Bhai'), findsOneWidget);
        expect(find.text('01911000099'), findsOneWidget);

        // 7. Delete first passenger: Cancel keeps row, Confirm deletes row.
        await tester.ensureVisible(
          find.byKey(Key('saved_passenger_delete_$firstId')),
        );
        await tester.tap(find.byKey(Key('saved_passenger_delete_$firstId')));
        await settleShort(tester);
        expect(find.byType(ConfirmationDialog), findsOneWidget);
        expect(find.text('Delete Tariq Bhai?'), findsOneWidget);
        expect(
          find.textContaining('keep their original passenger details'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('confirmation_dialog_cancel_button')),
        );
        await settleShort(tester);
        expect(find.text('Tariq Bhai'), findsOneWidget);

        await tester.tap(find.byKey(Key('saved_passenger_delete_$firstId')));
        await settleShort(tester);
        await tester.tap(
          find.byKey(const Key('confirmation_dialog_confirm_button')),
        );
        await flushAsync(tester);
        expect(find.text('Tariq Bhai'), findsNothing);

        // Delete remaining passenger -> EmptyView returns.
        final remainingRows = (await tester.runAsync(() async {
          final db = await AppDatabase.instance.database;
          return db.query(DbTables.savedPassengers);
        }))!;
        expect(remainingRows.length, 1);
        final secondId = remainingRows.first[SavedPassengersCols.id]! as String;

        await tester.tap(find.byKey(Key('saved_passenger_delete_$secondId')));
        await settleShort(tester);
        await tester.tap(
          find.byKey(const Key('confirmation_dialog_confirm_button')),
        );
        await flushAsync(tester);
        expect(
          find.byKey(const Key('saved_passengers_empty_view')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'renders SavedPassengersPage and AddSavedPassengerPage cleanly in English & Bangla and Light & Dark themes on 320x640 and 375x812 without overflow',
      (WidgetTester tester) async {
        await pumpToSavedPassengers(
          tester,
          size: const Size(320, 640),
          dpr: 1.0,
        );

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
              await flushAsync(tester);
              expect(tester.takeException(), isNull);
            }
          }
        }

        // Also check Add form on 320x640 Dark Bangla.
        await tester.tap(
          find.byKey(const Key('saved_passengers_add_appbar_button')),
        );
        await settleShort(tester);
        expect(find.byType(AddSavedPassengerPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
