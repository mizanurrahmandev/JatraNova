import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/di/injection.dart';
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
import 'package:jatra_nova/features/tickets/presentation/pages/my_tickets_page.dart';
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
      'authenticated user sees honest empty/coming-soon state with no fake ticket data',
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
        expect(
          find.byKey(const Key('my_tickets_authenticated_placeholder')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('my_tickets_ticket_number_field')),
          findsNothing,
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
}
