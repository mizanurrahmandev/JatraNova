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
import 'package:jatra_nova/features/connecting_journey/presentation/pages/transit_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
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
    getIt<ThemeBloc>().add(const ThemeInitialized());
  });

  tearDown(() async {
    await getIt.reset();
    await AppDatabase.resetConfiguration();
  });

  void setViewport(WidgetTester tester, {Size size = const Size(1125, 2436)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> bootToTransitAsGuest(WidgetTester tester) async {
    await getIt<IPreferencesService>().setOnboardingCompleted(true);
    setViewport(tester);

    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    final router = getIt<AppRoute>().router;
    router.push(RoutePath.connectingJourney);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'renders Transit Overview guide, live SQLite preview, and launches filtered Search Results in EN Light and BN Dark',
    (WidgetTester tester) async {
      await bootToTransitAsGuest(tester);

      expect(find.byType(TransitPage), findsOneWidget);
      expect(find.byType(AppBottomNavBar), findsNothing);
      expect(
        find.byKey(const Key('transit_how_it_works_card')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('transit_flow_diagram')), findsOneWidget);
      expect(find.text('1 Master E-Ticket per passenger'), findsOneWidget);

      // Live SQLite-seeded Dhaka -> Rangpur -> Bogura Transit preview
      expect(
        find.byKey(
          const Key('transit_preview_card_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
        ),
        findsOneWidget,
      );
      expect(find.text('JatraNova Demo Coach'), findsOneWidget);

      // Switch to Bangla + Dark theme cleanly without overflow
      getIt<LocaleBloc>().add(const LocaleChanged('bn'));
      getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.dark));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();

      expect(find.text('ট্রানজিট'), findsWidgets);
      expect(find.text('ট্রানজিট যাত্রা কীভাবে কাজ করে'), findsOneWidget);
      expect(find.text('প্রতি যাত্রীর জন্য ১টি মাস্টার ই-টিকিট'), findsOneWidget);

      // Tap quick search -> opens SearchResultsPage filtered to Transit (connecting) mode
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
      expect(find.byKey(const Key('mode_chip_connecting')), findsOneWidget);
      expect(
        find.byKey(
          const Key('search_result_card_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
        ),
        findsOneWidget,
      );

      // Back to TransitPage
      await tester.tap(find.byKey(const Key('search_results_back_button')));
      await tester.pumpAndSettle();
      expect(find.byType(TransitPage), findsOneWidget);
    },
  );

  testWidgets(
    'swapping Bogura -> Dhaka shows empty Transit preview safely without fabricated schedules',
    (WidgetTester tester) async {
      await bootToTransitAsGuest(tester);

      await tester.ensureVisible(
        find.byKey(const Key('transit_swap_locations_button')),
      );
      await tester.tap(
        find.byKey(const Key('transit_swap_locations_button')),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('transit_preview_empty_view')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('transit_preview_card_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
        ),
        findsNothing,
      );
    },
  );
}
