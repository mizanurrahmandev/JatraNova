import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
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
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_route_args.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_event.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/pages/journey_tracking_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/my_tickets_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/ticket_details_page.dart';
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
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    await configureInjection();
    getIt<LocaleBloc>().add(const LocaleInitialized());
    getIt<ThemeBloc>().add(const ThemeInitialized());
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

  Future<void> waitUntilVisible(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        final onTracking = find.byType(JourneyTrackingPage).evaluate().length;
        final onHero = find.byKey(const Key('journey_tracking_hero_card')).evaluate().length;
        final onLoading = find.byKey(const Key('journey_tracking_loading_view')).evaluate().length;
        final onUnavail = find.byKey(const Key('journey_tracking_unavailable_view')).evaluate().length;
        final onUnauth = find.byKey(const Key('journey_tracking_unauthorized_view')).evaluate().length;
        final onInvalid = find.byKey(const Key('invalid_route_args_error_view')).evaluate().length;
        final onMyTickets = find.byType(MyTicketsPage).evaluate().length;
        throw TestFailure(
          'Timed out waiting for $finder '
          '(tracking=$onTracking, hero=$onHero, loading=$onLoading, unavail=$onUnavail, unauth=$onUnauth, invalid=$onInvalid, myTickets=$onMyTickets)',
        );
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 25));
    }
    await tester.pumpAndSettle();
  }

  Future<void> bootToApp(
    WidgetTester tester, {
    String? authenticatedUserId,
  }) async {
    final prefs = getIt<IPreferencesService>();
    await prefs.setOnboardingCompleted(true);
    if (authenticatedUserId != null) {
      getIt<SessionBloc>().add(
        SessionStarted(userId: authenticatedUserId, rememberMe: false),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }
    setViewport(tester);
    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> seedDirectBooking({
    required String bookingId,
    required String bookingNumber,
    required String? ownerUserId,
    required String holderMobile,
    required List<({String ticketNumber, String passengerName, String seat, String status})>
    tickets,
    String bookingStatus = 'confirmed',
    String stage = 'scheduled',
  }) async {
    final db = await AppDatabase.instance.database;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      await txn.insert(DbTables.bookings, <String, Object?>{
        BookingsCols.id: bookingId,
        BookingsCols.bookingNumber: bookingNumber,
        BookingsCols.userId: ownerUserId,
        BookingsCols.bookingType: 'direct',
        BookingsCols.bookingStatus: bookingStatus,
        BookingsCols.paymentStatus: 'paid',
        BookingsCols.totalAmountMinor: 85000 * tickets.length,
        BookingsCols.createdAt: nowMs,
        BookingsCols.updatedAt: nowMs,
      });
      final legId = '${bookingId}_leg1';
      await txn.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: legId,
        BookingLegsCols.bookingId: bookingId,
        BookingLegsCols.tripId: 'trip_dac_rjh_d1',
        BookingLegsCols.legOrder: 1,
        BookingLegsCols.demoTrackingStage: stage,
        BookingLegsCols.demoDelayMinutes: 0,
      });
      for (var i = 0; i < tickets.length; i++) {
        final spec = tickets[i];
        final p = i + 1;
        final bpId = '${bookingId}_bp_$p';
        await txn.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: bpId,
          BookingPassengersCols.bookingId: bookingId,
          BookingPassengersCols.bookingLegId: legId,
          BookingPassengersCols.tripId: 'trip_dac_rjh_d1',
          BookingPassengersCols.passengerGroupIndex: p,
          BookingPassengersCols.passengerName: spec.passengerName,
          BookingPassengersCols.passengerMobile: holderMobile,
          BookingPassengersCols.seatId: 'trip_dac_rjh_d1_seat_${spec.seat}',
          BookingPassengersCols.seatNumberSnapshot: spec.seat,
        });
        final tktId = '${bookingId}_tkt_$p';
        await txn.insert(DbTables.tickets, <String, Object?>{
          TicketsCols.id: tktId,
          TicketsCols.ticketNumber: spec.ticketNumber,
          TicketsCols.bookingId: bookingId,
          TicketsCols.passengerGroupIndex: p,
          TicketsCols.ownerUserId: ownerUserId,
          TicketsCols.holderName: spec.passengerName,
          TicketsCols.holderMobile: holderMobile,
          TicketsCols.originalTicketPriceMinor: 85000,
          TicketsCols.status: spec.status,
          TicketsCols.issuedAt: nowMs,
        });
        await txn.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: '${tktId}_tl1',
          TicketLegsCols.ticketId: tktId,
          TicketLegsCols.bookingId: bookingId,
          TicketLegsCols.bookingLegId: legId,
          TicketLegsCols.legOrder: 1,
          TicketLegsCols.bookingPassengerId: bpId,
          TicketLegsCols.passengerGroupIndex: p,
          TicketLegsCols.boardingStatus:
              spec.status == 'cancelled' ? 'cancelled' : 'pending',
        });
        await txn.insert(DbTables.ticketQrTokens, <String, Object?>{
          TicketQrTokensCols.id: '${tktId}_qr',
          TicketQrTokensCols.ticketId: tktId,
          TicketQrTokensCols.tokenHash: 'hash-$tktId',
          TicketQrTokensCols.status: spec.status == 'issued' ? 'active' : 'revoked',
          TicketQrTokensCols.createdAt: nowMs,
          TicketQrTokensCols.revokedAt: spec.status == 'issued' ? null : nowMs,
        });
      }
    });
  }

  Future<void> seedTransitBooking({
    required String bookingId,
    required String bookingNumber,
    required String? ownerUserId,
    required String holderMobile,
    required String ticketNumber,
  }) async {
    final db = await AppDatabase.instance.database;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      await txn.insert(DbTables.bookings, <String, Object?>{
        BookingsCols.id: bookingId,
        BookingsCols.bookingNumber: bookingNumber,
        BookingsCols.userId: ownerUserId,
        BookingsCols.bookingType: 'connecting',
        BookingsCols.bookingStatus: 'confirmed',
        BookingsCols.paymentStatus: 'paid',
        BookingsCols.totalAmountMinor: 135000,
        BookingsCols.createdAt: nowMs,
        BookingsCols.updatedAt: nowMs,
      });
      final leg1Id = '${bookingId}_leg1';
      final leg2Id = '${bookingId}_leg2';
      await txn.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: leg1Id,
        BookingLegsCols.bookingId: bookingId,
        BookingLegsCols.tripId: 'trip_dac_rnp_d1',
        BookingLegsCols.legOrder: 1,
        BookingLegsCols.transferPointEn: 'Rangpur',
        BookingLegsCols.transferPointBn: 'রংপুর',
        BookingLegsCols.bufferMinutes: 60,
        BookingLegsCols.demoTrackingStage: 'scheduled',
        BookingLegsCols.demoDelayMinutes: 0,
      });
      await txn.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: leg2Id,
        BookingLegsCols.bookingId: bookingId,
        BookingLegsCols.tripId: 'trip_rnp_bgr_d1',
        BookingLegsCols.legOrder: 2,
        BookingLegsCols.transferPointEn: 'Rangpur',
        BookingLegsCols.transferPointBn: 'রংপুর',
        BookingLegsCols.bufferMinutes: 60,
        BookingLegsCols.demoTrackingStage: 'scheduled',
        BookingLegsCols.demoDelayMinutes: 0,
      });
      final bp1Id = '${bookingId}_bp1';
      final bp2Id = '${bookingId}_bp2';
      await txn.insert(DbTables.bookingPassengers, <String, Object?>{
        BookingPassengersCols.id: bp1Id,
        BookingPassengersCols.bookingId: bookingId,
        BookingPassengersCols.bookingLegId: leg1Id,
        BookingPassengersCols.tripId: 'trip_dac_rnp_d1',
        BookingPassengersCols.passengerGroupIndex: 1,
        BookingPassengersCols.passengerName: 'Rahim Ahmed',
        BookingPassengersCols.passengerMobile: holderMobile,
        BookingPassengersCols.seatId: 'trip_dac_rnp_d1_seat_C1',
        BookingPassengersCols.seatNumberSnapshot: 'C1',
      });
      await txn.insert(DbTables.bookingPassengers, <String, Object?>{
        BookingPassengersCols.id: bp2Id,
        BookingPassengersCols.bookingId: bookingId,
        BookingPassengersCols.bookingLegId: leg2Id,
        BookingPassengersCols.tripId: 'trip_rnp_bgr_d1',
        BookingPassengersCols.passengerGroupIndex: 1,
        BookingPassengersCols.passengerName: 'Rahim Ahmed',
        BookingPassengersCols.passengerMobile: holderMobile,
        BookingPassengersCols.seatId: 'trip_rnp_bgr_d1_seat_C2',
        BookingPassengersCols.seatNumberSnapshot: 'C2',
      });
      final tktId = '${bookingId}_tkt_1';
      await txn.insert(DbTables.tickets, <String, Object?>{
        TicketsCols.id: tktId,
        TicketsCols.ticketNumber: ticketNumber,
        TicketsCols.bookingId: bookingId,
        TicketsCols.passengerGroupIndex: 1,
        TicketsCols.ownerUserId: ownerUserId,
        TicketsCols.holderName: 'Rahim Ahmed',
        TicketsCols.holderMobile: holderMobile,
        TicketsCols.originalTicketPriceMinor: 135000,
        TicketsCols.status: 'issued',
        TicketsCols.issuedAt: nowMs,
      });
      await txn.insert(DbTables.ticketLegs, <String, Object?>{
        TicketLegsCols.id: '${tktId}_tl1',
        TicketLegsCols.ticketId: tktId,
        TicketLegsCols.bookingId: bookingId,
        TicketLegsCols.bookingLegId: leg1Id,
        TicketLegsCols.legOrder: 1,
        TicketLegsCols.bookingPassengerId: bp1Id,
        TicketLegsCols.passengerGroupIndex: 1,
        TicketLegsCols.boardingStatus: 'pending',
      });
      await txn.insert(DbTables.ticketLegs, <String, Object?>{
        TicketLegsCols.id: '${tktId}_tl2',
        TicketLegsCols.ticketId: tktId,
        TicketLegsCols.bookingId: bookingId,
        TicketLegsCols.bookingLegId: leg2Id,
        TicketLegsCols.legOrder: 2,
        TicketLegsCols.bookingPassengerId: bp2Id,
        TicketLegsCols.passengerGroupIndex: 1,
        TicketLegsCols.boardingStatus: 'pending',
      });
      await txn.insert(DbTables.ticketQrTokens, <String, Object?>{
        TicketQrTokensCols.id: '${tktId}_qr',
        TicketQrTokensCols.ticketId: tktId,
        TicketQrTokensCols.tokenHash: 'hash-$tktId',
        TicketQrTokensCols.status: 'active',
        TicketQrTokensCols.createdAt: nowMs,
      });
    });
  }

  group('Journey Tracking Routing, Args, Lifecycle & Bottom Nav', () {
    testWidgets(
      'preserves 3-tab bottom nav, handles missing/malformed args gracefully, disposes BLoC on pop, and reloads on reopen',
      (WidgetTester tester) async {
        await tester.runAsync(
          () => seedDirectBooking(
            bookingId: 'bk_nav_route',
            bookingNumber: 'JN-NAV-01',
            ownerUserId: 'user_rahim',
            holderMobile: '+8801711000001',
            tickets: const <({
              String ticketNumber,
              String passengerName,
              String seat,
              String status,
            })>[
              (
                ticketNumber: 'TKT-NAV-01',
                passengerName: 'Rahim Ahmed',
                seat: 'A1',
                status: 'issued',
              ),
            ],
          ),
        );
        await bootToApp(tester, authenticatedUserId: 'user_rahim');

        // 3 bottom nav destinations preserved (Home, My Tickets, Profile).
        expect(
          find.descendant(
            of: find.byKey(const Key('app_bottom_nav')),
            matching: find.byType(NavigationDestination),
          ),
          findsNWidgets(3),
        );

        final router = getIt<AppRoute>().router;

        // Missing args -> _InvalidRouteArgsPage
        router.push(RoutePath.journeyTracking);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('invalid_route_args_back_button')));
        await tester.pumpAndSettle();

        // Malformed empty ticketNumber & blank guestMobile -> _InvalidRouteArgsPage
        router.push(
          RoutePath.journeyTracking,
          extra: const JourneyTrackingArgs(ticketNumber: '   '),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('invalid_route_args_back_button')));
        await tester.pumpAndSettle();

        router.push(
          RoutePath.journeyTracking,
          extra: const JourneyTrackingArgs(
            ticketNumber: 'TKT-NAV-01',
            guestMobile: '  ',
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('invalid_route_args_back_button')));
        await tester.pumpAndSettle();

        // Valid route -> opens JourneyTrackingPage; Advance persists, pop disposes BLoC, reopen reloads!
        router.push(
          RoutePath.journeyTracking,
          extra: const JourneyTrackingArgs(ticketNumber: 'TKT-NAV-01'),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_hero_card')),
        );

        final element = tester.element(find.byType(JourneyTrackingPage));
        expect(find.byType(JourneyTrackingPage), findsOneWidget);
        // Verify BLoC starts in Scheduled stage, then advance to Boarding.
        expect(find.text('Scheduled'), findsWidgets);
        final advBtn = find.byKey(const Key('journey_tracking_advance_button'));
        await tester.ensureVisible(advBtn);
        await tester.tap(advBtn);
        await waitUntilVisible(
          tester,
          find.byType(SnackBar),
        );
        expect(find.text('Boarding'), findsWidgets);

        // Pop back -> verify JourneyTrackingPage unmounted & BLoC disposed cleanly.
        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await tester.pumpAndSettle();
        expect(find.byType(JourneyTrackingPage), findsNothing);
        expect(element.mounted, isFalse);

        // Reopen -> reloads persisted 'Boarding' stage cleanly from SQLite.
        router.push(
          RoutePath.journeyTracking,
          extra: const JourneyTrackingArgs(ticketNumber: 'TKT-NAV-01'),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_hero_card')),
        );
        expect(find.text('Boarding'), findsWidgets);
      },
    );
  });

  group('Authenticated My Tickets & Ticket Details Entry Points', () {
    testWidgets(
      'My Tickets hides Track Journey on cancelled/ineligible passenger tickets, shows per-ticket Track Journey on eligible Direct/Transit tickets, and Ticket Details navigates cleanly back and forth',
      (WidgetTester tester) async {
        await tester.runAsync(() async {
          // Multi-passenger booking where P1 cancelled and P2 still active.
          await seedDirectBooking(
            bookingId: 'bk_multi_auth',
            bookingNumber: 'JN-MULTI-01',
            ownerUserId: 'user_rahim',
            holderMobile: '+8801711000001',
            bookingStatus: 'partially_cancelled',
            tickets: const <({
              String ticketNumber,
              String passengerName,
              String seat,
              String status,
            })>[
              (
                ticketNumber: 'TKT-AUTH-P1-CXL',
                passengerName: 'Passenger One',
                seat: 'A1',
                status: 'cancelled',
              ),
              (
                ticketNumber: 'TKT-AUTH-P2-OK',
                passengerName: 'Passenger Two',
                seat: 'A2',
                status: 'issued',
              ),
            ],
          );
          await seedTransitBooking(
            bookingId: 'bk_trn_auth',
            bookingNumber: 'JN-TRN-01',
            ownerUserId: 'user_rahim',
            holderMobile: '+8801711000001',
            ticketNumber: 'TKT-AUTH-TRN',
          );
        });

        await bootToApp(tester, authenticatedUserId: 'user_rahim');
        await tester.tap(find.text('My Tickets'));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_authenticated_list')),
        );

        // Upcoming tab shows both active Direct (P2) and Transit tickets with Track Journey.
        expect(
          find.byKey(const Key('my_tickets_track_journey_TKT-AUTH-P2-OK')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('my_tickets_track_journey_TKT-AUTH-TRN')),
          findsOneWidget,
        );
        // Cancelled P1 is not on Upcoming, and on History tab hides Track Journey.
        await tester.tap(find.byKey(const Key('my_tickets_filter_history')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_card_TKT-AUTH-P1-CXL')),
        );
        expect(
          find.byKey(const Key('my_tickets_track_journey_TKT-AUTH-P1-CXL')),
          findsNothing,
        );

        // Cancelled ticket's Ticket Details also hides Track Journey.
        await tester.tap(
          find.byKey(const Key('my_tickets_view_ticket_TKT-AUTH-P1-CXL')),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('ticket_details_actions')),
        );
        expect(
          find.byKey(const Key('ticket_details_track_journey_button')),
          findsNothing,
        );
        await tester.tap(find.byKey(const Key('ticket_details_back_button')));
        await tester.pumpAndSettle();

        // Switch back to Upcoming -> open Direct tracking directly from My Tickets card.
        await tester.tap(find.byKey(const Key('my_tickets_filter_upcoming')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_track_journey_TKT-AUTH-P2-OK')),
        );
        final trackP2Btn = find.byKey(
          const Key('my_tickets_track_journey_TKT-AUTH-P2-OK'),
        );
        await tester.scrollUntilVisible(
          trackP2Btn,
          200.0,
          scrollable: find.descendant(
            of: find.byKey(const Key('my_tickets_authenticated_list')),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(trackP2Btn);
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_hero_card')),
        );
        expect(find.textContaining('TKT-AUTH-P2-OK'), findsOneWidget);
        expect(
          find.byKey(const Key('journey_tracking_demo_controls_card')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await tester.pumpAndSettle();
        expect(find.byType(MyTicketsPage), findsOneWidget);

        // Open Transit Ticket Details -> verify QR/PDF preserved + Track Journey opens two-leg Transit Tracking.
        final transitViewBtn = find.byKey(
          const Key('my_tickets_view_ticket_TKT-AUTH-TRN'),
        );
        await tester.ensureVisible(transitViewBtn);
        await tester.tap(transitViewBtn);
        await waitUntilVisible(
          tester,
          find.byKey(const Key('ticket_details_actions')),
        );
        expect(
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('ticket_details_download_pdf_button')),
          findsOneWidget,
        );
        final trackDetailsBtn = find.byKey(
          const Key('ticket_details_track_journey_button'),
        );
        expect(trackDetailsBtn, findsOneWidget);
        await tester.ensureVisible(trackDetailsBtn);
        await tester.tap(trackDetailsBtn);
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_leg_1_card')),
        );
        expect(
          find.byKey(const Key('journey_tracking_transfer_hub_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('journey_tracking_leg_2_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('journey_tracking_leg_2_locked_note')),
          findsOneWidget,
        );

        // Route refresh preserves Transit args and Back still returns to TicketDetailsPage.
        getIt<AppRoute>().router.refresh();
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_leg_1_card')),
        );

        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('ticket_details_actions')),
        );
        expect(find.byType(TicketDetailsPage), findsOneWidget);

        await tester.tap(find.byKey(const Key('ticket_details_back_button')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_authenticated_list')),
        );
        expect(find.byType(MyTicketsPage), findsOneWidget);
      },
    );
  });

  group('Guest Ticket Lookup, Authorization & Session Isolation', () {
    testWidgets(
      'verified guest opens read-only Tracking without exposing mobile in URL/UI/args, unverified/tampered attempts fail closed, and session switch clears prior user data',
      (WidgetTester tester) async {
        await tester.runAsync(() async {
          await seedDirectBooking(
            bookingId: 'bk_guest_ok',
            bookingNumber: 'JN-GST-01',
            ownerUserId: null,
            holderMobile: '01799887766',
            tickets: const <({
              String ticketNumber,
              String passengerName,
              String seat,
              String status,
            })>[
              (
                ticketNumber: 'TKT-GST-01',
                passengerName: 'Guest Tariq',
                seat: 'B1',
                status: 'issued',
              ),
            ],
          );
          await seedDirectBooking(
            bookingId: 'bk_rahim_priv',
            bookingNumber: 'JN-PRIV-01',
            ownerUserId: 'user_rahim',
            holderMobile: '01711000001',
            tickets: const <({
              String ticketNumber,
              String passengerName,
              String seat,
              String status,
            })>[
              (
                ticketNumber: 'TKT-RAHIM-PRIV',
                passengerName: 'Rahim Ahmed',
                seat: 'B2',
                status: 'issued',
              ),
            ],
          );
        });

        await bootToApp(tester);
        final router = getIt<AppRoute>().router;

        // Args toString() never exposes mobile number.
        const argsWithMobile = JourneyTrackingArgs(
          ticketNumber: 'TKT-GST-01',
          guestMobile: '+8801799887766',
        );
        expect(argsWithMobile.toString(), isNot(contains('01799887766')));
        expect(
          const JourneyTrackingStarted(
            ticketNumber: 'TKT-GST-01',
            guestMobile: '+8801799887766',
          ).toString(),
          isNot(contains('01799887766')),
        );

        // Unverified guest trying direct route without guestMobile -> unauthorized without data leak.
        router.push(
          RoutePath.journeyTracking,
          extra: const JourneyTrackingArgs(ticketNumber: 'TKT-RAHIM-PRIV'),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unauthorized_view')),
        );
        expect(find.byKey(const Key('journey_tracking_hero_card')), findsNothing);
        expect(find.textContaining('Rahim'), findsNothing);
        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await tester.pumpAndSettle();

        // Tampered route args (verified guest mobile + different user ticket) -> unavailable, zero leak.
        router.push(
          RoutePath.journeyTracking,
          extra: const JourneyTrackingArgs(
            ticketNumber: 'TKT-RAHIM-PRIV',
            guestMobile: '01799887766',
          ),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unavailable_view')),
        );
        expect(find.byKey(const Key('journey_tracking_hero_card')), findsNothing);
        expect(find.textContaining('Rahim'), findsNothing);
        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await tester.pumpAndSettle();

        // Genuine guest lookup on My Tickets -> reveals Track Journey & opens read-only Tracking.
        await tester.tap(find.text('My Tickets'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          'TKT-GST-01',
        );
        await tester.enterText(
          find.byKey(const Key('my_tickets_mobile_field')),
          '01799887766',
        );
        await tester.tap(find.byKey(const Key('my_tickets_lookup_button')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_guest_track_journey_button')),
        );

        final trackBtn = find.byKey(
          const Key('my_tickets_guest_track_journey_button'),
        );
        await tester.ensureVisible(trackBtn);
        await tester.tap(trackBtn);
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_guest_readonly_card')),
        );

        // Route URI never contains guest mobile, visible UI never displays guest mobile, controls hidden.
        final currentUri =
            router.routeInformationProvider.value.uri.toString();
        expect(currentUri, RoutePath.journeyTracking);
        expect(currentUri, isNot(contains('01799887766')));
        expect(find.textContaining('01799887766'), findsNothing);
        expect(
          find.byKey(const Key('journey_tracking_demo_controls_card')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('journey_tracking_advance_button')),
          findsNothing,
        );

        // Return back to Guest My Tickets -> open as signed-in non-owner Karim -> neutral unavailable.
        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await tester.pumpAndSettle();
        expect(find.byType(MyTicketsPage), findsOneWidget);

        // Sign in as non-owner Karim -> verify guest lookup view is replaced & non-owner Karim fails closed.
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_karim', rememberMe: false),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_empty_all_state')),
        );

        router.push(
          RoutePath.journeyTracking,
          extra: const JourneyTrackingArgs(ticketNumber: 'TKT-RAHIM-PRIV'),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unavailable_view')),
        );
        expect(find.byKey(const Key('journey_tracking_hero_card')), findsNothing);
        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await tester.pumpAndSettle();

        // Sign in as owner Rahim -> open Tracking via GoRouter -> verify router.refresh() keeps valid args,
        // session switch to Karim clears Rahim's data and stays on JourneyTrackingPage (unavailable, NOT _InvalidRouteArgsPage),
        // logout/guest fails closed (unauthorized), and back navigation returns to MyTicketsPage!
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_authenticated_list')),
        );

        router.push(
          RoutePath.journeyTracking,
          extra: const JourneyTrackingArgs(ticketNumber: 'TKT-RAHIM-PRIV'),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_hero_card')),
        );
        expect(find.textContaining('TKT-RAHIM-PRIV'), findsOneWidget);

        // Scenario 5: Explicit router.refresh() preserves valid JourneyTrackingArgs and keeps tracking loaded.
        router.refresh();
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_hero_card')),
        );
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsNothing,
        );
        expect(find.textContaining('TKT-RAHIM-PRIV'), findsOneWidget);

        // Stacked duplicate push without extra while Tracking is already open MUST fail closed.
        router.push(RoutePath.journeyTracking);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('invalid_route_args_back_button')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_hero_card')),
        );

        // Scenario 1 & 8: Owner -> another authenticated user (user_karim) via GoRouter _refreshListenable.
        // Preserves JourneyTrackingPage (NOT _InvalidRouteArgsPage) and immediately clears Rahim's data -> unavailable.
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_karim', rememberMe: false),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unavailable_view')),
        );
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsNothing,
        );
        expect(find.byKey(const Key('journey_tracking_hero_card')), findsNothing);
        expect(find.textContaining('TKT-RAHIM-PRIV'), findsNothing);

        // Scenario 2 & 3: Switch back to Rahim (reloads valid owner tracking), then logout -> guest (unauthorized).
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_hero_card')),
        );
        expect(find.textContaining('TKT-RAHIM-PRIV'), findsOneWidget);

        getIt<SessionBloc>().add(const SessionCleared());
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unauthorized_view')),
        );
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsNothing,
        );
        expect(find.byKey(const Key('journey_tracking_hero_card')), findsNothing);
        expect(find.textContaining('TKT-RAHIM-PRIV'), findsNothing);

        // Scenario 9: Back navigation after GoRouter refreshes still returns cleanly to MyTicketsPage!
        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await tester.pumpAndSettle();
        expect(find.byType(MyTicketsPage), findsOneWidget);

        // Scenario 6 & 10: After popping, missing args fail closed (never reuse cleared args),
        // while valid reopen reloads fresh BLoC state.
        router.push(RoutePath.journeyTracking);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('invalid_route_args_back_button')));
        await tester.pumpAndSettle();

        // Scenario 4: Verified guest opens Tracking -> router.refresh() & guest session refresh preserve read-only view,
        // and subsequent login as Karim clears guest access cleanly without inheriting guest privileges.
        await tester.enterText(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          'TKT-GST-01',
        );
        await tester.enterText(
          find.byKey(const Key('my_tickets_mobile_field')),
          '01799887766',
        );
        await tester.tap(find.byKey(const Key('my_tickets_lookup_button')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_guest_track_journey_button')),
        );
        final guestTrackBtn = find.byKey(
          const Key('my_tickets_guest_track_journey_button'),
        );
        await tester.ensureVisible(guestTrackBtn);
        await tester.tap(guestTrackBtn);
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_guest_readonly_card')),
        );

        router.refresh();
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_guest_readonly_card')),
        );
        expect(
          find.byKey(const Key('invalid_route_args_error_view')),
          findsNothing,
        );
        expect(
          router.routeInformationProvider.value.uri.toString(),
          RoutePath.journeyTracking,
        );
        expect(find.textContaining('01799887766'), findsNothing);

        // Verified guest -> logs in as Karim -> cannot inherit guest ticket access (unavailable)
        // -> logs back out -> cannot silently revive old guest access (unauthorized).
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_karim', rememberMe: false),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unavailable_view')),
        );
        getIt<SessionBloc>().add(const SessionCleared());
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unauthorized_view')),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'mounted JourneyTrackingPage clears owner tracking and fails closed when SessionBloc switches user_rahim -> user_karim -> guest',
      (WidgetTester tester) async {
        await tester.runAsync(
          () => seedDirectBooking(
            bookingId: 'bk_rahim_sess',
            bookingNumber: 'JN-SESS-01',
            ownerUserId: 'user_rahim',
            holderMobile: '01711000001',
            tickets: const <({
              String ticketNumber,
              String passengerName,
              String seat,
              String status,
            })>[
              (
                ticketNumber: 'TKT-SESS-PRIV',
                passengerName: 'Rahim Ahmed',
                seat: 'B1',
                status: 'issued',
              ),
            ],
          ),
        );

        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );

        setViewport(tester);
        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(
              AppConstants.designWidth,
              AppConstants.designHeight,
            ),
            builder: (_, _) => MultiBlocProvider(
              providers: <BlocProvider<dynamic>>[
                BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
                BlocProvider<SessionBloc>.value(value: getIt<SessionBloc>()),
              ],
              child: MaterialApp(
                theme: AppTheme.light,
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: const JourneyTrackingPage(
                  args: JourneyTrackingArgs(ticketNumber: 'TKT-SESS-PRIV'),
                ),
              ),
            ),
          ),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_hero_card')),
        );
        expect(find.textContaining('TKT-SESS-PRIV'), findsOneWidget);

        // User A -> User B switch purges User A tracking and renders neutral unavailable.
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_karim', rememberMe: false),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unavailable_view')),
        );
        expect(find.byKey(const Key('journey_tracking_hero_card')), findsNothing);
        expect(find.textContaining('TKT-SESS-PRIV'), findsNothing);

        // User B -> Guest switch fails closed to unauthorized.
        getIt<SessionBloc>().add(const SessionCleared());
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unauthorized_view')),
        );
        expect(find.byKey(const Key('journey_tracking_hero_card')), findsNothing);
      },
    );
  });
}
