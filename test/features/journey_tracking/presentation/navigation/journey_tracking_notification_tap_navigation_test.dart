import 'dart:async';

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
import 'package:jatra_nova/core/utils/journey_notification_gateway.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_notification_entities.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/pages/journey_tracking_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TestTapGateway implements IJourneyNotificationGateway {
  _TestTapGateway({this.initialTapPayload});

  final StreamController<JourneyTrackingNotificationTapPayload> _tapController =
      StreamController<JourneyTrackingNotificationTapPayload>.broadcast();
  JourneyTrackingNotificationTapPayload? initialTapPayload;

  @override
  Stream<JourneyTrackingNotificationTapPayload> get onTap =>
      _tapController.stream;

  void emitTap(JourneyTrackingNotificationTapPayload payload) {
    _tapController.add(payload);
  }

  @override
  Future<JourneyTrackingNotificationTapPayload?>
  consumeInitialTapPayload() async {
    final payload = initialTapPayload;
    initialTapPayload = null;
    return payload;
  }

  @override
  Future<bool> isPermissionGranted() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> showNotification(
    JourneyTrackingNotificationRequest request,
  ) async => true;

  @override
  Future<void> dispose() {
    return _tapController.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
  });

  tearDown(() async {
    await getIt.reset();
    await AppDatabase.resetConfiguration();
  });

  Future<void> seedTicketForRahim({required String ticketNumber}) async {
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
    final suffix = ticketNumber.toLowerCase();
    final bookingId = 'bkg-$suffix';
    final legId = 'leg-$suffix';
    final passId = 'pass-$suffix';
    final ticketId = 'tkt-$suffix';

    await db.insert(DbTables.bookings, <String, Object?>{
      BookingsCols.id: bookingId,
      BookingsCols.bookingNumber: 'JN-$ticketNumber',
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
      BookingLegsCols.demoTrackingStage: 'departed',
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
      TicketsCols.ticketNumber: ticketNumber,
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
    });
    await db.insert(DbTables.ticketQrTokens, <String, Object?>{
      TicketQrTokensCols.id: 'qr-$suffix',
      TicketQrTokensCols.ticketId: ticketId,
      TicketQrTokensCols.tokenHash: 'hash-$suffix',
      TicketQrTokensCols.encryptedToken: 'enc-$suffix',
      TicketQrTokensCols.keyVersion: 1,
      TicketQrTokensCols.status: 'active',
      TicketQrTokensCols.createdAt: nowMs,
    });
  }

  Future<void> waitUntilVisible(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty ||
        find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
      if (DateTime.now().isAfter(deadline)) {
        final onTracking = find.byType(JourneyTrackingPage).evaluate().length;
        final onHome = find.byType(HomePage).evaluate().length;
        final onLoading = find
            .byType(CircularProgressIndicator)
            .evaluate()
            .length;
        throw TestFailure(
          'Timed out waiting for $finder '
          '(tracking=$onTracking, home=$onHome, spinners=$onLoading)',
        );
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 25));
    }
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<_TestTapGateway> configureAppWithGateway(
    WidgetTester tester, {
    JourneyTrackingNotificationTapPayload? initialTapPayload,
    bool rememberRahimSession = false,
  }) async {
    late _TestTapGateway testGateway;
    await tester.runAsync(() async {
      await getIt.reset();
      await AppDatabase.configureForTesting(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        'onboarding_completed': true,
        if (rememberRahimSession) ...<String, Object>{
          'session_user_id': 'user_rahim',
          'remember_me': true,
        },
      });
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      await configureInjection();

      testGateway = _TestTapGateway(initialTapPayload: initialTapPayload);
      await getIt.unregister<IJourneyNotificationGateway>();
      getIt.registerLazySingleton<IJourneyNotificationGateway>(
        () => testGateway,
      );

      getIt<LocaleBloc>().add(const LocaleInitialized());
      getIt<ThemeBloc>().add(const ThemeInitialized());
      getIt<SessionBloc>().add(const SessionRestored());
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    return testGateway;
  }

  group('Journey Tracking Notification Tap Navigation', () {
    testWidgets(
      'cold-start tap waits for session restore and splash exit, then opens authorized JourneyTrackingPage without sensitive URL params',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1125, 2436);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final testGateway = await configureAppWithGateway(
          tester,
          rememberRahimSession: true,
          initialTapPayload: const JourneyTrackingNotificationTapPayload(
            ticketNumber: 'TKT-COLD-1',
            tapId: 'jt|user_rahim|JN-TKT-COLD-1|departure|leg_1',
          ),
        );
        addTearDown(testGateway.dispose);
        await tester.runAsync(
          () => seedTicketForRahim(ticketNumber: 'TKT-COLD-1'),
        );
        await tester.pumpWidget(const JatraNovaApp());
        await tester.pump();
        // Before splash finishes, must not bypass SplashPage prematurely.
        expect(find.byType(JourneyTrackingPage), findsNothing);

        await tester.pump(const Duration(milliseconds: 1600));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_hero_card')),
        );
        expect(find.byType(JourneyTrackingPage), findsOneWidget);
        expect(find.textContaining('TKT-COLD-1'), findsWidgets);
        final uri = getIt<AppRoute>().router.routeInformationProvider.value.uri;
        expect(uri.path, RoutePath.journeyTracking);
        expect(uri.queryParameters, isEmpty);

        // Back returns cleanly to authenticated HomePage.
        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await waitUntilVisible(tester, find.byType(HomePage));
        expect(find.byType(JourneyTrackingPage), findsNothing);
      },
    );

    testWidgets(
      'foreground tap opens tracking, duplicate tap does not push twice, and wrong user or guest fails closed cleanly',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1125, 2436);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final testGateway = await configureAppWithGateway(
          tester,
          rememberRahimSession: true,
        );
        addTearDown(testGateway.dispose);
        await tester.runAsync(
          () => seedTicketForRahim(ticketNumber: 'TKT-WARM-1'),
        );

        await tester.pumpWidget(const JatraNovaApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1600));
        await waitUntilVisible(tester, find.byType(HomePage));

        // 1. Foreground tap opens Rahim's tracking.
        testGateway.emitTap(
          const JourneyTrackingNotificationTapPayload(
            ticketNumber: 'TKT-WARM-1',
            tapId: 'tap-warm-1',
          ),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_hero_card')),
        );
        expect(find.byType(JourneyTrackingPage), findsOneWidget);
        expect(find.textContaining('TKT-WARM-1'), findsWidgets);

        // Duplicate identical tap does not stack a second JourneyTrackingPage.
        testGateway.emitTap(
          const JourneyTrackingNotificationTapPayload(
            ticketNumber: 'TKT-WARM-1',
            tapId: 'tap-warm-1',
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(JourneyTrackingPage), findsOneWidget);

        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await waitUntilVisible(tester, find.byType(HomePage));

        // 2. Switch to Karim and tap Rahim's ticket notification -> unavailable state.
        getIt<SessionBloc>().add(
          const SessionStarted(userId: 'user_karim', rememberMe: false),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        testGateway.emitTap(
          const JourneyTrackingNotificationTapPayload(
            ticketNumber: 'TKT-WARM-1',
            tapId: 'tap-warm-karim',
          ),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unavailable_view')),
        );
        expect(find.textContaining('TKT-WARM-1'), findsNothing);

        await tester.tap(find.byKey(const Key('journey_tracking_back_button')));
        await waitUntilVisible(tester, find.byType(HomePage));

        // 3. Log out to Guest and tap an owner notification -> unauthorized state.
        getIt<SessionBloc>().add(const SessionCleared());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        testGateway.emitTap(
          const JourneyTrackingNotificationTapPayload(
            ticketNumber: 'TKT-WARM-1',
            tapId: 'tap-warm-guest',
          ),
        );
        await waitUntilVisible(
          tester,
          find.byKey(const Key('journey_tracking_unauthorized_view')),
        );
      },
    );

    testWidgets(
      'AndroidJourneyNotificationGatewayImpl forwards native onNotificationTapped channel calls cleanly and ignores malformed payloads',
      (WidgetTester tester) async {
        const channel = MethodChannel(
          AndroidJourneyNotificationGatewayImpl.channelName,
        );
        final gateway = AndroidJourneyNotificationGatewayImpl.forTesting(
          channel: channel,
          isAndroidPlatform: () => true,
        );
        addTearDown(gateway.dispose);

        final received = <JourneyTrackingNotificationTapPayload>[];
        final sub = gateway.onTap.listen(received.add);
        addTearDown(sub.cancel);

        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        const codec = StandardMethodCodec();

        // Malformed payload -> ignored.
        await messenger.handlePlatformMessage(
          AndroidJourneyNotificationGatewayImpl.channelName,
          codec.encodeMethodCall(
            const MethodCall(
              AndroidJourneyNotificationGatewayImpl.onNotificationTappedMethod,
              <String, Object?>{'ticketNumber': '   '},
            ),
          ),
          (_) {},
        );
        expect(received, isEmpty);

        // Valid payload -> delivered.
        await messenger.handlePlatformMessage(
          AndroidJourneyNotificationGatewayImpl.channelName,
          codec.encodeMethodCall(
            const MethodCall(
              AndroidJourneyNotificationGatewayImpl.onNotificationTappedMethod,
              <String, Object?>{
                'ticketNumber': 'TKT-MSG-9',
                'tapId': 'tap-9',
              },
            ),
          ),
          (_) {},
        );
        await tester.pump();
        expect(received, <JourneyTrackingNotificationTapPayload>[
          const JourneyTrackingNotificationTapPayload(
            ticketNumber: 'TKT-MSG-9',
            tapId: 'tap-9',
          ),
        ]);
      },
    );
  });
}
