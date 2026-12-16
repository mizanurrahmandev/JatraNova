import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/widgets/app_bottom_nav_bar.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/core/widgets/main_shell_page.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_my_tickets_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/booking_history_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/e_ticket_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/my_tickets_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/ticket_details_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ToggleFailureLoadMyTicketsUsecase implements ILoadMyTicketsUsecase {
  _ToggleFailureLoadMyTicketsUsecase(this._delegate);

  final ILoadMyTicketsUsecase _delegate;
  bool shouldFail = true;
  int callCount = 0;

  @override
  Future<Either<Failure, MyTicketsLoadResult>> call({
    required MyTicketsFilter filter,
    required String languageCode,
  }) {
    callCount++;
    if (shouldFail) {
      return Future<Either<Failure, MyTicketsLoadResult>>.value(
        const Left<Failure, MyTicketsLoadResult>(
          Failure(type: FailureType.database, code: 'database_error'),
        ),
      );
    }
    return _delegate(filter: filter, languageCode: languageCode);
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
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    await configureInjection();
    getIt<LocaleBloc>().add(const LocaleInitialized());
    getIt<ThemeBloc>().add(const ThemeInitialized());
    getIt<SessionBloc>().add(const SessionRestored());
  });

  Future<void> waitUntilVisible(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty ||
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        throw TestFailure('Timed out waiting for $finder');
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  tearDown(() async {
    await getIt.reset();
    await AppDatabase.resetConfiguration();
  });

  void setViewport(
    WidgetTester tester, {
    Size size = const Size(1125, 2436),
    double dpr = 3.0,
    FakeViewPadding viewInsets = FakeViewPadding.zero,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = dpr;
    tester.view.viewInsets = viewInsets;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
  }

  Future<void> insertGuestTicketFixture({
    required String suffix,
    required String ticketNumber,
    required String holderName,
    required String holderMobile,
    String ticketStatus = 'issued',
    String qrStatus = 'active',
  }) async {
    final db = await AppDatabase.instance.database;
    final seatRow = (await db.query(
      DbTables.tripSeats,
      where: "${TripSeatsCols.status} = 'available'",
      limit: 1,
    )).first;
    final seatId = seatRow[TripSeatsCols.id]! as String;
    final tripId = seatRow[TripSeatsCols.tripId]! as String;
    final seatNumber = seatRow[TripSeatsCols.seatNumber]! as String;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;

    final bookingId = 'ui-bkg-$suffix';
    final legId = 'ui-leg-$suffix';
    final passId = 'ui-pass-$suffix';
    final ticketId = 'ui-tkt-$suffix';

    await db.insert(DbTables.bookings, <String, Object?>{
      BookingsCols.id: bookingId,
      BookingsCols.bookingNumber: 'BKG-UI-$suffix',
      BookingsCols.userId: null,
      BookingsCols.bookingType: 'direct',
      BookingsCols.bookingStatus: 'confirmed',
      BookingsCols.paymentStatus: 'paid',
      BookingsCols.totalAmountMinor: 85000,
      BookingsCols.createdAt: nowMs,
      BookingsCols.updatedAt: nowMs,
    });
    await db.insert(DbTables.bookingLegs, <String, Object?>{
      BookingLegsCols.id: legId,
      BookingLegsCols.bookingId: bookingId,
      BookingLegsCols.tripId: tripId,
      BookingLegsCols.legOrder: 1,
      BookingLegsCols.demoDelayMinutes: 0,
    });
    await db.insert(DbTables.bookingPassengers, <String, Object?>{
      BookingPassengersCols.id: passId,
      BookingPassengersCols.bookingId: bookingId,
      BookingPassengersCols.bookingLegId: legId,
      BookingPassengersCols.tripId: tripId,
      BookingPassengersCols.savedPassengerId: null,
      BookingPassengersCols.passengerGroupIndex: 1,
      BookingPassengersCols.passengerName: holderName,
      BookingPassengersCols.passengerMobile: holderMobile,
      BookingPassengersCols.passengerEmail: null,
      BookingPassengersCols.seatId: seatId,
      BookingPassengersCols.seatNumberSnapshot: seatNumber,
    });
    await db.insert(DbTables.tickets, <String, Object?>{
      TicketsCols.id: ticketId,
      TicketsCols.ticketNumber: ticketNumber,
      TicketsCols.bookingId: bookingId,
      TicketsCols.passengerGroupIndex: 1,
      TicketsCols.ownerUserId: null,
      TicketsCols.holderName: holderName,
      TicketsCols.holderMobile: holderMobile,
      TicketsCols.holderEmail: null,
      TicketsCols.originalTicketPriceMinor: 85000,
      TicketsCols.status: ticketStatus,
      TicketsCols.issuedAt: nowMs,
    });
    await db.insert(DbTables.ticketLegs, <String, Object?>{
      TicketLegsCols.id: 'ui-tl-$suffix',
      TicketLegsCols.ticketId: ticketId,
      TicketLegsCols.bookingId: bookingId,
      TicketLegsCols.bookingLegId: legId,
      TicketLegsCols.legOrder: 1,
      TicketLegsCols.bookingPassengerId: passId,
      TicketLegsCols.passengerGroupIndex: 1,
      TicketLegsCols.boardingStatus: 'pending',
      TicketLegsCols.validatedAt: null,
      TicketLegsCols.missedAt: null,
      TicketLegsCols.validatedByDemoContext: null,
    });
    await db.insert(DbTables.ticketQrTokens, <String, Object?>{
      TicketQrTokensCols.id: 'ui-qr-$suffix',
      TicketQrTokensCols.ticketId: ticketId,
      TicketQrTokensCols.tokenHash: 'secret-qr-hash-$suffix',
      TicketQrTokensCols.status: qrStatus,
      TicketQrTokensCols.createdAt: nowMs,
      TicketQrTokensCols.revokedAt: qrStatus == 'revoked' ? nowMs : null,
    });
  }

  Future<void> pumpToGuestMyTickets(
    WidgetTester tester, {
    String languageCode = 'en',
    Size size = const Size(1125, 2436),
    double dpr = 3.0,
    FakeViewPadding viewInsets = FakeViewPadding.zero,
  }) async {
    final prefs = getIt<IPreferencesService>();
    await prefs.setOnboardingCompleted(true);
    await prefs.setSelectedLanguage(languageCode);
    getIt<LocaleBloc>().add(const LocaleInitialized());

    setViewport(tester, size: size, dpr: dpr, viewInsets: viewInsets);
    await tester.pumpWidget(const JatraNovaApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    final navLabel = languageCode == 'bn' ? 'আমার টিকিট' : 'My Tickets';
    await tester.tap(find.text(navLabel));
    await tester.pumpAndSettle();
    expect(find.byType(MyTicketsPage), findsOneWidget);
    expect(find.byType(MainShellPage), findsOneWidget);
    expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MyTicketsPage),
        matching: find.byType(AppBottomNavBar),
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('my_tickets_back_button')), findsNothing);
    expect(find.byIcon(Icons.arrow_back), findsNothing);
  }

  group('MyTicketsPage - Guest Lookup & Authenticated State', () {
    testWidgets(
      'guest lookup finds valid ticket without QR placeholder or cancel/exchange actions, and Clear resets',
      (WidgetTester tester) async {
        await pumpToGuestMyTickets(tester);
        await tester.runAsync(
          () => insertGuestTicketFixture(
            suffix: 'valid',
            ticketNumber: 'JTN-2026-0001',
            holderName: 'Tariq Mahmud',
            holderMobile: '01711223344',
          ),
        );

        expect(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('my_tickets_mobile_field')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          '  JTN-2026-0001  ',
        );
        await tester.enterText(
          find.byKey(const Key('my_tickets_mobile_field')),
          '+8801711223344',
        );
        await tester.tap(find.byKey(const Key('my_tickets_lookup_button')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('my_tickets_result_card')), findsOneWidget);
        expect(find.text('JTN-2026-0001'), findsWidgets);
        expect(find.text('BKG-UI-valid'), findsOneWidget);
        expect(find.text('Tariq Mahmud'), findsOneWidget);
        expect(find.text('secret-qr-hash-valid'), findsNothing);
        expect(find.text('Cancel Ticket'), findsNothing);
        expect(find.text('Ticket Exchange'), findsNothing);

        await tester.tap(find.byKey(const Key('my_tickets_clear_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('my_tickets_result_card')), findsNothing);
      },
    );

    testWidgets(
      'guest lookup displays neutral not-found and revoked-exchanged messages without PII',
      (WidgetTester tester) async {
        await pumpToGuestMyTickets(tester);
        await tester.runAsync(
          () => insertGuestTicketFixture(
            suffix: 'revoked',
            ticketNumber: 'JTN-REV-99',
            holderName: 'Hidden Receiver Name',
            holderMobile: '01811223344',
            ticketStatus: 'revoked_exchanged',
            qrStatus: 'revoked',
          ),
        );

        await tester.enterText(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          'JTN-REV-99',
        );
        await tester.enterText(
          find.byKey(const Key('my_tickets_mobile_field')),
          '01999999999',
        );
        await tester.tap(find.byKey(const Key('my_tickets_lookup_button')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('my_tickets_not_found_banner')),
          findsOneWidget,
        );
        expect(
          find.text(
            'Ticket not found. Please check your Ticket Number and Mobile Number.',
          ),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('my_tickets_mobile_field')),
          '01811223344',
        );
        await tester.tap(find.byKey(const Key('my_tickets_lookup_button')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('my_tickets_revoked_banner')),
          findsOneWidget,
        );
        expect(
          find.text('This ticket was exchanged and is no longer valid.'),
          findsOneWidget,
        );
        expect(find.text('Hidden Receiver Name'), findsNothing);
        expect(find.byKey(const Key('my_tickets_result_card')), findsNothing);
      },
    );

    testWidgets(
      'renders Bangla localization on 320x640 with open keyboard without overflow',
      (WidgetTester tester) async {
        await pumpToGuestMyTickets(
          tester,
          languageCode: 'bn',
          size: const Size(320, 640),
          dpr: 1.0,
          viewInsets: const FakeViewPadding(bottom: 240),
        );

        expect(find.text('আপনার টিকিট খুঁজুন'), findsOneWidget);
        expect(find.text('টিকিট খুঁজুন'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'authenticated user with zero tickets sees empty state and Search Buses switches to Home',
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

        await tester.tap(find.text('My Tickets'));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_empty_all_state')),
        );

        expect(find.byType(MyTicketsPage), findsOneWidget);
        expect(find.byType(MainShellPage), findsOneWidget);
        expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(MyTicketsPage),
            matching: find.byType(AppBottomNavBar),
          ),
          findsNothing,
        );
        expect(find.byKey(const Key('my_tickets_back_button')), findsNothing);
        expect(find.byIcon(Icons.arrow_back), findsNothing);
        expect(
          find.byKey(const Key('my_tickets_empty_all_state')),
          findsOneWidget,
        );
        expect(find.text('No Tickets Found'), findsOneWidget);
        expect(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          findsNothing,
        );

        final searchBusesCta = find.descendant(
          of: find.byKey(const Key('my_tickets_empty_all_state')),
          matching: find.text('Search Buses'),
        );
        expect(searchBusesCta, findsOneWidget);
        await tester.tap(searchBusesCta);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationBar>(find.byKey(const Key('app_bottom_nav')))
              .selectedIndex,
          0,
        );
      },
    );

    testWidgets(
      'uses AppCard/AppStatusBadge/AppPrimaryButton/AppSecondaryButton, maps busType labels cleanly, and refreshes localized leg labels on runtime locale switch',
      (WidgetTester tester) async {
        await pumpToGuestMyTickets(tester);
        await tester.runAsync(
          () => insertGuestTicketFixture(
            suffix: 'busl10n',
            ticketNumber: 'JTN-2026-0099',
            holderName: 'Nadia Islam',
            holderMobile: '01711223355',
          ),
        );

        expect(find.byType(AppCard), findsWidgets);
        expect(find.byType(AppPrimaryButton), findsOneWidget);
        expect(find.byType(AppSecondaryButton), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          'JTN-2026-0099',
        );
        await tester.enterText(
          find.byKey(const Key('my_tickets_mobile_field')),
          '01711223355',
        );
        await tester.tap(find.byKey(const Key('my_tickets_lookup_button')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppStatusBadge), findsNWidgets(2));
        expect(find.text('Issued'), findsOneWidget);
        expect(find.text('Pending'), findsOneWidget);
        expect(find.textContaining('ac_business'), findsNothing);
        expect(find.textContaining('ac_sleeper'), findsNothing);
        expect(find.textContaining('non_ac'), findsNothing);
        expect(find.textContaining('(AC Business)'), findsWidgets);

        // Runtime switch to Bangla + Dark Theme preserves input and translates leg & busType.
        getIt<LocaleBloc>().add(const LocaleChanged('bn'));
        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.dark));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();

        final ticketCtrl = tester
            .widget<TextField>(
              find.byKey(const Key('my_tickets_ticket_number_field')),
            )
            .controller;
        final mobileCtrl = tester
            .widget<TextField>(find.byKey(const Key('my_tickets_mobile_field')))
            .controller;
        expect(ticketCtrl?.text, 'JTN-2026-0099');
        expect(mobileCtrl?.text, '01711223355');
        expect(find.text('ইস্যু করা হয়েছে'), findsOneWidget);
        expect(find.text('অপেক্ষমাণ'), findsOneWidget);
        expect(find.textContaining('এসি বিজনেস'), findsWidgets);
        expect(find.textContaining('ac_business'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('MyTicketsPage - Phase 2.5 Step 2.4 Authenticated & Isolation', () {
    Future<void> seedAuthenticatedTicket({
      required String suffix,
      required String ownerUserId,
      required String ticketNumber,
      String bookingStatus = 'confirmed',
      String ticketStatus = 'issued',
      bool isConnecting = false,
      String qrStatus = 'active',
      bool generateRealQr = false,
      Duration departureOffset = const Duration(hours: 24),
    }) async {
      final db = await AppDatabase.instance.database;
      final nowUtc = DateTime.now().toUtc();
      final nowMs = nowUtc.millisecondsSinceEpoch;
      final trip1Id = 'ui-trip-$suffix-1';
      final trip2Id = 'ui-trip-$suffix-2';
      final dep1Ms = nowUtc.add(departureOffset).millisecondsSinceEpoch;
      final arr1Ms =
          nowUtc.add(departureOffset + const Duration(hours: 4)).millisecondsSinceEpoch;

      await db.insert(DbTables.trips, <String, Object?>{
        TripsCols.id: trip1Id,
        TripsCols.operatorId: 'op_demo_jatranova',
        TripsCols.routeId: isConnecting ? 'route_dac_rnp' : 'route_dac_cgp',
        TripsCols.originStopId: 'stop_dac',
        TripsCols.destinationStopId: isConnecting ? 'stop_rnp' : 'stop_cgp',
        TripsCols.busNameEn: 'Express $suffix',
        TripsCols.busNameBn: 'এক্সপ্রেস $suffix',
        TripsCols.busType: 'ac_business',
        TripsCols.departureAt: dep1Ms,
        TripsCols.arrivalAt: arr1Ms,
        TripsCols.fareMinor: 95000,
        TripsCols.totalSeats: 16,
        TripsCols.boardingPointEn: 'Sayedabad',
        TripsCols.boardingPointBn: 'সায়েদাবাদ',
        TripsCols.dropOffPointEn: isConnecting ? 'Rangpur Hub' : 'Dampara',
        TripsCols.dropOffPointBn: isConnecting ? 'রংপুর হাব' : 'দামপাড়া',
        TripsCols.facilitiesJson: '["ac"]',
        TripsCols.isPopular: 0,
        TripsCols.isActive: 1,
      });

      final bId = 'ui-auth-bkg-$suffix';
      await db.insert(DbTables.bookings, <String, Object?>{
        BookingsCols.id: bId,
        BookingsCols.bookingNumber: 'JN-UI-$suffix',
        BookingsCols.userId: ownerUserId,
        BookingsCols.bookingType: isConnecting ? 'connecting' : 'direct',
        BookingsCols.bookingStatus: bookingStatus,
        BookingsCols.paymentStatus: 'paid',
        BookingsCols.totalAmountMinor: isConnecting ? 190000 : 95000,
        BookingsCols.createdAt: nowMs,
        BookingsCols.updatedAt: nowMs,
      });

      final bLeg1Id = 'ui-auth-bleg-$suffix-1';
      await db.insert(DbTables.bookingLegs, <String, Object?>{
        BookingLegsCols.id: bLeg1Id,
        BookingLegsCols.bookingId: bId,
        BookingLegsCols.tripId: trip1Id,
        BookingLegsCols.legOrder: 1,
        BookingLegsCols.transferPointEn: isConnecting ? 'Rangpur' : null,
        BookingLegsCols.transferPointBn: isConnecting ? 'রংপুর' : null,
        BookingLegsCols.bufferMinutes: isConnecting ? 45 : null,
        BookingLegsCols.demoDelayMinutes: 0,
      });

      final seat1Id = 'ui-auth-seat-$suffix-1';
      await db.insert(DbTables.tripSeats, <String, Object?>{
        TripSeatsCols.id: seat1Id,
        TripSeatsCols.tripId: trip1Id,
        TripSeatsCols.seatNumber: isConnecting ? 'C1' : 'A1',
        TripSeatsCols.status: 'booked',
        TripSeatsCols.bookingId: bId,
      });

      final bp1Id = 'ui-auth-bp-$suffix-1';
      await db.insert(DbTables.bookingPassengers, <String, Object?>{
        BookingPassengersCols.id: bp1Id,
        BookingPassengersCols.bookingId: bId,
        BookingPassengersCols.bookingLegId: bLeg1Id,
        BookingPassengersCols.tripId: trip1Id,
        BookingPassengersCols.savedPassengerId: null,
        BookingPassengersCols.passengerGroupIndex: 1,
        BookingPassengersCols.passengerName: 'Passenger $suffix',
        BookingPassengersCols.passengerMobile: '+8801711000001',
        BookingPassengersCols.passengerEmail: null,
        BookingPassengersCols.seatId: seat1Id,
        BookingPassengersCols.seatNumberSnapshot: isConnecting ? 'C1' : 'A1',
      });

      final ticketId = 'ui-auth-tkt-$suffix';
      await db.insert(DbTables.tickets, <String, Object?>{
        TicketsCols.id: ticketId,
        TicketsCols.ticketNumber: ticketNumber,
        TicketsCols.bookingId: bId,
        TicketsCols.passengerGroupIndex: 1,
        TicketsCols.ownerUserId: ownerUserId,
        TicketsCols.holderName: 'Passenger $suffix',
        TicketsCols.holderMobile: '+8801711000001',
        TicketsCols.holderEmail: null,
        TicketsCols.originalTicketPriceMinor: isConnecting ? 190000 : 95000,
        TicketsCols.status: ticketStatus,
        TicketsCols.issuedAt: nowMs,
      });

      await db.insert(DbTables.ticketLegs, <String, Object?>{
        TicketLegsCols.id: 'ui-auth-tleg-$suffix-1',
        TicketLegsCols.ticketId: ticketId,
        TicketLegsCols.bookingId: bId,
        TicketLegsCols.bookingLegId: bLeg1Id,
        TicketLegsCols.legOrder: 1,
        TicketLegsCols.bookingPassengerId: bp1Id,
        TicketLegsCols.passengerGroupIndex: 1,
        TicketLegsCols.boardingStatus: 'pending',
      });

      if (isConnecting) {
        final dep2Ms =
            nowUtc.add(departureOffset + const Duration(hours: 5)).millisecondsSinceEpoch;
        final arr2Ms =
            nowUtc.add(departureOffset + const Duration(hours: 8)).millisecondsSinceEpoch;
        await db.insert(DbTables.trips, <String, Object?>{
          TripsCols.id: trip2Id,
          TripsCols.operatorId: 'op_demo_jatranova',
          TripsCols.routeId: 'route_rnp_bgr',
          TripsCols.originStopId: 'stop_rnp',
          TripsCols.destinationStopId: 'stop_bgr',
          TripsCols.busNameEn: 'Express $suffix Leg2',
          TripsCols.busNameBn: 'এক্সপ্রেস $suffix ধাপ২',
          TripsCols.busType: 'non_ac',
          TripsCols.departureAt: dep2Ms,
          TripsCols.arrivalAt: arr2Ms,
          TripsCols.fareMinor: 95000,
          TripsCols.totalSeats: 16,
          TripsCols.boardingPointEn: 'Rangpur Hub',
          TripsCols.boardingPointBn: 'রংপুর হাব',
          TripsCols.dropOffPointEn: 'Bogura Terminal',
          TripsCols.dropOffPointBn: 'বগুড়া টার্মিনাল',
          TripsCols.facilitiesJson: '[]',
          TripsCols.isPopular: 0,
          TripsCols.isActive: 1,
        });
        final bLeg2Id = 'ui-auth-bleg-$suffix-2';
        await db.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: bLeg2Id,
          BookingLegsCols.bookingId: bId,
          BookingLegsCols.tripId: trip2Id,
          BookingLegsCols.legOrder: 2,
          BookingLegsCols.transferPointEn: 'Rangpur',
          BookingLegsCols.transferPointBn: 'রংপুর',
          BookingLegsCols.bufferMinutes: 45,
          BookingLegsCols.demoDelayMinutes: 0,
        });
        final seat2Id = 'ui-auth-seat-$suffix-2';
        await db.insert(DbTables.tripSeats, <String, Object?>{
          TripSeatsCols.id: seat2Id,
          TripSeatsCols.tripId: trip2Id,
          TripSeatsCols.seatNumber: 'D2',
          TripSeatsCols.status: 'booked',
          TripSeatsCols.bookingId: bId,
        });
        final bp2Id = 'ui-auth-bp-$suffix-2';
        await db.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: bp2Id,
          BookingPassengersCols.bookingId: bId,
          BookingPassengersCols.bookingLegId: bLeg2Id,
          BookingPassengersCols.tripId: trip2Id,
          BookingPassengersCols.savedPassengerId: null,
          BookingPassengersCols.passengerGroupIndex: 1,
          BookingPassengersCols.passengerName: 'Passenger $suffix',
          BookingPassengersCols.passengerMobile: '+8801711000001',
          BookingPassengersCols.passengerEmail: null,
          BookingPassengersCols.seatId: seat2Id,
          BookingPassengersCols.seatNumberSnapshot: 'D2',
        });
        await db.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: 'ui-auth-tleg-$suffix-2',
          TicketLegsCols.ticketId: ticketId,
          TicketLegsCols.bookingId: bId,
          TicketLegsCols.bookingLegId: bLeg2Id,
          TicketLegsCols.legOrder: 2,
          TicketLegsCols.bookingPassengerId: bp2Id,
          TicketLegsCols.passengerGroupIndex: 1,
          TicketLegsCols.boardingStatus: 'pending',
        });
      }

      if (generateRealQr) {
        final qrService = getIt<IQrTokenService>();
        final genRes = await qrService.generateAndEncrypt(ticketId: ticketId);
        final token = genRes.getOrElse(() => throw StateError('QR gen failed'));
        await db.insert(DbTables.ticketQrTokens, <String, Object?>{
          TicketQrTokensCols.id: 'ui-auth-qr-$suffix',
          TicketQrTokensCols.ticketId: ticketId,
          TicketQrTokensCols.tokenHash: token.tokenHash,
          TicketQrTokensCols.encryptedToken: token.encryptedToken,
          TicketQrTokensCols.keyVersion: token.keyVersion,
          TicketQrTokensCols.status: qrStatus,
          TicketQrTokensCols.createdAt: nowMs,
        });
      } else {
        await db.insert(DbTables.ticketQrTokens, <String, Object?>{
          TicketQrTokensCols.id: 'ui-auth-qr-$suffix',
          TicketQrTokensCols.ticketId: ticketId,
          TicketQrTokensCols.tokenHash: 'secret-ui-hash-$suffix',
          TicketQrTokensCols.encryptedToken: 'secret-ui-enc-$suffix',
          TicketQrTokensCols.keyVersion: 1,
          TicketQrTokensCols.status: qrStatus,
          TicketQrTokensCols.createdAt: nowMs,
          TicketQrTokensCols.revokedAt: qrStatus == 'revoked' ? nowMs : null,
        });
      }
    }

    testWidgets(
      'authenticated MyTickets renders Upcoming, Completed empty, History (Ticket Flex), connecting journey, semantics, and View Ticket E-Ticket navigation',
      (WidgetTester tester) async {
        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await tester.runAsync(() async {
          await seedAuthenticatedTicket(
            suffix: 'rahim-up',
            ownerUserId: 'user_rahim',
            ticketNumber: 'TKT-RAHIM-UP',
            generateRealQr: true,
          );
          await seedAuthenticatedTicket(
            suffix: 'rahim-conn',
            ownerUserId: 'user_rahim',
            ticketNumber: 'TKT-RAHIM-CONN',
            bookingStatus: 'partially_cancelled',
            isConnecting: true,
            departureOffset: const Duration(hours: 48),
          );
          await seedAuthenticatedTicket(
            suffix: 'rahim-flex',
            ownerUserId: 'user_rahim',
            ticketNumber: 'TKT-RAHIM-FLEX',
            ticketStatus: 'revoked_exchanged',
            qrStatus: 'revoked',
          );
          await seedAuthenticatedTicket(
            suffix: 'karim-only',
            ownerUserId: 'user_karim',
            ticketNumber: 'TKT-KARIM-PRIVATE',
          );
        });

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

        await tester.tap(find.text('My Tickets'));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_card_TKT-RAHIM-UP')),
        );

        // Both direct & connecting upcoming tickets for Rahim load; Karim's is strictly hidden.
        expect(
          find.byKey(const Key('my_tickets_card_TKT-RAHIM-UP')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('my_tickets_card_TKT-RAHIM-CONN')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('my_tickets_card_TKT-KARIM-PRIVATE')),
          findsNothing,
        );
        expect(find.text('Dhaka → Chattogram'), findsWidgets);
        expect(find.text('Dhaka → Bogura'), findsOneWidget);
        expect(find.text('Leg 1: C1 • Leg 2: D2'), findsOneWidget);
        expect(find.textContaining('Transfer at Rangpur'), findsOneWidget);
        expect(find.text('QR Ready'), findsNWidgets(2));
        expect(find.text('Ticket Exchange'), findsNothing);

        // Accessibility: filter Semantics selected state works cleanly.
        final upcomingNode = tester.getSemantics(
          find.byKey(const Key('my_tickets_filter_upcoming')),
        );
        expect(
          upcomingNode.label,
          contains('Upcoming tickets filter'),
        );

        // Switch to Completed -> filter-specific empty state with Refresh CTA.
        await tester.tap(find.byKey(const Key('my_tickets_filter_completed')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_empty_filter_state')),
        );
        expect(find.text('No Completed Tickets'), findsOneWidget);

        // Switch to History -> renders Ticket Flex revoked status (never Ticket Exchange).
        await tester.tap(find.byKey(const Key('my_tickets_filter_history')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_card_TKT-RAHIM-FLEX')),
        );
        expect(find.text('Revoked (Ticket Flex)'), findsOneWidget);
        expect(find.text('Ticket Exchange'), findsNothing);

        // Switch back to Upcoming and tap View Ticket -> opens TicketDetailsPage,
        // then View E-Ticket opens ETicketPage with QR, and Back restores Upcoming filter.
        await tester.tap(find.byKey(const Key('my_tickets_filter_upcoming')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_view_ticket_TKT-RAHIM-UP')),
        );

        await tester.tap(
          find.byKey(const Key('my_tickets_view_ticket_TKT-RAHIM-UP')),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
        );
        expect(find.byType(TicketDetailsPage), findsOneWidget);
        expect(find.textContaining('JN-UI-rahim-up'), findsWidgets);
        expect(
          find.textContaining('TKT-RAHIM-UP', findRichText: true),
          findsWidgets,
        );

        await tester.ensureVisible(
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
        );
        await tester.tap(
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('e_ticket_qr_custom_paint')),
        );

        expect(find.byType(ETicketPage), findsOneWidget);
        expect(find.byKey(const Key('e_ticket_qr_custom_paint')), findsOneWidget);

        await tester.tap(find.byKey(const Key('e_ticket_back_button')));
        await waitUntilVisible(
          tester,
          find.byType(TicketDetailsPage),
        );
        await tester.tap(find.byKey(const Key('ticket_details_back_button')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_view_ticket_TKT-RAHIM-UP')),
        );
        expect(find.byType(MyTicketsPage), findsOneWidget);
        expect(
          find.byKey(const Key('my_tickets_card_TKT-RAHIM-UP')),
          findsOneWidget,
        );
        final restoredUpcomingNode = tester.getSemantics(
          find.byKey(const Key('my_tickets_filter_upcoming')),
        );
        expect(
          restoredUpcomingNode.label,
          contains('Upcoming tickets filter'),
        );

        // Open Booking History from My Tickets AppBar -> verify no duplicate bottom nav,
        // tap Upcoming filter, then open Ticket Details and Back back to MyTickets.
        await tester.tap(
          find.byKey(const Key('my_tickets_booking_history_button')),
        );
        await waitUntilVisible(
          tester,
          find.byType(BookingHistoryPage),
        );
        expect(find.byType(AppBottomNavBar), findsNothing);
        await waitUntilVisible(
          tester,
          find.byKey(const Key('booking_history_card_JN-UI-rahim-flex')),
        );

        await tester.tap(
          find.byKey(const Key('booking_history_filter_upcoming')),
        );
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump();
        await waitUntilVisible(
          tester,
          find.byKey(
            const Key('booking_history_view_details_JN-UI-rahim-up'),
          ),
        );
        final bhDetailsBtn = find.byKey(
          const Key('booking_history_view_details_JN-UI-rahim-up'),
        );
        await tester.scrollUntilVisible(
          bhDetailsBtn,
          150.0,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(bhDetailsBtn);
        await waitUntilVisible(
          tester,
          find.byType(TicketDetailsPage),
        );
        await tester.tap(find.byKey(const Key('ticket_details_back_button')));
        await waitUntilVisible(
          tester,
          find.byType(BookingHistoryPage),
        );
        await tester.tap(find.byKey(const Key('booking_history_back_button')));
        await waitUntilVisible(
          tester,
          find.byType(MyTicketsPage),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'authenticated MyTickets displays failure state, recovers via Retry, and refreshes',
      (WidgetTester tester) async {
        final realUsecase = getIt<ILoadMyTicketsUsecase>();
        final toggleUsecase = _ToggleFailureLoadMyTicketsUsecase(realUsecase);
        await getIt.unregister<MyTicketsBloc>();
        getIt.registerFactory<MyTicketsBloc>(
          () => MyTicketsBloc(toggleUsecase, getIt<SessionBloc>()),
        );

        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await tester.runAsync(
          () => seedAuthenticatedTicket(
            suffix: 'retry-up',
            ownerUserId: 'user_rahim',
            ticketNumber: 'TKT-RETRY-UP',
          ),
        );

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
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('My Tickets'));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_authenticated_error')),
        );
        expect(find.text('Retry'), findsOneWidget);

        // Retry recovers cleanly once failure clears.
        toggleUsecase.shouldFail = false;
        await tester.tap(find.text('Retry'));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_card_TKT-RETRY-UP')),
        );

        // AppBar refresh triggers a fresh reload preserving filter.
        final beforeRefreshCalls = toggleUsecase.callCount;
        await tester.tap(find.byKey(const Key('my_tickets_refresh_icon_button')));
        await tester.pump();
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_card_TKT-RETRY-UP')),
        );
        expect(toggleUsecase.callCount, greaterThan(beforeRefreshCalls));
        expect(
          find.byKey(const Key('my_tickets_card_TKT-RETRY-UP')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'session transitions (Guest -> User A -> User B -> Guest) clear guest TextControllers, clear guest results, and isolate accounts',
      (WidgetTester tester) async {
        await tester.runAsync(() async {
          await insertGuestTicketFixture(
            suffix: 'iso-guest',
            ticketNumber: 'JTN-GUEST-ISO',
            holderName: 'Guest Traveler',
            holderMobile: '01711223344',
          );
          await seedAuthenticatedTicket(
            suffix: 'iso-a',
            ownerUserId: 'user_rahim',
            ticketNumber: 'TKT-ONLY-RAHIM',
          );
          await seedAuthenticatedTicket(
            suffix: 'iso-b',
            ownerUserId: 'user_karim',
            ticketNumber: 'TKT-ONLY-KARIM',
          );
        });

        await pumpToGuestMyTickets(tester);

        // 1. Guest searches a ticket.
        await tester.enterText(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          'JTN-GUEST-ISO',
        );
        await tester.enterText(
          find.byKey(const Key('my_tickets_mobile_field')),
          '01711223344',
        );
        await tester.tap(find.byKey(const Key('my_tickets_lookup_button')));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_result_card')),
        );

        // 2. Guest logs in as User A -> switches to authenticated list, no guest result shown.
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_card_TKT-ONLY-RAHIM')),
        );

        expect(find.byKey(const Key('my_tickets_result_card')), findsNothing);
        expect(
          find.byKey(const Key('my_tickets_card_TKT-ONLY-KARIM')),
          findsNothing,
        );

        // 3. Switch account User A -> User B while mounted -> only User B ticket shown.
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_karim', rememberMe: false),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_card_TKT-ONLY-KARIM')),
        );

        expect(
          find.byKey(const Key('my_tickets_card_TKT-ONLY-RAHIM')),
          findsNothing,
        );

        // 4. Logout to Guest -> BOTH guest text controllers AND authenticated cards are cleared!
        getIt<SessionBloc>().add(const SessionCleared());
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_ticket_number_field')),
        );

        expect(
          find.byKey(const Key('my_tickets_card_TKT-ONLY-KARIM')),
          findsNothing,
        );
        expect(find.byKey(const Key('my_tickets_result_card')), findsNothing);
        final ticketCtrl = tester
            .widget<TextField>(
              find.byKey(const Key('my_tickets_ticket_number_field')),
            )
            .controller;
        final mobileCtrl = tester
            .widget<TextField>(find.byKey(const Key('my_tickets_mobile_field')))
            .controller;
        expect(ticketCtrl?.text, isEmpty);
        expect(mobileCtrl?.text, isEmpty);
      },
    );

    testWidgets(
      'authenticated MyTickets renders Bangla and Dark theme cleanly across compact (320x640) and tablet (800x1000) viewports without overflow',
      (WidgetTester tester) async {
        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        await tester.runAsync(
          () => seedAuthenticatedTicket(
            suffix: 'resp-conn',
            ownerUserId: 'user_rahim',
            ticketNumber: 'TKT-RESP-CONN',
            isConnecting: true,
          ),
        );

        getIt<LocaleBloc>().add(const LocaleChanged('bn'));
        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.dark));
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );

        for (final viewport in const <Size>[Size(320, 640), Size(800, 1000)]) {
          setViewport(tester, size: viewport, dpr: 1.0);
          await tester.pumpWidget(const JatraNovaApp());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 1600));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 250)),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('আমার টিকিট').first);
          await waitUntilVisible(
            tester,
            find.byKey(const Key('my_tickets_card_TKT-RESP-CONN')),
          );

          expect(find.text('আসন্ন'), findsWidgets);
          expect(find.text('সম্পন্ন'), findsOneWidget);
          expect(find.text('ইতিহাস'), findsOneWidget);
          expect(find.text('টিকিট দেখুন'), findsOneWidget);
          expect(find.text('QR প্রস্তুত'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
