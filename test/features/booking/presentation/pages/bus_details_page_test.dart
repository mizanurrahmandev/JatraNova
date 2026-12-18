import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/presentation/pages/bus_details_page.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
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

  final testCriteria = SearchCriteria(
    originStop: const StopEntity(
      id: 'stop_dac',
      cityCode: 'DAC',
      name: 'Dhaka',
      isPopular: true,
      isTransferHub: false,
    ),
    destinationStop: const StopEntity(
      id: 'stop_cgp',
      cityCode: 'CGP',
      name: 'Chattogram',
      isPopular: true,
      isTransferHub: false,
    ),
    journeyDate: DateTime(2026, 12, 20),
    passengers: const PassengerBreakdown(adults: 2, infants: 1),
  );

  Widget buildApp({
    ThemeMode themeMode = ThemeMode.light,
    String languageCode = 'en',
    void Function(SeatSelectionArgs? args)? onSeatSelectionPushed,
  }) {
    getIt<LocaleBloc>().add(LocaleChanged(languageCode));
    final router = GoRouter(
      initialLocation: RoutePath.busDetails,
      routes: <RouteBase>[
        GoRoute(
          path: RoutePath.busDetails,
          builder: (_, _) => BusDetailsPage(
            args: BusDetailsArgs(
              tripId: 'trip_dac_cgp_d0',
              criteria: testCriteria,
            ),
          ),
        ),
        GoRoute(
          path: RoutePath.seatSelection,
          builder: (_, GoRouterState state) {
            onSeatSelectionPushed?.call(state.extra as SeatSelectionArgs?);
            return const Scaffold(
              key: Key('stub_seat_selection_page'),
              body: SizedBox.shrink(),
            );
          },
        ),
      ],
    );

    return BlocProvider<LocaleBloc>.value(
      value: getIt<LocaleBloc>(),
      child: ScreenUtilInit(
        designSize: const Size(
          AppConstants.designWidth,
          AppConstants.designHeight,
        ),
        minTextAdapt: true,
        builder: (_, _) => MaterialApp.router(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          locale: Locale(languageCode),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          routerConfig: router,
        ),
      ),
    );
  }

  Future<void> pumpBusDetails(WidgetTester tester, Widget app) async {
    await tester.pumpWidget(app);
    for (var i = 0; i < 40; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.byKey(const Key('bus_details_select_seats_button')).evaluate().isNotEmpty) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Ticket Flex info is hidden by default, reveals when checked, hides when unchecked, and creates no SQLite exchange request',
    (WidgetTester tester) async {
      await pumpBusDetails(tester, buildApp());

      expect(
        find.byKey(const Key('bus_details_ticket_flex_checkbox')),
        findsOneWidget,
      );
      expect(find.text('Show Ticket Flex information'), findsOneWidget);
      final initialCheckbox = tester.widget<CheckboxListTile>(
        find.byKey(const Key('bus_details_ticket_flex_checkbox')),
      );
      expect(initialCheckbox.value, isFalse);
      expect(
        find.byKey(const Key('bus_details_ticket_flex_info_text')),
        findsNothing,
      );
      expect(find.text('Ticket Flex Policy'), findsNothing);

      // Check -> reveals Ticket Flex explanation
      await tester.ensureVisible(
        find.byKey(const Key('bus_details_ticket_flex_checkbox')),
      );
      await tester.tap(
        find.byKey(const Key('bus_details_ticket_flex_checkbox')),
      );
      await tester.pumpAndSettle();

      final checkedCheckbox = tester.widget<CheckboxListTile>(
        find.byKey(const Key('bus_details_ticket_flex_checkbox')),
      );
      expect(checkedCheckbox.value, isTrue);
      expect(
        find.byKey(const Key('bus_details_ticket_flex_info_text')),
        findsOneWidget,
      );
      expect(find.text('Ticket Flex Policy'), findsOneWidget);

      // Uncheck -> hides Ticket Flex explanation again
      await tester.tap(
        find.byKey(const Key('bus_details_ticket_flex_checkbox')),
      );
      await tester.pumpAndSettle();

      final uncheckedCheckbox = tester.widget<CheckboxListTile>(
        find.byKey(const Key('bus_details_ticket_flex_checkbox')),
      );
      expect(uncheckedCheckbox.value, isFalse);
      expect(
        find.byKey(const Key('bus_details_ticket_flex_info_text')),
        findsNothing,
      );

      // Verify zero Ticket Flex requests were created in SQLite
      final exchangeRowCount = await tester.runAsync(() async {
        final db = await AppDatabase.instance.database;
        final rows = await db.query(DbTables.ticketExchangeRequests);
        return rows.length;
      });
      expect(exchangeRowCount, 0);
    },
  );

  testWidgets(
    'Ticket Flex checkbox renders cleanly in Dark theme and Bangla locale and Select Seats preserves SeatSelectionArgs',
    (WidgetTester tester) async {
      SeatSelectionArgs? capturedArgs;
      await pumpBusDetails(
        tester,
        buildApp(
          themeMode: ThemeMode.dark,
          languageCode: 'bn',
          onSeatSelectionPushed: (args) => capturedArgs = args,
        ),
      );

      expect(find.text('টিকিট ফ্লেক্সের তথ্য দেখুন'), findsOneWidget);
      expect(
        find.byKey(const Key('bus_details_ticket_flex_info_text')),
        findsNothing,
      );

      await tester.ensureVisible(
        find.byKey(const Key('bus_details_ticket_flex_checkbox')),
      );
      await tester.tap(
        find.byKey(const Key('bus_details_ticket_flex_checkbox')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('bus_details_ticket_flex_info_text')),
        findsOneWidget,
      );
      expect(find.text('টিকিট ফ্লেক্স নীতি'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.byKey(const Key('bus_details_select_seats_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('stub_seat_selection_page')), findsOneWidget);
      expect(capturedArgs?.isConnecting, isFalse);
      expect(capturedArgs?.leg1TripId, 'trip_dac_cgp_d0');
      expect(capturedArgs?.requiredSeatCount, 2);
      expect(capturedArgs?.infantCount, 1);
    },
  );
}
