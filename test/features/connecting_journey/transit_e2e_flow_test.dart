import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/booking/presentation/pages/booking_review_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/connection_details_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/passenger_information_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/seat_selection_page.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/pages/transit_page.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_route_args.dart';
import 'package:jatra_nova/features/handover/presentation/pages/ticket_flex_create_page.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/payment/presentation/pages/demo_payment_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
import 'package:jatra_nova/features/tickets/data/services/e_ticket_pdf_exporter_impl.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_e_ticket_pdf_exporter.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_my_tickets_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/load_my_tickets_usecase_impl.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/cancel_ticket_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/e_ticket_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/my_tickets_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/ticket_details_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FixedBookingClock implements IBookingClock {
  _FixedBookingClock(this.nowUtcMsValue);

  int nowUtcMsValue;

  @override
  int nowUtcMs() => nowUtcMsValue;
}

void main() {
  final fixedAnchorUtcMs = DateTime(
    2026,
    12,
    11,
    0,
    30,
  ).toUtc().millisecondsSinceEpoch;
  late _FixedBookingClock clock;
  late Directory tempPdfDir;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await getIt.reset();
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
      seedNowUtcMs: fixedAnchorUtcMs,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    await configureInjection();
    clock = _FixedBookingClock(fixedAnchorUtcMs);
    await getIt.unregister<IBookingClock>();
    getIt.registerSingleton<IBookingClock>(clock);

    tempPdfDir = Directory.systemTemp.createTempSync('jatranova_transit_e2e_');
    await getIt.unregister<IETicketPdfExporter>();
    getIt.registerSingleton<IETicketPdfExporter>(
      ETicketPdfExporterImpl.withDirectoryProvider(() async => tempPdfDir),
    );
    await getIt.unregister<ILoadMyTicketsUsecase>();
    getIt.registerSingleton<ILoadMyTicketsUsecase>(
      LoadMyTicketsUsecaseImpl.withClock(
        getIt<ITicketsRepository>(),
        getIt<SessionBloc>(),
        clock.nowUtcMs,
      ),
    );

    getIt<LocaleBloc>().add(const LocaleInitialized());
    getIt<ThemeBloc>().add(const ThemeInitialized());
    getIt<SessionBloc>().add(const SessionRestored());
  });

  tearDown(() async {
    rootBundle.clear();
    await getIt.reset();
    await AppDatabase.resetConfiguration();
    if (tempPdfDir.existsSync()) {
      tempPdfDir.deleteSync(recursive: true);
    }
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

  Future<void> settleAsync(WidgetTester tester, [int ms = 250]) async {
    await tester.pump();
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(Duration(milliseconds: ms)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> waitUntilVisibleAndSettled(
    WidgetTester tester,
    Finder targetFinder,
    String label,
  ) async {
    for (var i = 0; i < 60; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (targetFinder.evaluate().isNotEmpty &&
          find.byType(CircularProgressIndicator).evaluate().isEmpty) {
        break;
      }
    }
    if (targetFinder.evaluate().isEmpty ||
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
      fail(
        '$label did not settle within 3s: '
        'target=${targetFinder.evaluate().length}, '
        'spinners=${find.byType(CircularProgressIndicator).evaluate().length}',
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> bootToHome(
    WidgetTester tester, {
    bool signedInRahim = false,
  }) async {
    await getIt<IPreferencesService>().setOnboardingCompleted(true);
    if (signedInRahim) {
      getIt<SessionBloc>().add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    setViewport(tester);

    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  }

  testWidgets(
    'Guest 14-stage Transit E2E: Home -> Transit -> Search -> Details -> Dual-Leg Seats -> Info -> Review -> Payment -> Master E-Ticket -> PDF -> MyTickets -> TicketDetails',
    (WidgetTester tester) async {
      await bootToHome(tester);

      // 1. Guest Home -> search Dhaka -> Bogura -> zero direct results -> Find Transit Journey CTA -> TransitPage
      await tester.tap(find.byKey(const Key('home_to_field')));
      await settleAsync(tester, 200);
      await tester.tap(find.byKey(const Key('city_tile_stop_bgr')));
      await settleAsync(tester, 200);
      await tester.tap(find.byKey(const Key('home_search_button')));
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('search_results_find_transit_button')),
        'NoDirectResultsCta',
      );
      await tester.ensureVisible(
        find.byKey(const Key('search_results_find_transit_button')),
      );
      await tester.tap(
        find.byKey(const Key('search_results_find_transit_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('transit_search_button')),
        'TransitOverview',
      );
      expect(find.byType(TransitPage), findsOneWidget);
      expect(
        find.byKey(
          const Key('transit_preview_card_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('1,350'), findsWidgets);

      // 2 & 3. Transit Quick Search -> Transit-filtered Search Results (from first frame)
      await tester.ensureVisible(
        find.byKey(const Key('transit_search_button')),
      );
      await tester.tap(find.byKey(const Key('transit_search_button')));
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(
          const Key('search_result_card_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
        ),
        'TransitSearchResults',
      );
      expect(find.byType(SearchResultsPage), findsOneWidget);
      expect(find.byKey(const Key('mode_chip_connecting')), findsOneWidget);
      expect(find.text('Transit'), findsWidgets);
      expect(find.textContaining('1,350'), findsWidgets);

      // 4 & 5. Open optional Transit Details via Details button
      await tester.ensureVisible(
        find.byKey(
          const Key('search_result_details_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
        ),
      );
      await tester.tap(
        find.byKey(
          const Key('search_result_details_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
        ),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('connection_details_select_seats_button')),
        'ConnectionDetailsPage',
      );
      expect(find.byType(ConnectionDetailsPage), findsOneWidget);
      expect(find.text('Transit Details'), findsOneWidget);
      expect(find.text('Transfer Point: Rangpur'), findsOneWidget);
      expect(
        find.text('Transit Journey tickets cannot use Ticket Flex in this demo.'),
        findsOneWidget,
      );

      // 6 & 7. Seat Selection: Leg 1 -> Next: Leg 2 helper -> Leg 2 -> Confirm Hold
      await tester.tap(
        find.byKey(const Key('connection_details_select_seats_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('seat_tile_trip_dac_rnp_d0_seat_B1')),
        'SeatSelectionLeg1',
      );
      expect(find.byType(SeatSelectionPage), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('seat_tile_trip_dac_rnp_d0_seat_B1')),
      );
      await tester.pump();
      expect(
        find.byKey(const Key('seat_selection_next_leg2_button')),
        findsOneWidget,
      );
      expect(find.text('Next: Leg 2'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('seat_selection_next_leg2_button')),
      );
      await settleAsync(tester, 150);
      expect(
        find.byKey(const Key('seat_tile_trip_rnp_bgr_d0_seat_D1')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('seat_tile_trip_rnp_bgr_d0_seat_D1')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('seat_selection_confirm_hold_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('passenger_slot_1_name_field')),
        'PassengerInformationPage',
      );
      expect(find.byType(PassengerInformationPage), findsOneWidget);
      expect(find.textContaining('B1'), findsWidgets);
      expect(find.textContaining('D1'), findsWidgets);

      // 8. Fill Guest Passenger details -> Open optional Booking Review
      await tester.enterText(
        find.byKey(const Key('passenger_slot_1_name_field')),
        'Nadia Sultana',
      );
      await tester.enterText(
        find.byKey(const Key('passenger_slot_1_mobile_field')),
        '01766666666',
      );
      await settleAsync(tester, 150);
      await tester.tap(
        find.byKey(const Key('passenger_info_review_booking_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('booking_review_proceed_button')),
        'BookingReviewPage',
      );
      expect(find.byType(BookingReviewPage), findsOneWidget);
      expect(
        find.byKey(const Key('booking_review_connecting_notice')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('booking_review_total_fare_amount')),
            )
            .data,
        contains('1,350'),
      );

      // 9 & 10. Proceed -> Demo Payment (default Success) -> Booking Confirmation
      await tester.tap(find.byKey(const Key('booking_review_proceed_button')));
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('demo_payment_notice_banner')),
        'DemoPaymentPage',
      );
      expect(find.byType(DemoPaymentPage), findsOneWidget);
      await tester.tap(find.byKey(const Key('demo_payment_confirm_button')));
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('demo_payment_success_view')),
        'DemoPaymentSuccessView',
      );

      // 11. Verify SQLite state for committed connecting guest booking
      final dbSnapshot = (await tester.runAsync(() async {
        final db = await AppDatabase.instance.database;
        final bookings = await db.query(DbTables.bookings);
        final bookingLegs = await db.query(DbTables.bookingLegs);
        final bookingPax = await db.query(DbTables.bookingPassengers);
        final payments = await db.query(DbTables.demoPayments);
        final tickets = await db.query(DbTables.tickets);
        final ticketLegs = await db.query(
          DbTables.ticketLegs,
          orderBy: '${TicketLegsCols.legOrder} ASC',
        );
        final qrTokens = await db.query(DbTables.ticketQrTokens);
        final seats = await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.id} IN (?, ?)',
          whereArgs: const <Object?>[
            'trip_dac_rnp_d0_seat_B1',
            'trip_rnp_bgr_d0_seat_D1',
          ],
        );
        return <String, Object?>{
          'booking': bookings.single,
          'bookingLegs': bookingLegs,
          'bookingPaxCount': bookingPax.length,
          'paymentCount': payments.length,
          'ticket': tickets.single,
          'ticketLegs': ticketLegs,
          'qr': qrTokens.single,
          'seats': seats,
        };
      }))!;

      final bookingRow = dbSnapshot['booking']! as Map<String, Object?>;
      expect(bookingRow[BookingsCols.bookingType], 'connecting');
      expect(bookingRow[BookingsCols.bookingStatus], 'confirmed');
      expect(bookingRow[BookingsCols.paymentStatus], 'paid');
      expect(bookingRow[BookingsCols.totalAmountMinor], 135000);
      expect((dbSnapshot['bookingLegs']! as List<Object?>).length, 2);
      expect(dbSnapshot['bookingPaxCount'], 2);
      expect(dbSnapshot['paymentCount'], 1);

      final ticketRow = dbSnapshot['ticket']! as Map<String, Object?>;
      final ticketNumber = ticketRow[TicketsCols.ticketNumber]! as String;
      expect(ticketRow[TicketsCols.status], 'issued');
      expect(ticketRow[TicketsCols.originalTicketPriceMinor], 135000);
      final tLegs =
          dbSnapshot['ticketLegs']! as List<Map<String, Object?>>;
      expect(tLegs.length, 2);
      expect(tLegs.map((r) => r[TicketLegsCols.legOrder]), <int>[1, 2]);
      final qrRow = dbSnapshot['qr']! as Map<String, Object?>;
      expect(qrRow[TicketQrTokensCols.status], 'active');
      for (final s in dbSnapshot['seats']! as List<Map<String, Object?>>) {
        expect(s[TripSeatsCols.status], 'booked');
      }

      // 12. Open Master E-Ticket from Confirmation -> verify 2 legs & QR paint
      await tester.ensureVisible(
        find.byKey(const Key('demo_payment_view_e_ticket_button')),
      );
      await tester.tap(
        find.byKey(const Key('demo_payment_view_e_ticket_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('e_ticket_qr_custom_paint')),
        'ETicketPage',
      );
      expect(find.byType(ETicketPage), findsOneWidget);
      expect(find.byKey(const Key('e_ticket_leg_card_1')), findsOneWidget);
      expect(find.byKey(const Key('e_ticket_leg_card_2')), findsOneWidget);
      expect(find.byKey(const Key('e_ticket_qr_custom_paint')), findsOneWidget);

      // 13. Export PDF and inspect actual file bytes
      await tester.tap(find.byKey(const Key('e_ticket_download_button')));
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('e_ticket_pdf_success_snackbar')),
        'ETicketPdfExport',
      );

      final pdfFile = File(
        '${tempPdfDir.path}${Platform.pathSeparator}jatranova_tickets'
        '${Platform.pathSeparator}JatraNova_$ticketNumber.pdf',
      );
      expect(pdfFile.existsSync(), isTrue);
      final pdfText = String.fromCharCodes(pdfFile.readAsBytesSync());
      expect(pdfText, startsWith('%PDF-1.4'));
      expect(pdfText.trimRight(), endsWith('%%EOF'));
      expect(pdfText, contains('Same-Operator Transit'));
      expect(pdfText, contains('Transfer Point: Rangpur'));
      expect(pdfText, isNot(contains(ticketRow[TicketsCols.id]! as String)));
      expect(
        pdfText,
        isNot(contains(qrRow[TicketQrTokensCols.tokenHash]! as String)),
      );

      // 14. Navigate to My Tickets -> Guest Lookup -> Ticket Details (read-only)
      await tester.tap(find.byKey(const Key('e_ticket_back_button')));
      await tester.pump(const Duration(seconds: 5));
      await settleAsync(tester, 200);
      ScaffoldMessenger.maybeOf(
        tester.element(find.byType(DemoPaymentPage)),
      )?.clearSnackBars();
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('demo_payment_go_to_tickets_button')),
      );
      await tester.tap(
        find.byKey(const Key('demo_payment_go_to_tickets_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('my_tickets_ticket_number_field')),
        'GuestMyTickets',
      );
      expect(find.byType(MyTicketsPage), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('my_tickets_ticket_number_field')),
        ticketNumber,
      );
      await tester.enterText(
        find.byKey(const Key('my_tickets_mobile_field')),
        '01766666666',
      );
      await tester.tap(find.byKey(const Key('my_tickets_lookup_button')));
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('my_tickets_guest_view_details_button')),
        'GuestLookupResult',
      );

      await tester.ensureVisible(
        find.byKey(const Key('my_tickets_guest_view_details_button')),
      );
      await tester.tap(
        find.byKey(const Key('my_tickets_guest_view_details_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('ticket_details_actions')),
        'GuestTicketDetails',
      );
      expect(find.byType(TicketDetailsPage), findsOneWidget);
      expect(find.byKey(const Key('ticket_details_leg_card_1')), findsOneWidget);
      expect(find.byKey(const Key('ticket_details_leg_card_2')), findsOneWidget);
      expect(find.textContaining('Transfer Point: Rangpur'), findsWidgets);
      expect(
        find.byKey(const Key('ticket_details_cancel_ticket_button')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('ticket_details_start_ticket_flex_button')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Authenticated 2-Passenger + Infant Transit E2E: Saved Passenger -> 2 Master E-Tickets -> Single-Passenger Connecting Cancellation -> Sibling Active -> Ticket Flex Ineligible',
    (WidgetTester tester) async {
      // Seed a saved passenger profile for user_rahim before booting.
      await tester.runAsync(() async {
        final db = await AppDatabase.instance.database;
        await db.insert(DbTables.savedPassengers, <String, Object?>{
          SavedPassengersCols.id: 'sp_transit_karim',
          SavedPassengersCols.userId: 'user_rahim',
          SavedPassengersCols.displayName: 'Karim Relative',
          SavedPassengersCols.fullName: 'Karim Relative',
          SavedPassengersCols.mobile: '01822000099',
          SavedPassengersCols.email: 'karim.rel@jatranova.demo',
          SavedPassengersCols.relationshipLabel: 'Brother',
          SavedPassengersCols.createdAt: fixedAnchorUtcMs,
          SavedPassengersCols.updatedAt: fixedAnchorUtcMs,
        });
      });

      await bootToHome(tester, signedInRahim: true);

      // Home -> 2 Adults + 1 Infant -> search Dhaka -> Bogura
      await tester.tap(find.byKey(const Key('home_passengers_field')));
      await settleAsync(tester, 200);
      await tester.tap(find.byKey(const Key('adults_plus_button')));
      await tester.tap(find.byKey(const Key('infants_plus_button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('passengers_apply_button')));
      await settleAsync(tester, 200);
      expect(find.text('2 Seats • 1 Infant'), findsOneWidget);

      await tester.tap(find.byKey(const Key('home_to_field')));
      await settleAsync(tester, 200);
      await tester.tap(find.byKey(const Key('city_tile_stop_bgr')));
      await settleAsync(tester, 200);

      await tester.tap(find.byKey(const Key('home_search_button')));
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('search_results_find_transit_button')),
        'AuthNoDirectResultsCta',
      );
      await tester.ensureVisible(
        find.byKey(const Key('search_results_find_transit_button')),
      );
      await tester.tap(
        find.byKey(const Key('search_results_find_transit_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('transit_search_button')),
        'AuthTransitOverview',
      );
      expect(find.text('2 Seats • 1 Infant'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('transit_search_button')),
      );
      await tester.tap(find.byKey(const Key('transit_search_button')));
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(
          const Key('search_result_card_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
        ),
        'AuthTransitSearch',
      );

      // Direct tap on Transit Search Result -> SeatSelectionPage directly
      await tester.tap(
        find.byKey(
          const Key('search_result_card_trip_dac_rnp_d0_trip_rnp_bgr_d0'),
        ),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('seat_tile_trip_dac_rnp_d0_seat_B1')),
        'AuthSeatSelectionLeg1',
      );

      // Leg 1: B1 & C1 (A1 is blocked seed seat) -> Next: Leg 2 -> Leg 2: D1 & A2
      await tester.tap(
        find.byKey(const Key('seat_tile_trip_dac_rnp_d0_seat_B1')),
      );
      await tester.tap(
        find.byKey(const Key('seat_tile_trip_dac_rnp_d0_seat_C1')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('seat_selection_next_leg2_button')),
      );
      await settleAsync(tester, 150);

      await tester.tap(
        find.byKey(const Key('seat_tile_trip_rnp_bgr_d0_seat_D1')),
      );
      await tester.tap(
        find.byKey(const Key('seat_tile_trip_rnp_bgr_d0_seat_A2')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('seat_selection_confirm_hold_button')),
      );

      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('passenger_slot_1_readonly_name')),
        'AuthPassengerInfo',
      );
      expect(find.text('Rahim Ahmed'), findsWidgets);

      // Pick saved passenger for Slot 2
      await tester.ensureVisible(
        find.byKey(const Key('passenger_slot_2_select_saved_button')),
      );
      await tester.tap(
        find.byKey(const Key('passenger_slot_2_select_saved_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('saved_passenger_option_sp_transit_karim')),
        'SavedPassengerPicker',
      );
      await tester.tap(
        find.byKey(const Key('saved_passenger_option_sp_transit_karim')),
      );
      await settleAsync(tester, 150);

      // Proceed directly to Demo Payment (skipping optional Booking Review)
      await tester.tap(find.byKey(const Key('passenger_info_continue_button')));
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('demo_payment_summary_card')),
        'AuthDemoPayment',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('demo_payment_total_amount')))
            .data,
        contains('2,700'),
      );
      expect(
        find.byKey(const Key('demo_payment_summary_transfer_hub')),
        findsOneWidget,
      );
      expect(find.textContaining('Rahim Ahmed'), findsWidgets);
      expect(find.textContaining('Karim'), findsWidgets);
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('demo_payment_confirm_button')),
        'AuthDemoPayment',
      );
      await tester.tap(find.byKey(const Key('demo_payment_confirm_button')));
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('demo_payment_success_view')),
        'AuthDemoPaymentSuccess',
      );

      // Verify 2 Master E-Tickets & 4 ticket_legs & 4 booking_passengers in SQLite
      final createdTickets = (await tester.runAsync(() async {
        final db = await AppDatabase.instance.database;
        final bookings = await db.query(DbTables.bookings);
        expect(bookings.single[BookingsCols.bookingType], 'connecting');
        expect(bookings.single[BookingsCols.totalAmountMinor], 270000);
        expect((await db.query(DbTables.bookingLegs)).length, 2);
        expect((await db.query(DbTables.bookingPassengers)).length, 4);
        expect((await db.query(DbTables.ticketLegs)).length, 4);
        expect((await db.query(DbTables.ticketQrTokens)).length, 2);
        return db.query(
          DbTables.tickets,
          orderBy: '${TicketsCols.passengerGroupIndex} ASC',
        );
      }))!;
      expect(createdTickets.length, 2);
      final ticket1Number =
          createdTickets[0][TicketsCols.ticketNumber]! as String;
      final ticket2Number =
          createdTickets[1][TicketsCols.ticketNumber]! as String;

      // Navigate to My Tickets -> open Ticket 1 details
      await tester.ensureVisible(
        find.byKey(const Key('demo_payment_go_to_tickets_button')),
      );
      await tester.tap(
        find.byKey(const Key('demo_payment_go_to_tickets_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(Key('my_tickets_view_ticket_$ticket1Number')),
        'AuthMyTicketsLoaded',
      );

      await tester.dragUntilVisible(
        find.byKey(Key('my_tickets_view_ticket_$ticket1Number')),
        find.byKey(const Key('my_tickets_authenticated_list')),
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(Key('my_tickets_view_ticket_$ticket1Number')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('ticket_details_cancel_ticket_button')),
        'AuthTicket1Details',
      );

      // Transit ticket must hide Start Ticket Flex button (D5)
      expect(
        find.byKey(const Key('ticket_details_start_ticket_flex_button')),
        findsNothing,
      );

      // Cancel Ticket 1 (Passenger 1 only) -> 100% refund tier (>= 24h before Leg 1)
      await tester.ensureVisible(
        find.byKey(const Key('ticket_details_cancel_ticket_button')),
      );
      await tester.tap(
        find.byKey(const Key('ticket_details_cancel_ticket_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('cancel_ticket_confirm_button')),
        'CancelTicketPage',
      );
      expect(find.byType(CancelTicketPage), findsOneWidget);
      expect(
        find.byKey(const Key('cancel_ticket_connecting_notice')),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('cancel_ticket_confirm_button')),
      );
      await tester.tap(find.byKey(const Key('cancel_ticket_confirm_button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('confirmation_dialog_confirm_button')),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.byKey(const Key('refund_status_summary_card')),
        'RefundStatusAfterCancel',
      );

      // Verify SQLite: Ticket 1 & both legs cancelled, QR1 revoked, B1/D1 released,
      // Booking partially_cancelled, Ticket 2 & C1/A2 & QR2 active!
      await tester.runAsync(() async {
        final db = await AppDatabase.instance.database;
        final bookings = await db.query(DbTables.bookings);
        expect(
          bookings.single[BookingsCols.bookingStatus],
          'partially_cancelled',
        );

        final t1 = (await db.query(
          DbTables.tickets,
          where: '${TicketsCols.ticketNumber} = ?',
          whereArgs: <Object?>[ticket1Number],
        )).single;
        expect(t1[TicketsCols.status], 'cancelled');

        final t2 = (await db.query(
          DbTables.tickets,
          where: '${TicketsCols.ticketNumber} = ?',
          whereArgs: <Object?>[ticket2Number],
        )).single;
        expect(t2[TicketsCols.status], 'issued');

        final t1Legs = await db.query(
          DbTables.ticketLegs,
          where: '${TicketLegsCols.ticketId} = ?',
          whereArgs: <Object?>[t1[TicketsCols.id]],
        );
        expect(t1Legs.length, 2);
        expect(
          t1Legs.every((r) => r[TicketLegsCols.boardingStatus] == 'cancelled'),
          isTrue,
        );

        final qr1 = (await db.query(
          DbTables.ticketQrTokens,
          where: '${TicketQrTokensCols.ticketId} = ?',
          whereArgs: <Object?>[t1[TicketsCols.id]],
        )).single;
        expect(qr1[TicketQrTokensCols.status], 'revoked');

        final qr2 = (await db.query(
          DbTables.ticketQrTokens,
          where: '${TicketQrTokensCols.ticketId} = ?',
          whereArgs: <Object?>[t2[TicketsCols.id]],
        )).single;
        expect(qr2[TicketQrTokensCols.status], 'active');

        final releasedSeats = await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.id} IN (?, ?)',
          whereArgs: const <Object?>[
            'trip_dac_rnp_d0_seat_B1',
            'trip_rnp_bgr_d0_seat_D1',
          ],
        );
        for (final s in releasedSeats) {
          expect(s[TripSeatsCols.status], 'available');
        }

        final siblingSeats = await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.id} IN (?, ?)',
          whereArgs: const <Object?>[
            'trip_dac_rnp_d0_seat_C1',
            'trip_rnp_bgr_d0_seat_A2',
          ],
        );
        for (final s in siblingSeats) {
          expect(s[TripSeatsCols.status], 'booked');
        }
      });

      // Verify Ticket Flex direct entry for remaining active Transit ticket 2 stays ineligible
      getIt<AppRoute>().router.push(
        RoutePath.ticketFlexCreate,
        extra: TicketFlexCreateArgs(ticketNumber: ticket2Number),
      );
      await waitUntilVisibleAndSettled(
        tester,
        find.text('Transit journeys are not eligible for Ticket Flex in this demo.'),
        'TicketFlexIneligibleConnecting',
      );
      expect(find.byType(TicketFlexCreatePage), findsOneWidget);

      await tester.runAsync(() async {
        final db = await AppDatabase.instance.database;
        expect(await db.query(DbTables.ticketExchangeRequests), isEmpty);
        expect(await db.query(DbTables.ticketRevenueSplits), isEmpty);
      });
      expect(tester.takeException(), isNull);
    },
  );
}
