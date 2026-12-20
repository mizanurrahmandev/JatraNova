import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/journey_notification_gateway.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/journey_tracking/data/services/journey_tracking_notification_coordinator_impl.dart';
import 'package:jatra_nova/features/journey_tracking/data/services/journey_tracking_notification_dedup_store.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_notification_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/repositories/i_journey_tracking_repository.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/advance_demo_tracking_stage_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/load_journey_tracking_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/reset_demo_tracking_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/simulate_tracking_delay_usecase_impl.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockJourneyTrackingRepository extends Mock
    implements IJourneyTrackingRepository {}

class _MockGetUserByIdUsecase extends Mock implements IGetUserByIdUsecase {}

class _FixedClock implements IBookingClock {
  @override
  int nowUtcMs() => DateTime.utc(2026, 12, 20, 8, 0).millisecondsSinceEpoch;
}

class _FakeJourneyNotificationGateway implements IJourneyNotificationGateway {
  final StreamController<JourneyTrackingNotificationTapPayload> _tapController =
      StreamController<JourneyTrackingNotificationTapPayload>.broadcast();
  final List<JourneyTrackingNotificationRequest> delivered =
      <JourneyTrackingNotificationRequest>[];

  bool permissionGranted = true;
  bool requestPermissionResult = true;
  int requestPermissionCalls = 0;
  bool showResult = true;
  Completer<bool>? permissionGate;
  Completer<bool>? showGate;

  @override
  Stream<JourneyTrackingNotificationTapPayload> get onTap =>
      _tapController.stream;

  @override
  Future<JourneyTrackingNotificationTapPayload?> consumeInitialTapPayload() async =>
      null;

  @override
  Future<bool> isPermissionGranted() async {
    if (permissionGate != null) {
      return permissionGate!.future;
    }
    return permissionGranted;
  }

  @override
  Future<bool> requestPermission() async {
    requestPermissionCalls++;
    permissionGranted = requestPermissionResult;
    return requestPermissionResult;
  }

  @override
  Future<bool> showNotification(
    JourneyTrackingNotificationRequest request,
  ) async {
    if (showGate != null) {
      final allowed = await showGate!.future;
      if (!allowed) {
        return false;
      }
    }
    if (!showResult) {
      return false;
    }
    delivered.add(request);
    return true;
  }

  @override
  Future<void> dispose() {
    return _tapController.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final baseUtc = DateTime.utc(2026, 12, 20, 8, 0);

  JourneyTrackingEntity buildEntity({
    BookingType bookingType = BookingType.direct,
    required DemoTrackingStage stage,
    DemoTrackingStage? underlyingActiveStage,
    String ticketNumber = 'TKT-COOR-1',
    String bookingNumber = 'JN-COOR-1',
    int leg1DelayMinutes = 0,
    int leg2DelayMinutes = 0,
  }) {
    final connecting = bookingType == BookingType.connecting;
    return JourneyTrackingEntity(
      ticketNumber: ticketNumber,
      bookingNumber: bookingNumber,
      bookingType: bookingType,
      bookingStatus: BookingStatus.confirmed,
      ticketStatus: TicketStatus.issued,
      stage: stage,
      underlyingActiveStage: underlyingActiveStage ?? stage,
      isReadOnly: false,
      canAdvanceStage: !stage.isTerminal,
      canSimulateDelay: !stage.isTerminal,
      canResetTracking: true,
      activeLegOrder: 1,
      legs: <JourneyTrackingLegEntity>[
        JourneyTrackingLegEntity(
          legOrder: 1,
          operatorName: 'Demo Green Line',
          busName: 'Express 1',
          busType: 'non_ac',
          originName: 'Dhaka',
          destinationName: connecting ? 'Rangpur' : 'Chattogram',
          boardingPoint: 'Gabtoli',
          dropOffPoint: connecting ? 'Modern More' : 'Dampara',
          seatNumber: 'A1',
          boardingStatus: TicketLegBoardingStatus.pending,
          scheduledDepartureAtUtc: baseUtc,
          scheduledArrivalAtUtc: baseUtc.add(const Duration(hours: 5)),
          legStage: TrackingLegStage.departed,
          isPausedOnDelay: false,
          delayMinutes: leg1DelayMinutes,
          transferPoint: connecting ? 'Rangpur' : null,
          bufferMinutes: connecting ? 60 : null,
        ),
        if (connecting)
          JourneyTrackingLegEntity(
            legOrder: 2,
            operatorName: 'Demo Green Line',
            busName: 'Express 2',
            busType: 'non_ac',
            originName: 'Rangpur',
            destinationName: 'Bogura',
            boardingPoint: 'Modern More',
            dropOffPoint: 'Satmatha',
            seatNumber: 'B1',
            boardingStatus: TicketLegBoardingStatus.pending,
            scheduledDepartureAtUtc: baseUtc.add(const Duration(hours: 6)),
            scheduledArrivalAtUtc: baseUtc.add(const Duration(hours: 8)),
            legStage: TrackingLegStage.scheduled,
            isPausedOnDelay: false,
            delayMinutes: leg2DelayMinutes,
            transferPoint: 'Rangpur',
            bufferMinutes: 60,
          ),
      ],
      locationSnapshot: TrackingLocationSnapshot(
        currentSegmentStage: underlyingActiveStage ?? stage,
        currentStopName: connecting ? 'Rangpur' : 'Dhaka',
        currentPointName: connecting ? 'Modern More' : 'Gabtoli',
        nextStopKind: TrackingNextStopKind.finalDestination,
        nextStopName: connecting ? 'Bogura' : 'Chattogram',
        progressRatio: stage.progressRatioFor(bookingType),
      ),
      etaSummary: TrackingEtaSummary(
        availability: TrackingEtaAvailability.available,
        scheduledDepartureAtUtc: baseUtc,
        scheduledArrivalAtUtc: baseUtc.add(
          Duration(hours: connecting ? 8 : 5),
        ),
        leg1DelayMinutes: leg1DelayMinutes,
        leg2DelayMinutes: leg2DelayMinutes,
        totalEffectiveDelayMinutes: leg1DelayMinutes + leg2DelayMinutes,
      ),
      evaluatedAtUtc: baseUtc,
    );
  }

  late SharedPreferences prefs;
  late PreferencesServiceImpl prefsService;
  late SessionBloc sessionBloc;
  late _FakeJourneyNotificationGateway gateway;
  late PrefsJourneyTrackingNotificationDedupStoreImpl dedupStore;
  late JourneyTrackingNotificationCoordinatorImpl coordinator;
  late _MockJourneyTrackingRepository repo;
  late _FixedClock clock;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
    prefsService = PreferencesServiceImpl(prefs);
    final getUserById = _MockGetUserByIdUsecase();
    when(() => getUserById(any())).thenAnswer(
      (_) async => const Left<Failure, UserEntity>(
        Failure(type: FailureType.notFound, code: 'user_not_found'),
      ),
    );
    sessionBloc = SessionBloc(prefsService, getUserById);
    gateway = _FakeJourneyNotificationGateway();
    dedupStore = PrefsJourneyTrackingNotificationDedupStoreImpl(prefs);
    coordinator = JourneyTrackingNotificationCoordinatorImpl(
      gateway,
      dedupStore,
      prefsService,
      sessionBloc,
    );
    repo = _MockJourneyTrackingRepository();
    clock = _FixedClock();
  });

  tearDown(() async {
    await coordinator.dispose();
    gateway.dispose();
    await sessionBloc.close();
  });

  group('JourneyTrackingNotificationCoordinator & Usecase Triggers', () {
    test(
      'deduplicates shared booking events across sibling passenger tickets, repeated triggers, and simulated app restart, while clearing on Reset',
      () async {
        sessionBloc.add(
          const SessionStarted(userId: 'user_rahim', rememberMe: false),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        final advanceUsecase = AdvanceDemoTrackingStageUsecaseImpl(
          repo,
          sessionBloc,
          clock,
          coordinator,
        );
        final resetUsecase = ResetDemoTrackingUsecaseImpl(
          repo,
          sessionBloc,
          clock,
          coordinator,
        );

        final sibling1 = buildEntity(
          ticketNumber: 'TKT-PASS-1',
          bookingNumber: 'JN-SHARED-1',
          stage: DemoTrackingStage.departed,
        );
        final sibling2 = buildEntity(
          ticketNumber: 'TKT-PASS-2',
          bookingNumber: 'JN-SHARED-1',
          stage: DemoTrackingStage.departed,
        );

        when(
          () => repo.advanceDemoTrackingStage(
            authenticatedUserId: 'user_rahim',
            ticketNumber: 'TKT-PASS-1',
            languageCode: 'en',
            nowUtcMs: any(named: 'nowUtcMs'),
            expectedStage: any(named: 'expectedStage'),
          ),
        ).thenAnswer((_) async => Right<Failure, JourneyTrackingEntity>(sibling1));
        when(
          () => repo.advanceDemoTrackingStage(
            authenticatedUserId: 'user_rahim',
            ticketNumber: 'TKT-PASS-2',
            languageCode: 'en',
            nowUtcMs: any(named: 'nowUtcMs'),
            expectedStage: any(named: 'expectedStage'),
          ),
        ).thenAnswer((_) async => Right<Failure, JourneyTrackingEntity>(sibling2));
        when(
          () => repo.resetDemoTracking(
            authenticatedUserId: 'user_rahim',
            ticketNumber: 'TKT-PASS-1',
            languageCode: 'en',
            nowUtcMs: any(named: 'nowUtcMs'),
          ),
        ).thenAnswer(
          (_) async => Right<Failure, JourneyTrackingEntity>(
            buildEntity(
              ticketNumber: 'TKT-PASS-1',
              bookingNumber: 'JN-SHARED-1',
              stage: DemoTrackingStage.scheduled,
            ),
          ),
        );

        await advanceUsecase(ticketNumber: 'TKT-PASS-1', languageCode: 'en');
        // Opening/triggering on sibling passenger ticket for same booking event -> deduplicated.
        await advanceUsecase(ticketNumber: 'TKT-PASS-2', languageCode: 'en');
        expect(gateway.delivered.length, 1);

        // Simulate app restart with new dedup store & coordinator reading same SharedPreferences.
        final restartedStore = PrefsJourneyTrackingNotificationDedupStoreImpl(
          prefs,
        );
        final restartedCoordinator = JourneyTrackingNotificationCoordinatorImpl(
          gateway,
          restartedStore,
          prefsService,
          sessionBloc,
        );
        await restartedCoordinator.onMutationSucceeded(
          trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
          entity: sibling1,
          expectedOwnerUserId: 'user_rahim',
          languageCode: 'en',
        );
        expect(gateway.delivered.length, 1);
        await restartedCoordinator.dispose();

        // Explicit Reset clears booking's delivered keys so a new demo cycle notifies again.
        await resetUsecase(ticketNumber: 'TKT-PASS-1', languageCode: 'en');
        await advanceUsecase(ticketNumber: 'TKT-PASS-1', languageCode: 'en');
        expect(gateway.delivered.length, 2);
      },
    );

    test('load/refresh and failed mutations never trigger notifications', () async {
      sessionBloc.add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final loadUsecase = LoadJourneyTrackingUsecaseImpl(
        repo,
        sessionBloc,
        clock,
      );
      final advanceUsecase = AdvanceDemoTrackingStageUsecaseImpl(
        repo,
        sessionBloc,
        clock,
        coordinator,
      );
      final delayUsecase = SimulateTrackingDelayUsecaseImpl(
        repo,
        sessionBloc,
        clock,
        coordinator,
      );

      when(
        () => repo.loadAuthenticatedTracking(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-1',
          languageCode: 'en',
          nowUtcMs: any(named: 'nowUtcMs'),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(
            buildEntity(
              ticketNumber: 'TKT-1',
              stage: DemoTrackingStage.departed,
            ),
          ),
        ),
      );
      when(
        () => repo.advanceDemoTrackingStage(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-1',
          languageCode: 'en',
          nowUtcMs: any(named: 'nowUtcMs'),
          expectedStage: any(named: 'expectedStage'),
        ),
      ).thenAnswer(
        (_) async => const Left<Failure, JourneyTrackingEntity>(
          Failure(type: FailureType.conflict, code: 'stale_tracking_stage'),
        ),
      );
      when(
        () => repo.simulateTrackingDelay(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-1',
          languageCode: 'en',
          nowUtcMs: any(named: 'nowUtcMs'),
          expectedStage: any(named: 'expectedStage'),
          expectedTotalDelayMinutes: any(named: 'expectedTotalDelayMinutes'),
        ),
      ).thenAnswer(
        (_) async => const Left<Failure, JourneyTrackingEntity>(
          Failure(type: FailureType.database, code: 'database_error'),
        ),
      );

      await loadUsecase(ticketNumber: 'TKT-1', languageCode: 'en');
      await loadUsecase(ticketNumber: 'TKT-1', languageCode: 'en');
      await advanceUsecase(ticketNumber: 'TKT-1', languageCode: 'en');
      await delayUsecase(ticketNumber: 'TKT-1', languageCode: 'en');

      expect(gateway.delivered, isEmpty);
    });

    test('guests receive zero notifications and logout or account switch invalidates in-flight notification delivery', () async {
      // Unauthenticated guest -> zero notifications.
      await coordinator.onMutationSucceeded(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: buildEntity(stage: DemoTrackingStage.departed),
        expectedOwnerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(gateway.delivered, isEmpty);

      // Sign in as Rahim and start notification while permission check is suspended.
      sessionBloc.add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      gateway.permissionGate = Completer<bool>();
      final pendingLogout = coordinator.onMutationSucceeded(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: buildEntity(stage: DemoTrackingStage.departed),
        expectedOwnerUserId: 'user_rahim',
        languageCode: 'en',
      );

      // Owner logs out before async step resolves.
      sessionBloc.add(const SessionCleared());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      gateway.permissionGate!.complete(true);
      await pendingLogout;
      expect(gateway.delivered, isEmpty);

      // Log back in as Rahim, start a delay notification, then switch to Karim in flight.
      sessionBloc.add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      gateway.permissionGate = Completer<bool>();
      final pendingSwitch = coordinator.onMutationSucceeded(
        trigger: JourneyTrackingNotificationTrigger.delaySimulated,
        entity: buildEntity(
          stage: DemoTrackingStage.delayed,
          underlyingActiveStage: DemoTrackingStage.departed,
          leg1DelayMinutes: 15,
        ),
        expectedOwnerUserId: 'user_rahim',
        languageCode: 'en',
      );

      sessionBloc.add(
        const SessionStarted(userId: 'user_karim', rememberMe: false),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      gateway.permissionGate!.complete(true);
      await pendingSwitch;
      expect(gateway.delivered, isEmpty);
    });

    test('denied Android 13+ permission does not crash, does not claim delivered, and does not repeatedly prompt', () async {
      sessionBloc.add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      gateway.permissionGranted = false;
      gateway.requestPermissionResult = false;

      final departed = buildEntity(stage: DemoTrackingStage.departed);
      await coordinator.onMutationSucceeded(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: departed,
        expectedOwnerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(gateway.requestPermissionCalls, 1);
      expect(gateway.delivered, isEmpty);
      expect(dedupStore.hasRequestedPermission, isTrue);

      // Subsequent events must not re-prompt OS dialog once denied.
      await coordinator.onMutationSucceeded(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: buildEntity(stage: DemoTrackingStage.completed),
        expectedOwnerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(gateway.requestPermissionCalls, 1);
      expect(gateway.delivered, isEmpty);

      // Once permission is granted externally later, notification still delivers cleanly.
      gateway.permissionGranted = true;
      await coordinator.onMutationSucceeded(
        trigger: JourneyTrackingNotificationTrigger.stageAdvanced,
        entity: departed,
        expectedOwnerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(gateway.delivered.length, 1);
    });

    test('simulated delay produces 1 notification per increment and skips duplicate repeats at cap', () async {
      sessionBloc.add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final delay1 = buildEntity(
        stage: DemoTrackingStage.delayed,
        underlyingActiveStage: DemoTrackingStage.departed,
        leg1DelayMinutes: 15,
      );
      await coordinator.onMutationSucceeded(
        trigger: JourneyTrackingNotificationTrigger.delaySimulated,
        entity: delay1,
        expectedOwnerUserId: 'user_rahim',
        languageCode: 'en',
      );
      await coordinator.onMutationSucceeded(
        trigger: JourneyTrackingNotificationTrigger.delaySimulated,
        entity: delay1,
        expectedOwnerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(gateway.delivered.length, 1);

      // Another +15m increment fires once.
      final delay2 = buildEntity(
        stage: DemoTrackingStage.delayed,
        underlyingActiveStage: DemoTrackingStage.departed,
        leg1DelayMinutes: 30,
      );
      await coordinator.onMutationSucceeded(
        trigger: JourneyTrackingNotificationTrigger.delaySimulated,
        entity: delay2,
        expectedOwnerUserId: 'user_rahim',
        languageCode: 'en',
      );
      expect(gateway.delivered.length, 2);
    });

    test('AndroidJourneyNotificationGatewayImpl handles unsupported platforms and PlatformException safely', () async {
      const channel = MethodChannel(
        AndroidJourneyNotificationGatewayImpl.channelName,
      );

      final unsupportedGateway =
          AndroidJourneyNotificationGatewayImpl.forTesting(
            channel: channel,
            isAndroidPlatform: () => false,
          );
      expect(await unsupportedGateway.isPermissionGranted(), isFalse);
      expect(await unsupportedGateway.requestPermission(), isFalse);
      expect(await unsupportedGateway.consumeInitialTapPayload(), isNull);
      await unsupportedGateway.dispose();

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            throw PlatformException(code: 'ERR', message: 'Failed');
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding
            .instance
            .defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final failingAndroidGateway =
          AndroidJourneyNotificationGatewayImpl.forTesting(
            channel: channel,
            isAndroidPlatform: () => true,
          );
      expect(await failingAndroidGateway.isPermissionGranted(), isFalse);
      expect(await failingAndroidGateway.requestPermission(), isFalse);
      expect(await failingAndroidGateway.consumeInitialTapPayload(), isNull);
      await failingAndroidGateway.dispose();
    });
  });
}
