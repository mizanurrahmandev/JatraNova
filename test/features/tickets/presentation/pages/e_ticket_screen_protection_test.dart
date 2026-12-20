import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/screen_protection_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/profile_page.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:jatra_nova/features/tickets/domain/services/qr_matrix_encoder.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/e_ticket_state.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/e_ticket_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/my_tickets_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/ticket_details_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockETicketBloc extends Mock implements ETicketBloc {}

class _FakeETicketEvent extends Fake implements ETicketEvent {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(ScreenProtectionServiceImpl.channelName);

  setUpAll(() {
    sqfliteFfiInit();
    registerFallbackValue(_FakeETicketEvent());
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await getIt.reset();
    await AppDatabase.resetConfiguration();
  });

  ETicketEntity buildTicket({required bool connecting}) {
    final now = DateTime.utc(2026, 12, 18, 8, 0);
    const token = 'AbCdEfGhIjKlMnOpQrStUvWxYz0123456789_-AbCdE';
    return ETicketEntity(
      ticketNumber: connecting ? 'TKT-TRANSIT-1' : 'TKT-DIRECT-1',
      bookingNumber: connecting ? 'JN-TRANSIT-1' : 'JN-DIRECT-1',
      bookingType: connecting ? BookingType.connecting : BookingType.direct,
      bookingStatus: BookingStatus.confirmed,
      ticketStatus: TicketStatus.issued,
      holderName: 'Rahim Ahmed',
      holderMobile: '+8801711000001',
      isOwnerAuthenticated: true,
      originalTicketPriceMinor: connecting ? 120000 : 75000,
      issuedAt: now,
      qrState: ETicketQrState.valid,
      qrMatrix: QrMatrixEncoder.encode(token),
      legs: <ETicketLegEntity>[
        ETicketLegEntity(
          legOrder: 1,
          busName: 'Green Line Coach',
          busType: 'non_ac',
          operatorName: 'Demo Green Line',
          originName: 'Dhaka',
          destinationName: connecting ? 'Rangpur' : 'Chattogram',
          boardingPoint: 'Gabtoli',
          dropOffPoint: connecting ? 'Modern More' : 'Dampara',
          departureAt: now.add(const Duration(hours: 12)),
          arrivalAt: now.add(const Duration(hours: 17)),
          seatNumber: 'A1',
          boardingStatus: TicketLegBoardingStatus.pending,
          transferPoint: connecting ? 'Rangpur' : null,
          bufferMinutes: connecting ? 60 : null,
        ),
        if (connecting)
          ETicketLegEntity(
            legOrder: 2,
            busName: 'North Shuttle',
            busType: 'ac_business',
            operatorName: 'Demo Green Line',
            originName: 'Rangpur',
            destinationName: 'Bogura',
            boardingPoint: 'Modern More',
            dropOffPoint: 'Satmatha',
            departureAt: now.add(const Duration(hours: 18)),
            arrivalAt: now.add(const Duration(hours: 20)),
            seatNumber: 'B2',
            boardingStatus: TicketLegBoardingStatus.pending,
            transferPoint: 'Rangpur',
            bufferMinutes: 60,
          ),
      ],
    );
  }

  group('ETicketPage Screenshot Protection (Isolated GoRouter & Edge Cases)', () {
    late _MockETicketBloc mockBloc;
    late List<MethodCall> recordedCalls;
    late ScreenProtectionServiceImpl protectionService;
    late RouteObserver<PageRoute<dynamic>> observer;
    late GoRouter router;

    void setUpIsolatedRouter({
      required bool throwOnChannel,
    }) {
      recordedCalls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            recordedCalls.add(call);
            if (throwOnChannel) {
              throw PlatformException(
                code: 'WINDOW_ERROR',
                message: 'Simulated failure',
              );
            }
            return true;
          });

      mockBloc = _MockETicketBloc();
      when(() => mockBloc.add(any())).thenReturn(null);
      when(() => mockBloc.close()).thenAnswer((_) async {});
      when(
        () => mockBloc.stream,
      ).thenAnswer((_) => const Stream<ETicketState>.empty());

      protectionService = ScreenProtectionServiceImpl.forTesting(
        channel: channel,
        isAndroidPlatform: () => true,
      );
      observer = RouteObserver<PageRoute<dynamic>>();

      getIt.registerFactory<ETicketBloc>(() => mockBloc);
      getIt.registerSingleton<IScreenProtectionService>(protectionService);
      getIt.registerSingleton<RouteObserver<PageRoute<dynamic>>>(observer);

      router = GoRouter(
        initialLocation: '/home',
        observers: <NavigatorObserver>[observer],
        routes: <RouteBase>[
          GoRoute(
            path: '/home',
            builder: (BuildContext context, _) => Scaffold(
              body: Column(
                children: <Widget>[
                  ElevatedButton(
                    key: const Key('open_direct_e_ticket'),
                    onPressed: () => context.push(
                      '/e-ticket',
                      extra: const ETicketViewerArgs(
                        ticketNumber: 'TKT-DIRECT-1',
                      ),
                    ),
                    child: const Text('Direct'),
                  ),
                  ElevatedButton(
                    key: const Key('open_transit_e_ticket'),
                    onPressed: () => context.push(
                      '/e-ticket',
                      extra: const ETicketViewerArgs(
                        ticketNumber: 'TKT-TRANSIT-1',
                      ),
                    ),
                    child: const Text('Transit'),
                  ),
                  ElevatedButton(
                    key: const Key('open_unrelated_page'),
                    onPressed: () => context.push('/unrelated'),
                    child: const Text('Unrelated'),
                  ),
                ],
              ),
            ),
          ),
          GoRoute(
            path: '/unrelated',
            builder: (_, _) => const Scaffold(body: Text('Unrelated')),
          ),
          GoRoute(
            path: '/e-ticket',
            builder: (_, GoRouterState state) =>
                ETicketPage(args: state.extra! as ETicketViewerArgs),
          ),
        ],
      );
    }

    Widget buildRouterApp() {
      return ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp.router(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      );
    }

    testWidgets(
      'Direct and Transit E-Tickets enable protection while visible, unrelated screens stay unprotected, and back/replace restores unprotected window state',
      (WidgetTester tester) async {
        await getIt.reset();
        setUpIsolatedRouter(throwOnChannel: false);

        final directArgs = const ETicketViewerArgs(ticketNumber: 'TKT-DIRECT-1');
        final transitArgs = const ETicketViewerArgs(
          ticketNumber: 'TKT-TRANSIT-1',
        );

        await tester.pumpWidget(buildRouterApp());
        await tester.pumpAndSettle();

        // Unrelated screens remain unprotected.
        expect(protectionService.isProtected, isFalse);
        expect(recordedCalls, isEmpty);

        await tester.tap(find.byKey(const Key('open_unrelated_page')));
        await tester.pumpAndSettle();
        expect(protectionService.isProtected, isFalse);
        expect(recordedCalls, isEmpty);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        // 1. Open Direct E-Ticket -> enabled.
        when(() => mockBloc.state).thenReturn(
          ETicketState(
            status: ETicketViewStatus.loaded,
            args: directArgs,
            ticket: buildTicket(connecting: false),
          ),
        );
        await tester.tap(find.byKey(const Key('open_direct_e_ticket')));
        await tester.pumpAndSettle();
        expect(find.byType(ETicketPage), findsOneWidget);
        expect(find.byKey(const Key('e_ticket_leg_card_1')), findsOneWidget);
        expect(protectionService.isProtected, isTrue);
        expect(
          recordedCalls.map((c) => c.method).toList(),
          <String>[ScreenProtectionServiceImpl.enableMethod],
        );
        expect(recordedCalls.every((c) => c.arguments == null), isTrue);

        // Leave Direct E-Ticket via AppBar back -> disabled.
        await tester.tap(find.byKey(const Key('e_ticket_back_button')));
        await tester.pumpAndSettle();
        expect(find.byType(ETicketPage), findsNothing);
        expect(protectionService.isProtected, isFalse);
        expect(
          recordedCalls.map((c) => c.method).toList(),
          <String>[
            ScreenProtectionServiceImpl.enableMethod,
            ScreenProtectionServiceImpl.disableMethod,
          ],
        );

        // 2. Open Transit (Connecting) E-Ticket -> enabled cleanly.
        when(() => mockBloc.state).thenReturn(
          ETicketState(
            status: ETicketViewStatus.loaded,
            args: transitArgs,
            ticket: buildTicket(connecting: true),
          ),
        );
        await tester.tap(find.byKey(const Key('open_transit_e_ticket')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('e_ticket_leg_card_1')), findsOneWidget);
        expect(find.byKey(const Key('e_ticket_leg_card_2')), findsOneWidget);
        expect(protectionService.isProtected, isTrue);

        // Leave via system back -> disabled.
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(ETicketPage), findsNothing);
        expect(protectionService.isProtected, isFalse);

        // 3. Repeated navigation + router.go replacement never leaves protection stuck ON.
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.byKey(const Key('open_direct_e_ticket')));
          await tester.pumpAndSettle();
          expect(protectionService.isProtected, isTrue);
          router.go('/home');
          await tester.pumpAndSettle();
          expect(protectionService.isProtected, isFalse);
          expect(protectionService.activeLeaseCount, 0);
        }

        expect(
          recordedCalls.last.method,
          ScreenProtectionServiceImpl.disableMethod,
        );
      },
    );

    testWidgets(
      'PlatformException from MethodChannel does not crash E-Ticket rendering or back navigation',
      (WidgetTester tester) async {
        await getIt.reset();
        setUpIsolatedRouter(throwOnChannel: true);

        const directArgs = ETicketViewerArgs(ticketNumber: 'TKT-DIRECT-1');
        when(() => mockBloc.state).thenReturn(
          ETicketState(
            status: ETicketViewStatus.loaded,
            args: directArgs,
            ticket: buildTicket(connecting: false),
          ),
        );

        await tester.pumpWidget(buildRouterApp());
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('open_direct_e_ticket')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('e_ticket_hero_qr_card')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('e_ticket_back_button')));
        await tester.pumpAndSettle();
        expect(find.byType(ETicketPage), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ETicketPage Screenshot Protection (Full App & SQLite Integration)', () {
    late List<String> channelMethods;
    late ScreenProtectionServiceImpl protectionService;

    setUp(() async {
      await getIt.reset();
      await AppDatabase.configureForTesting(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      SharedPreferences.setMockInitialValues(<String, Object>{});
      FlutterSecureStorage.setMockInitialValues(<String, String>{});

      channelMethods = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            channelMethods.add(call.method);
            return true;
          });

      await configureInjection();
      await getIt.unregister<IScreenProtectionService>();
      protectionService = ScreenProtectionServiceImpl.forTesting(
        channel: channel,
        isAndroidPlatform: () => true,
      );
      getIt.registerLazySingleton<IScreenProtectionService>(
        () => protectionService,
      );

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

    Future<void> insertDirectTicketForRahim() async {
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

      const suffix = 'sec-prot-rahim';
      const bookingId = 'bkg-$suffix';
      const legId = 'leg-$suffix';
      const passId = 'pass-$suffix';
      const ticketId = 'tkt-$suffix';

      await db.insert(DbTables.bookings, <String, Object?>{
        BookingsCols.id: bookingId,
        BookingsCols.bookingNumber: 'JN-SEC-1001',
        BookingsCols.userId: 'user_rahim',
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
        BookingPassengersCols.passengerName: 'Rahim Ahmed',
        BookingPassengersCols.passengerMobile: '01711000001',
        BookingPassengersCols.passengerEmail: null,
        BookingPassengersCols.seatId: seatId,
        BookingPassengersCols.seatNumberSnapshot: seatNumber,
      });
      await db.insert(DbTables.tickets, <String, Object?>{
        TicketsCols.id: ticketId,
        TicketsCols.ticketNumber: 'TKT-SEC-1001',
        TicketsCols.bookingId: bookingId,
        TicketsCols.passengerGroupIndex: 1,
        TicketsCols.ownerUserId: 'user_rahim',
        TicketsCols.holderName: 'Rahim Ahmed',
        TicketsCols.holderMobile: '01711000001',
        TicketsCols.holderEmail: null,
        TicketsCols.originalTicketPriceMinor: 85000,
        TicketsCols.status: 'issued',
        TicketsCols.issuedAt: nowMs,
      });
      await db.insert(DbTables.ticketLegs, <String, Object?>{
        TicketLegsCols.id: 'tl-$suffix',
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
      final qrResult = await getIt<IQrTokenService>().generateAndEncrypt(
        ticketId: ticketId,
      );
      final token = qrResult.getOrElse(
        () => throw StateError('QR gen failed'),
      );
      await db.insert(DbTables.ticketQrTokens, <String, Object?>{
        TicketQrTokensCols.id: 'qr-$suffix',
        TicketQrTokensCols.ticketId: ticketId,
        TicketQrTokensCols.tokenHash: token.tokenHash,
        TicketQrTokensCols.encryptedToken: token.encryptedToken,
        TicketQrTokensCols.keyVersion: token.keyVersion,
        TicketQrTokensCols.status: 'active',
        TicketQrTokensCols.createdAt: nowMs,
      });
    }

    testWidgets(
      'AppRoute enables protection only when ETicketPage opens from TicketDetailsPage and disables on return to TicketDetailsPage, MyTicketsPage, ProfilePage, and HomePage',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1125, 2436);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await getIt<IPreferencesService>().setOnboardingCompleted(true);
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await tester.runAsync(insertDirectTicketForRahim);

        await tester.pumpWidget(const JatraNovaApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1600));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();

        // HomePage is NOT protected.
        expect(find.byType(HomePage), findsOneWidget);
        expect(protectionService.isProtected, isFalse);
        expect(channelMethods, isEmpty);

        // ProfilePage is NOT protected.
        await tester.tap(find.text('Profile'));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('profile_authenticated_header')),
        );
        expect(find.byType(ProfilePage), findsOneWidget);
        expect(protectionService.isProtected, isFalse);

        // MyTicketsPage is NOT protected.
        await tester.tap(find.text('My Tickets'));
        await waitUntilVisible(
          tester,
          find.byKey(const Key('my_tickets_view_ticket_TKT-SEC-1001')),
        );
        expect(find.byType(MyTicketsPage), findsOneWidget);
        expect(protectionService.isProtected, isFalse);

        // TicketDetailsPage is NOT protected.
        await tester.tap(
          find.byKey(const Key('my_tickets_view_ticket_TKT-SEC-1001')),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
        );
        expect(find.byType(TicketDetailsPage), findsOneWidget);
        expect(protectionService.isProtected, isFalse);
        expect(channelMethods, isEmpty);

        // Opening ETicketPage enables protection.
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
        expect(protectionService.isProtected, isTrue);
        expect(
          channelMethods,
          <String>[ScreenProtectionServiceImpl.enableMethod],
        );

        // Returning to TicketDetailsPage disables protection.
        await tester.tap(find.byKey(const Key('e_ticket_back_button')));
        await waitUntilVisible(tester, find.byType(TicketDetailsPage));
        expect(find.byType(ETicketPage), findsNothing);
        expect(protectionService.isProtected, isFalse);
        expect(
          channelMethods,
          <String>[
            ScreenProtectionServiceImpl.enableMethod,
            ScreenProtectionServiceImpl.disableMethod,
          ],
        );

        // Re-opening ETicketPage and pressing system back restores normal window cleanly.
        await tester.tap(
          find.byKey(const Key('ticket_details_view_e_ticket_button')),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('e_ticket_qr_custom_paint')),
        );
        expect(protectionService.isProtected, isTrue);

        await tester.binding.handlePopRoute();
        await waitUntilVisible(tester, find.byType(TicketDetailsPage));
        expect(protectionService.isProtected, isFalse);
        expect(
          channelMethods,
          <String>[
            ScreenProtectionServiceImpl.enableMethod,
            ScreenProtectionServiceImpl.disableMethod,
            ScreenProtectionServiceImpl.enableMethod,
            ScreenProtectionServiceImpl.disableMethod,
          ],
        );
      },
    );
  });
}
