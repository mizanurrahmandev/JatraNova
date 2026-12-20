import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/journey_tracking/data/datasources/journey_tracking_local_datasource.dart';
import 'package:jatra_nova/features/journey_tracking/data/repositories/journey_tracking_repository_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_eta_calculator.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_state_machine.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/advance_demo_tracking_stage_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_advance_demo_tracking_stage_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_load_journey_tracking_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_reset_demo_tracking_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_simulate_tracking_delay_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/load_journey_tracking_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/reset_demo_tracking_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/simulate_tracking_delay_usecase_impl.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_bloc.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_event.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockLoadJourneyTrackingUsecase extends Mock
    implements ILoadJourneyTrackingUsecase {}

class _MockAdvanceDemoTrackingStageUsecase extends Mock
    implements IAdvanceDemoTrackingStageUsecase {}

class _MockSimulateTrackingDelayUsecase extends Mock
    implements ISimulateTrackingDelayUsecase {}

class _MockResetDemoTrackingUsecase extends Mock
    implements IResetDemoTrackingUsecase {}

class _MockSessionBloc extends Mock implements SessionBloc {}

class _MockGetUserByIdUsecase extends Mock implements IGetUserByIdUsecase {}

class _FakeBookingClock implements IBookingClock {
  _FakeBookingClock(this._nowUtcMs);

  final int _nowUtcMs;

  @override
  int nowUtcMs() => _nowUtcMs;
}

void main() {
  final baseNowUtcMs = DateTime.utc(2026, 12, 16, 8, 0).millisecondsSinceEpoch;
  final dep1UtcMs = DateTime.utc(2026, 12, 18, 1, 0).millisecondsSinceEpoch;
  final arr1UtcMs = DateTime.utc(2026, 12, 18, 7, 0).millisecondsSinceEpoch;
  final dep2UtcMs = DateTime.utc(2026, 12, 18, 8, 0).millisecondsSinceEpoch;
  final arr2UtcMs = DateTime.utc(2026, 12, 18, 10, 30).millisecondsSinceEpoch;

  JourneyTrackingEntity makeDirectEntity({
    String ticketNumber = 'TKT-DIRECT-1',
    String stage = 'scheduled',
    int delayMinutes = 0,
    bool isReadOnly = false,
  }) {
    return JourneyTrackingEtaCalculator.buildTrackingEntity(
      snapshot: JourneyTrackingTicketSnapshot(
        ticketNumber: ticketNumber,
        bookingNumber: 'JN-DIRECT-1',
        ticketStatus: TicketStatus.issued,
        bookingStatus: BookingStatus.confirmed,
        bookingType: BookingType.direct,
        ticketOwnerUserId: isReadOnly ? null : 'user_rahim',
        bookingUserId: isReadOnly ? null : 'user_rahim',
        ticketHolderMobileCanonical: '01711000001',
        isTransferredReplacementTicket: false,
        legs: <JourneyTrackingLegInput>[
          JourneyTrackingLegInput(
            legOrder: 1,
            operatorId: 'op_1',
            operatorName: 'JatraNova Demo Coach',
            busName: 'Demo Express AC',
            busType: 'ac_business',
            originName: 'Dhaka',
            destinationName: 'Rajshahi',
            boardingPoint: 'Gabtoli Demo Counter',
            dropOffPoint: 'Rajshahi Shiroil Stand',
            seatNumber: 'B1',
            boardingStatus: TicketLegBoardingStatus.pending,
            departureAtUtcMs: dep1UtcMs,
            arrivalAtUtcMs: arr1UtcMs,
            demoTrackingStageRaw: stage,
            demoDelayMinutes: delayMinutes,
          ),
        ],
      ),
      isReadOnly: isReadOnly,
      nowUtcMs: baseNowUtcMs,
    );
  }

  JourneyTrackingEntity makeTransitEntity({
    String ticketNumber = 'TKT-TRANSIT-1',
    String leg1Stage = 'scheduled',
    int leg1Delay = 0,
    String leg2Stage = 'scheduled',
    int leg2Delay = 0,
    bool isReadOnly = false,
  }) {
    return JourneyTrackingEtaCalculator.buildTrackingEntity(
      snapshot: JourneyTrackingTicketSnapshot(
        ticketNumber: ticketNumber,
        bookingNumber: 'JN-TRANSIT-1',
        ticketStatus: TicketStatus.issued,
        bookingStatus: BookingStatus.confirmed,
        bookingType: BookingType.connecting,
        ticketOwnerUserId: isReadOnly ? null : 'user_rahim',
        bookingUserId: isReadOnly ? null : 'user_rahim',
        ticketHolderMobileCanonical: '01711000001',
        isTransferredReplacementTicket: false,
        legs: <JourneyTrackingLegInput>[
          JourneyTrackingLegInput(
            legOrder: 1,
            operatorId: 'op_1',
            operatorName: 'JatraNova Demo Coach',
            busName: 'Leg 1 Coach',
            busType: 'ac_business',
            originName: 'Dhaka',
            destinationName: 'Rangpur',
            boardingPoint: 'Kallyanpur Counter',
            dropOffPoint: 'Rangpur Hub',
            seatNumber: 'B1',
            boardingStatus: TicketLegBoardingStatus.pending,
            departureAtUtcMs: dep1UtcMs,
            arrivalAtUtcMs: arr1UtcMs,
            demoTrackingStageRaw: leg1Stage,
            demoDelayMinutes: leg1Delay,
            transferPoint: 'Rangpur',
            bufferMinutes: 60,
          ),
          JourneyTrackingLegInput(
            legOrder: 2,
            operatorId: 'op_1',
            operatorName: 'JatraNova Demo Coach',
            busName: 'Leg 2 Coach',
            busType: 'ac_business',
            originName: 'Rangpur',
            destinationName: 'Bogura',
            boardingPoint: 'Rangpur Hub Bay 2',
            dropOffPoint: 'Satmatha Stand',
            seatNumber: 'C1',
            boardingStatus: TicketLegBoardingStatus.pending,
            departureAtUtcMs: dep2UtcMs,
            arrivalAtUtcMs: arr2UtcMs,
            demoTrackingStageRaw: leg2Stage,
            demoDelayMinutes: leg2Delay,
            transferPoint: 'Rangpur',
            bufferMinutes: 60,
          ),
        ],
      ),
      isReadOnly: isReadOnly,
      nowUtcMs: baseNowUtcMs,
    );
  }

  group('JourneyTrackingBloc Unit Tests (Session Isolation & State Contracts)', () {
    late _MockLoadJourneyTrackingUsecase loadUsecase;
    late _MockAdvanceDemoTrackingStageUsecase advanceUsecase;
    late _MockSimulateTrackingDelayUsecase delayUsecase;
    late _MockResetDemoTrackingUsecase resetUsecase;
    late _MockSessionBloc sessionBloc;
    late StreamController<SessionState> sessionController;

    SessionState currentSession = const SessionState(
      status: SessionStatus.authenticated,
      userId: 'user_rahim',
    );

    void setSession(SessionState next) {
      currentSession = next;
      when(() => sessionBloc.state).thenReturn(currentSession);
      sessionController.add(next);
    }

    JourneyTrackingBloc createBloc() => JourneyTrackingBloc(
      loadUsecase,
      advanceUsecase,
      delayUsecase,
      resetUsecase,
      sessionBloc,
    );

    setUp(() {
      loadUsecase = _MockLoadJourneyTrackingUsecase();
      advanceUsecase = _MockAdvanceDemoTrackingStageUsecase();
      delayUsecase = _MockSimulateTrackingDelayUsecase();
      resetUsecase = _MockResetDemoTrackingUsecase();
      sessionBloc = _MockSessionBloc();
      sessionController = StreamController<SessionState>.broadcast();
      currentSession = const SessionState(
        status: SessionStatus.authenticated,
        userId: 'user_rahim',
      );
      when(() => sessionBloc.state).thenReturn(currentSession);
      when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);
    });

    tearDown(() async {
      await sessionController.close();
    });

    test('loads Direct and Transit tracking states cleanly for authenticated owner', () async {
      final direct = makeDirectEntity();
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-DIRECT-1',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(direct),
        ),
      );

      final bloc = createBloc();
      addTearDown(bloc.close);

      final emitted = <JourneyTrackingState>[];
      final sub = bloc.stream.listen(emitted.add);
      addTearDown(sub.cancel);

      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-DIRECT-1'));
      await Future<void>.delayed(Duration.zero);

      expect(emitted.map((s) => s.status), <JourneyTrackingStatus>[
        JourneyTrackingStatus.loading,
        JourneyTrackingStatus.loaded,
      ]);
      expect(bloc.state.hasTracking, isTrue);
      expect(bloc.state.tracking!.isConnecting, isFalse);
      expect(bloc.state.tracking!.stage, DemoTrackingStage.scheduled);
      expect(bloc.state.tracking!.activeLegOrder, 1);
      expect(bloc.state.tracking!.locationSnapshot.nextStopKind, TrackingNextStopKind.finalDestination);
      expect(bloc.state.tracking!.locationSnapshot.nextStopName, 'Rajshahi');
      expect(bloc.state.isGuestReadOnly, isFalse);
      expect(bloc.state.canAdvanceStage, isTrue);
      expect(bloc.state.canSimulateDelay, isTrue);
      expect(bloc.state.canResetTracking, isFalse);

      // Load Transit ticket
      final transit = makeTransitEntity(leg1Stage: 'transfer_waiting', leg1Delay: 15);
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-TRANSIT-1',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(transit),
        ),
      );

      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-TRANSIT-1'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, JourneyTrackingStatus.loaded);
      expect(bloc.state.tracking!.isConnecting, isTrue);
      expect(bloc.state.tracking!.legs.length, 2);
      expect(bloc.state.tracking!.stage, DemoTrackingStage.transferWaiting);
      expect(bloc.state.tracking!.etaSummary.remainingTransferBufferMinutes, 45);
      expect(bloc.state.tracking!.etaSummary.isTransferBufferImpacted, isTrue);
    });

    test('handles ineligible, revokedExchanged, notFound, degraded unavailable, and repository failures with retry', () async {
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-REVOKED',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => const Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.revokedExchanged(),
        ),
      );
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-NOT-FOUND',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => const Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.notFound(),
        ),
      );
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-DEGRADED',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(makeDirectEntity(stage: 'corrupt_stage')),
        ),
      );

      var attempt = 0;
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-ERR',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer((_) async {
        attempt++;
        if (attempt == 1) {
          return const Left<Failure, JourneyTrackingLoadResult>(
            Failure(type: FailureType.database, code: 'database_error'),
          );
        }
        return Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(makeDirectEntity(ticketNumber: 'TKT-ERR')),
        );
      });

      final bloc = createBloc();
      addTearDown(bloc.close);

      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-REVOKED'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.unavailable);
      expect(bloc.state.loadStatus, JourneyTrackingLoadStatus.revokedExchanged);
      expect(
        bloc.state.ineligibilityReason,
        TrackingIneligibilityReason.ticketRevokedExchanged,
      );
      expect(bloc.state.tracking, isNull);

      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-NOT-FOUND'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.unavailable);
      expect(bloc.state.loadStatus, JourneyTrackingLoadStatus.notFound);
      expect(bloc.state.tracking, isNull);

      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-DEGRADED'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.unavailable);
      expect(bloc.state.tracking, isNull);

      // Database failure -> canRetry == true -> Refresh recovers to loaded
      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-ERR'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.error);
      expect(bloc.state.failureType, FailureType.database);
      expect(bloc.state.canRetry, isTrue);

      bloc.add(const JourneyTrackingRefreshRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.loaded);
      expect(bloc.state.tracking?.ticketNumber, 'TKT-ERR');
    });

    test('session switch during in-flight load discards stale user data without cross-user leak', () async {
      final rahimCompleter =
          Completer<Either<Failure, JourneyTrackingLoadResult>>();
      final karimCompleter =
          Completer<Either<Failure, JourneyTrackingLoadResult>>();

      var loadCalls = 0;
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-SWITCH',
          guestMobile: any(named: 'guestMobile'),
          languageCode: any(named: 'languageCode'),
        ),
      ).thenAnswer((_) {
        loadCalls++;
        return loadCalls == 1 ? rahimCompleter.future : karimCompleter.future;
      });

      final bloc = createBloc();
      addTearDown(bloc.close);

      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-SWITCH'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.loading);

      // Switch session from Rahim -> Karim before Rahim's query completes
      setSession(
        const SessionState(
          status: SessionStatus.authenticated,
          userId: 'user_karim',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      // Rahim's late response completes with sensitive entity -> MUST be ignored
      rahimCompleter.complete(
        Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(makeDirectEntity(ticketNumber: 'TKT-SWITCH')),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.loading);
      expect(bloc.state.tracking, isNull);

      // Karim gets neutral notFound
      karimCompleter.complete(
        const Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.notFound(),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.unavailable);
      expect(bloc.state.loadStatus, JourneyTrackingLoadStatus.notFound);
      expect(bloc.state.tracking, isNull);
    });

    test('session switch to guest during in-flight mutation purges state and discards late completion', () async {
      final loaded = makeDirectEntity(ticketNumber: 'TKT-MUT');
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-MUT',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(loaded),
        ),
      );

      final mutCompleter = Completer<Either<Failure, JourneyTrackingEntity>>();
      when(
        () => advanceUsecase(
          ticketNumber: 'TKT-MUT',
          languageCode: 'en',
          expectedStage: DemoTrackingStage.scheduled,
        ),
      ).thenAnswer((_) => mutCompleter.future);

      final bloc = createBloc();
      addTearDown(bloc.close);

      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-MUT'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.loaded);

      bloc.add(const JourneyTrackingAdvanceStageRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.mutating);

      // Logout mid-mutation
      setSession(const SessionState(status: SessionStatus.guest));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.unauthorized);
      expect(bloc.state.tracking, isNull);

      // Late mutation completion must NOT emit mutationSuccess or leak data
      mutCompleter.complete(
        Right<Failure, JourneyTrackingEntity>(
          makeDirectEntity(ticketNumber: 'TKT-MUT', stage: 'boarding'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.unauthorized);
      expect(bloc.state.tracking, isNull);
    });

    test('rapid ticket switch rejects stale response and close() stops further emissions safely', () async {
      final firstCompleter =
          Completer<Either<Failure, JourneyTrackingLoadResult>>();
      final secondCompleter =
          Completer<Either<Failure, JourneyTrackingLoadResult>>();

      when(
        () => loadUsecase(
          ticketNumber: 'TKT-1',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer((_) => firstCompleter.future);
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-2',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer((_) => secondCompleter.future);

      final bloc = createBloc();
      final states = <JourneyTrackingState>[];
      final sub = bloc.stream.listen(states.add);
      addTearDown(sub.cancel);

      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-1'));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-2'));
      await Future<void>.delayed(Duration.zero);

      // Late response for TKT-1 must be ignored
      firstCompleter.complete(
        Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(makeDirectEntity(ticketNumber: 'TKT-1')),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.loading);
      expect(bloc.state.ticketNumber, 'TKT-2');

      // Close before TKT-2 completes
      await bloc.close();
      final countAtClose = states.length;
      secondCompleter.complete(
        Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(makeDirectEntity(ticketNumber: 'TKT-2')),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(states.length, countAtClose);
    });

    test('rejects stale expectedStage against loaded state without invoking mutation and blocks unauthenticated load without guestMobile', () async {
      final loaded = makeDirectEntity(ticketNumber: 'TKT-STALE', stage: 'boarding');
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-STALE',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(loaded),
        ),
      );

      final bloc = createBloc();
      addTearDown(bloc.close);

      expect(bloc.state.status, JourneyTrackingStatus.initial);
      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-STALE'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.tracking?.stage, DemoTrackingStage.boarding);

      // Caller passes stale expectedStage: scheduled -> BLoC rejects without invoking advanceUsecase and refreshes via loadUsecase
      bloc.add(
        const JourneyTrackingAdvanceStageRequested(
          expectedStage: DemoTrackingStage.scheduled,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      verifyNever(
        () => advanceUsecase(
          ticketNumber: any(named: 'ticketNumber'),
          languageCode: any(named: 'languageCode'),
          expectedStage: any(named: 'expectedStage'),
        ),
      );
      verify(
        () => loadUsecase(
          ticketNumber: 'TKT-STALE',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).called(2);
      expect(bloc.state.status, JourneyTrackingStatus.error);
      expect(bloc.state.failureType, FailureType.conflict);
      expect(bloc.state.failureCode, 'stale_tracking_stage');

      // Switch to guest with no guestMobile -> loading without mobile fails closed to unauthorized
      setSession(const SessionState(status: SessionStatus.guest));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-STALE'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.unauthorized);
      expect(bloc.state.failureCode, 'auth_required');
    });

    test('successful mutation reloads authoritative data from repository and failed mutation refreshes authoritative state', () async {
      var currentStage = 'scheduled';
      when(
        () => loadUsecase(
          ticketNumber: 'TKT-SYNC',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => Right<Failure, JourneyTrackingLoadResult>(
          JourneyTrackingLoadResult.found(
            makeDirectEntity(ticketNumber: 'TKT-SYNC', stage: currentStage),
          ),
        ),
      );
      when(
        () => advanceUsecase(
          ticketNumber: 'TKT-SYNC',
          languageCode: 'en',
          expectedStage: DemoTrackingStage.scheduled,
        ),
      ).thenAnswer((_) async {
        currentStage = 'boarding';
        return Right<Failure, JourneyTrackingEntity>(
          makeDirectEntity(ticketNumber: 'TKT-SYNC', stage: 'boarding'),
        );
      });

      final bloc = createBloc();
      addTearDown(bloc.close);

      bloc.add(const JourneyTrackingStarted(ticketNumber: 'TKT-SYNC'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.tracking?.stage, DemoTrackingStage.scheduled);

      // Successful advance reloads via loadUsecase
      bloc.add(
        const JourneyTrackingAdvanceStageRequested(
          expectedStage: DemoTrackingStage.scheduled,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, JourneyTrackingStatus.mutationSuccess);
      expect(bloc.state.activeMutation, JourneyTrackingMutationType.advanceStage);
      expect(bloc.state.tracking?.stage, DemoTrackingStage.boarding);
      verify(
        () => loadUsecase(
          ticketNumber: 'TKT-SYNC',
          guestMobile: null,
          languageCode: 'en',
        ),
      ).called(2);

      // Simulate external change to 'departed' while state still shows 'boarding',
      // and simulate conflict failure on mutation -> BLoC refreshes authoritative 'departed' state.
      currentStage = 'departed';
      when(
        () => advanceUsecase(
          ticketNumber: 'TKT-SYNC',
          languageCode: 'en',
          expectedStage: DemoTrackingStage.boarding,
        ),
      ).thenAnswer(
        (_) async => const Left<Failure, JourneyTrackingEntity>(
          Failure(type: FailureType.conflict, code: 'stale_tracking_stage'),
        ),
      );

      bloc.add(
        const JourneyTrackingAdvanceStageRequested(
          expectedStage: DemoTrackingStage.boarding,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, JourneyTrackingStatus.error);
      expect(bloc.state.failureType, FailureType.conflict);
      expect(bloc.state.failureCode, 'stale_tracking_stage');
      expect(bloc.state.tracking?.stage, DemoTrackingStage.departed);
    });
  });

  group('JourneyTrackingBloc Real SQLite Integration Tests (Step 1 + 1.1 + Step 2)', () {
    late Database db;
    late JourneyTrackingRepositoryImpl repository;
    late SessionBloc sessionBloc;
    late _FakeBookingClock clock;
    late LoadJourneyTrackingUsecaseImpl loadUsecase;
    late AdvanceDemoTrackingStageUsecaseImpl advanceUsecase;
    late SimulateTrackingDelayUsecaseImpl delayUsecase;
    late ResetDemoTrackingUsecaseImpl resetUsecase;

    setUpAll(() {
      sqfliteFfiInit();
    });

    setUp(() async {
      await AppDatabase.configureForTesting(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
        seedOnCreate: true,
        seedNowUtcMs: baseNowUtcMs,
      );
      db = await AppDatabase.instance.database;

      repository = JourneyTrackingRepositoryImpl(
        JourneyTrackingLocalDataSourceImpl(db),
      );
      clock = _FakeBookingClock(baseNowUtcMs);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final prefsService = PreferencesServiceImpl(prefs);
      final mockGetUser = _MockGetUserByIdUsecase();
      when(() => mockGetUser(any())).thenAnswer(
        (_) async => const Left<Failure, UserEntity>(
          Failure(type: FailureType.notFound),
        ),
      );
      sessionBloc = SessionBloc(prefsService, mockGetUser);

      loadUsecase = LoadJourneyTrackingUsecaseImpl(repository, sessionBloc, clock);
      advanceUsecase = AdvanceDemoTrackingStageUsecaseImpl(
        repository,
        sessionBloc,
        clock,
      );
      delayUsecase = SimulateTrackingDelayUsecaseImpl(
        repository,
        sessionBloc,
        clock,
      );
      resetUsecase = ResetDemoTrackingUsecaseImpl(repository, sessionBloc, clock);
    });

    tearDown(() async {
      await sessionBloc.close();
      await AppDatabase.resetConfiguration();
    });

    JourneyTrackingBloc createRealBloc() => JourneyTrackingBloc(
      loadUsecase,
      advanceUsecase,
      delayUsecase,
      resetUsecase,
      sessionBloc,
    );

    Future<void> seedDirectBooking({
      required String bookingId,
      required String bookingNumber,
      required String? ownerUserId,
      required String ticketNumber,
      String holderMobile = '01711000001',
      String ticketStatus = 'issued',
      String bookingStatus = 'confirmed',
      String stage = 'scheduled',
      int delayMinutes = 0,
      String seat = 'D2',
    }) async {
      final now = baseNowUtcMs;
      await db.transaction((Transaction txn) async {
        await txn.insert(DbTables.bookings, <String, Object?>{
          BookingsCols.id: bookingId,
          BookingsCols.bookingNumber: bookingNumber,
          BookingsCols.userId: ownerUserId,
          BookingsCols.bookingType: 'direct',
          BookingsCols.bookingStatus: bookingStatus,
          BookingsCols.paymentStatus: 'paid',
          BookingsCols.totalAmountMinor: 100000,
          BookingsCols.createdAt: now,
          BookingsCols.updatedAt: now,
        });
        final leg1Id = '${bookingId}_leg1';
        await txn.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: leg1Id,
          BookingLegsCols.bookingId: bookingId,
          BookingLegsCols.tripId: 'trip_dac_rjh_d1',
          BookingLegsCols.legOrder: 1,
          BookingLegsCols.demoTrackingStage: stage,
          BookingLegsCols.demoDelayMinutes: delayMinutes,
        });
        final bpId = '${bookingId}_bp1';
        await txn.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: bpId,
          BookingPassengersCols.bookingId: bookingId,
          BookingPassengersCols.bookingLegId: leg1Id,
          BookingPassengersCols.tripId: 'trip_dac_rjh_d1',
          BookingPassengersCols.passengerGroupIndex: 1,
          BookingPassengersCols.passengerName: 'Rahim Ahmed',
          BookingPassengersCols.passengerMobile: holderMobile,
          BookingPassengersCols.seatId: 'trip_dac_rjh_d1_seat_$seat',
          BookingPassengersCols.seatNumberSnapshot: seat,
        });
        final ticketId = '${bookingId}_tkt_1';
        await txn.insert(DbTables.tickets, <String, Object?>{
          TicketsCols.id: ticketId,
          TicketsCols.ticketNumber: ticketNumber,
          TicketsCols.bookingId: bookingId,
          TicketsCols.passengerGroupIndex: 1,
          TicketsCols.ownerUserId: ownerUserId,
          TicketsCols.holderName: 'Rahim Ahmed',
          TicketsCols.holderMobile: holderMobile,
          TicketsCols.originalTicketPriceMinor: 100000,
          TicketsCols.status: ticketStatus,
          TicketsCols.issuedAt: now,
        });
        await txn.insert(DbTables.ticketLegs, <String, Object?>{
          TicketLegsCols.id: '${ticketId}_tl1',
          TicketLegsCols.ticketId: ticketId,
          TicketLegsCols.bookingId: bookingId,
          TicketLegsCols.bookingLegId: leg1Id,
          TicketLegsCols.legOrder: 1,
          TicketLegsCols.bookingPassengerId: bpId,
          TicketLegsCols.passengerGroupIndex: 1,
          TicketLegsCols.boardingStatus:
              ticketStatus == 'cancelled' ? 'cancelled' : 'pending',
        });
      });
    }

    Future<void> seedTransitWithTwoPassengers({
      required String bookingId,
      required String bookingNumber,
      required String? ownerUserId,
      required String ticket1Number,
      required String ticket2Number,
    }) async {
      final now = baseNowUtcMs;
      await db.transaction((Transaction txn) async {
        await txn.insert(DbTables.bookings, <String, Object?>{
          BookingsCols.id: bookingId,
          BookingsCols.bookingNumber: bookingNumber,
          BookingsCols.userId: ownerUserId,
          BookingsCols.bookingType: 'connecting',
          BookingsCols.bookingStatus: 'confirmed',
          BookingsCols.paymentStatus: 'paid',
          BookingsCols.totalAmountMinor: 270000,
          BookingsCols.createdAt: now,
          BookingsCols.updatedAt: now,
        });
        final leg1Id = '${bookingId}_leg1';
        final leg2Id = '${bookingId}_leg2';
        await txn.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: leg1Id,
          BookingLegsCols.bookingId: bookingId,
          BookingLegsCols.tripId: 'trip_dac_rnp_d0',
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
          BookingLegsCols.tripId: 'trip_rnp_bgr_d0',
          BookingLegsCols.legOrder: 2,
          BookingLegsCols.transferPointEn: 'Rangpur',
          BookingLegsCols.transferPointBn: 'রংপুর',
          BookingLegsCols.bufferMinutes: 60,
          BookingLegsCols.demoTrackingStage: 'scheduled',
          BookingLegsCols.demoDelayMinutes: 0,
        });

        for (var p = 1; p <= 2; p++) {
          final seat = p == 1 ? 'B1' : 'C1';
          final mobile = p == 1 ? '01711000001' : '01822000099';
          final bp1Id = '${bookingId}_bp1_$p';
          final bp2Id = '${bookingId}_bp2_$p';
          await txn.insert(DbTables.bookingPassengers, <String, Object?>{
            BookingPassengersCols.id: bp1Id,
            BookingPassengersCols.bookingId: bookingId,
            BookingPassengersCols.bookingLegId: leg1Id,
            BookingPassengersCols.tripId: 'trip_dac_rnp_d0',
            BookingPassengersCols.passengerGroupIndex: p,
            BookingPassengersCols.passengerName: p == 1 ? 'Rahim Ahmed' : 'Karim',
            BookingPassengersCols.passengerMobile: mobile,
            BookingPassengersCols.seatId: 'trip_dac_rnp_d0_seat_$seat',
            BookingPassengersCols.seatNumberSnapshot: seat,
          });
          await txn.insert(DbTables.bookingPassengers, <String, Object?>{
            BookingPassengersCols.id: bp2Id,
            BookingPassengersCols.bookingId: bookingId,
            BookingPassengersCols.bookingLegId: leg2Id,
            BookingPassengersCols.tripId: 'trip_rnp_bgr_d0',
            BookingPassengersCols.passengerGroupIndex: p,
            BookingPassengersCols.passengerName: p == 1 ? 'Rahim Ahmed' : 'Karim',
            BookingPassengersCols.passengerMobile: mobile,
            BookingPassengersCols.seatId: 'trip_rnp_bgr_d0_seat_$seat',
            BookingPassengersCols.seatNumberSnapshot: seat,
          });
          final ticketId = '${bookingId}_tkt_$p';
          final ticketNumber = p == 1 ? ticket1Number : ticket2Number;
          await txn.insert(DbTables.tickets, <String, Object?>{
            TicketsCols.id: ticketId,
            TicketsCols.ticketNumber: ticketNumber,
            TicketsCols.bookingId: bookingId,
            TicketsCols.passengerGroupIndex: p,
            TicketsCols.ownerUserId: ownerUserId,
            TicketsCols.holderName: p == 1 ? 'Rahim Ahmed' : 'Karim',
            TicketsCols.holderMobile: mobile,
            TicketsCols.originalTicketPriceMinor: 135000,
            TicketsCols.status: 'issued',
            TicketsCols.issuedAt: now,
          });
          await txn.insert(DbTables.ticketLegs, <String, Object?>{
            TicketLegsCols.id: '${ticketId}_tl1',
            TicketLegsCols.ticketId: ticketId,
            TicketLegsCols.bookingId: bookingId,
            TicketLegsCols.bookingLegId: leg1Id,
            TicketLegsCols.legOrder: 1,
            TicketLegsCols.bookingPassengerId: bp1Id,
            TicketLegsCols.passengerGroupIndex: p,
            TicketLegsCols.boardingStatus: 'pending',
          });
          await txn.insert(DbTables.ticketLegs, <String, Object?>{
            TicketLegsCols.id: '${ticketId}_tl2',
            TicketLegsCols.ticketId: ticketId,
            TicketLegsCols.bookingId: bookingId,
            TicketLegsCols.bookingLegId: leg2Id,
            TicketLegsCols.legOrder: 2,
            TicketLegsCols.bookingPassengerId: bp2Id,
            TicketLegsCols.passengerGroupIndex: p,
            TicketLegsCols.boardingStatus: 'pending',
          });
        }
      });
    }

    Future<void> signInUser(String userId) async {
      final settled = sessionBloc.stream.firstWhere(
        (SessionState s) => s.isAuthenticated && s.userId == userId,
      );
      sessionBloc.add(SessionStarted(userId: userId, rememberMe: false));
      await settled;
    }

    Future<JourneyTrackingState> dispatchAndSettle(
      JourneyTrackingBloc bloc,
      JourneyTrackingEvent event,
    ) async {
      final settled = bloc.stream.firstWhere(
        (JourneyTrackingState s) =>
            s.status != JourneyTrackingStatus.loading &&
            s.status != JourneyTrackingStatus.mutating,
      );
      bloc.add(event);
      return settled;
    }

    test('Direct stage sequence, terminal rejection, +15m delay cap (720m), and reset preserve domain/SQLite rules', () async {
      await seedDirectBooking(
        bookingId: 'bk_dir_seq',
        bookingNumber: 'JN-DIR-SEQ',
        ownerUserId: 'user_rahim',
        ticketNumber: 'TKT-DIR-SEQ',
      );
      await signInUser('user_rahim');

      final bloc = createRealBloc();
      addTearDown(bloc.close);

      await dispatchAndSettle(
        bloc,
        const JourneyTrackingStarted(ticketNumber: 'TKT-DIR-SEQ'),
      );
      expect(bloc.state.tracking?.stage, DemoTrackingStage.scheduled);

      const expectedSeq = <DemoTrackingStage>[
        DemoTrackingStage.boarding,
        DemoTrackingStage.departed,
        DemoTrackingStage.inTransit,
        DemoTrackingStage.approachingDestination,
        DemoTrackingStage.completed,
      ];
      for (final nextStage in expectedSeq) {
        await dispatchAndSettle(
          bloc,
          const JourneyTrackingAdvanceStageRequested(),
        );
        expect(bloc.state.status, JourneyTrackingStatus.mutationSuccess);
        expect(bloc.state.tracking?.stage, nextStage);
      }

      // Invalid terminal transition at completed
      await dispatchAndSettle(
        bloc,
        const JourneyTrackingAdvanceStageRequested(),
      );
      expect(bloc.state.status, JourneyTrackingStatus.error);
      expect(bloc.state.failureType, FailureType.notEligible);
      expect(bloc.state.tracking?.stage, DemoTrackingStage.completed);

      // Reset -> back to scheduled & 0 delay while booking/tickets stay intact
      await dispatchAndSettle(bloc, const JourneyTrackingResetRequested());
      expect(bloc.state.status, JourneyTrackingStatus.mutationSuccess);
      expect(bloc.state.tracking?.stage, DemoTrackingStage.scheduled);
      expect(bloc.state.tracking?.etaSummary.totalEffectiveDelayMinutes, 0);

      // Verify 720-minute delay cap
      await db.update(
        DbTables.bookingLegs,
        <String, Object?>{BookingLegsCols.demoDelayMinutes: 715},
        where: '${BookingLegsCols.bookingId} = ?',
        whereArgs: const <Object?>['bk_dir_seq'],
      );
      await dispatchAndSettle(bloc, const JourneyTrackingRefreshRequested());
      expect(bloc.state.tracking?.etaSummary.totalEffectiveDelayMinutes, 715);

      await dispatchAndSettle(bloc, const JourneyTrackingDelaySimulated());
      expect(bloc.state.tracking?.stage, DemoTrackingStage.delayed);
      expect(
        bloc.state.tracking?.etaSummary.totalEffectiveDelayMinutes,
        JourneyTrackingStateMachine.maxDemoDelayMinutes,
      );

      // Advancing from delayed recovers forward to boarding keeping 720m delay
      await dispatchAndSettle(
        bloc,
        const JourneyTrackingAdvanceStageRequested(),
      );
      expect(bloc.state.tracking?.stage, DemoTrackingStage.boarding);
      expect(bloc.state.tracking?.etaSummary.totalEffectiveDelayMinutes, 720);
    });

    test('Guest loads verified ticket read-only and rejects Advance, Delay, and Reset without DB changes', () async {
      await seedDirectBooking(
        bookingId: 'bk_guest_1',
        bookingNumber: 'JN-GUEST-1',
        ownerUserId: null,
        ticketNumber: 'TKT-GUEST-1',
        holderMobile: '01811000002',
      );

      final bloc = createRealBloc();
      addTearDown(bloc.close);

      await dispatchAndSettle(
        bloc,
        const JourneyTrackingStarted(
          ticketNumber: 'TKT-GUEST-1',
          guestMobile: '01811000002',
        ),
      );

      expect(bloc.state.status, JourneyTrackingStatus.loaded);
      expect(bloc.state.isGuestReadOnly, isTrue);
      expect(bloc.state.canUseDemoControls, isFalse);

      for (final event in const <JourneyTrackingEvent>[
        JourneyTrackingAdvanceStageRequested(),
        JourneyTrackingDelaySimulated(),
        JourneyTrackingResetRequested(),
      ]) {
        await dispatchAndSettle(bloc, event);
        expect(bloc.state.status, JourneyTrackingStatus.unauthorized);
        expect(bloc.state.failureCode, 'guest_mutation_forbidden');
        expect(bloc.state.isGuestReadOnly, isTrue);
      }

      final rows = await db.query(
        DbTables.bookingLegs,
        where: '${BookingLegsCols.bookingId} = ?',
        whereArgs: const <Object?>['bk_guest_1'],
      );
      expect(rows.single[BookingLegsCols.demoTrackingStage], 'scheduled');
      expect(rows.single[BookingLegsCols.demoDelayMinutes], 0);
    });

    test('Authenticated non-owner receives neutral unavailable/notFound and ineligible cancelled/expired tickets cannot track', () async {
      await seedDirectBooking(
        bookingId: 'bk_owner_rahim',
        bookingNumber: 'JN-RAHIM-1',
        ownerUserId: 'user_rahim',
        ticketNumber: 'TKT-RAHIM-1',
      );
      await seedDirectBooking(
        bookingId: 'bk_expired_karim',
        bookingNumber: 'JN-KARIM-EXP',
        ownerUserId: 'user_karim',
        ticketNumber: 'TKT-KARIM-EXP',
        ticketStatus: 'expired',
        seat: 'D3',
      );

      await signInUser('user_karim');

      final bloc = createRealBloc();
      addTearDown(bloc.close);

      await dispatchAndSettle(
        bloc,
        const JourneyTrackingStarted(ticketNumber: 'TKT-RAHIM-1'),
      );
      expect(bloc.state.status, JourneyTrackingStatus.unavailable);
      expect(bloc.state.loadStatus, JourneyTrackingLoadStatus.notFound);
      expect(bloc.state.tracking, isNull);

      await dispatchAndSettle(
        bloc,
        const JourneyTrackingStarted(ticketNumber: 'TKT-KARIM-EXP'),
      );
      expect(bloc.state.status, JourneyTrackingStatus.unavailable);
      expect(bloc.state.loadStatus, JourneyTrackingLoadStatus.ineligible);
      expect(bloc.state.ineligibilityReason, TrackingIneligibilityReason.ticketExpired);
      expect(bloc.state.tracking, isNull);
    });

    test('Transit Leg 2 gating, Step 1.1 transfer-wait delay recovery, shared multi-passenger progress, and single-passenger cancellation preservation', () async {
      await seedTransitWithTwoPassengers(
        bookingId: 'bk_transit_shared',
        bookingNumber: 'JN-TR-SHARED',
        ownerUserId: 'user_rahim',
        ticket1Number: 'TKT-TR-P1',
        ticket2Number: 'TKT-TR-P2',
      );
      await signInUser('user_rahim');

      final bloc1 = createRealBloc();
      final bloc2 = createRealBloc();
      addTearDown(bloc1.close);
      addTearDown(bloc2.close);

      await dispatchAndSettle(
        bloc1,
        const JourneyTrackingStarted(ticketNumber: 'TKT-TR-P1'),
      );
      expect(bloc1.state.tracking?.isConnecting, isTrue);
      expect(bloc1.state.tracking?.locationSnapshot.nextStopName, 'Rangpur');

      // Advance through transferWaiting (6 steps)
      for (var i = 0; i < 6; i++) {
        await dispatchAndSettle(
          bloc1,
          const JourneyTrackingAdvanceStageRequested(),
        );
      }
      expect(bloc1.state.tracking?.stage, DemoTrackingStage.transferWaiting);
      expect(bloc1.state.tracking?.activeLegOrder, 1);

      // Simulate +15m delay at transferWaiting -> pauses on delayed with Leg 2 delay 15m (Step 1.1)
      await dispatchAndSettle(bloc1, const JourneyTrackingDelaySimulated());
      expect(bloc1.state.tracking?.stage, DemoTrackingStage.delayed);
      expect(bloc1.state.tracking?.etaSummary.leg2DelayMinutes, 15);
      expect(bloc1.state.tracking?.etaSummary.totalEffectiveDelayMinutes, 15);

      // Advance recovers cleanly to leg2Boarding (Leg 2 unlocked!) without double counting delay
      await dispatchAndSettle(
        bloc1,
        const JourneyTrackingAdvanceStageRequested(),
      );
      expect(bloc1.state.tracking?.stage, DemoTrackingStage.leg2Boarding);
      expect(bloc1.state.tracking?.activeLegOrder, 2);
      expect(bloc1.state.tracking?.locationSnapshot.nextStopName, 'Bogura');
      expect(bloc1.state.tracking?.etaSummary.leg2DelayMinutes, 15);
      expect(bloc1.state.tracking?.etaSummary.totalEffectiveDelayMinutes, 15);

      // Passenger 2 observes identical shared booking-level stage & delay
      await dispatchAndSettle(
        bloc2,
        const JourneyTrackingStarted(ticketNumber: 'TKT-TR-P2'),
      );
      expect(bloc2.state.tracking?.stage, DemoTrackingStage.leg2Boarding);
      expect(bloc2.state.tracking?.etaSummary.totalEffectiveDelayMinutes, 15);

      // Cancel Passenger 1's ticket -> Passenger 1 becomes unavailable, Passenger 2 keeps exact progress
      await db.transaction((Transaction txn) async {
        await txn.update(
          DbTables.bookings,
          <String, Object?>{BookingsCols.bookingStatus: 'partially_cancelled'},
          where: '${BookingsCols.id} = ?',
          whereArgs: const <Object?>['bk_transit_shared'],
        );
        await txn.update(
          DbTables.tickets,
          <String, Object?>{TicketsCols.status: 'cancelled'},
          where: '${TicketsCols.ticketNumber} = ?',
          whereArgs: const <Object?>['TKT-TR-P1'],
        );
        await txn.update(
          DbTables.ticketLegs,
          <String, Object?>{TicketLegsCols.boardingStatus: 'cancelled'},
          where: '${TicketLegsCols.ticketId} = ?',
          whereArgs: const <Object?>['bk_transit_shared_tkt_1'],
        );
      });

      await dispatchAndSettle(bloc1, const JourneyTrackingRefreshRequested());
      await dispatchAndSettle(bloc2, const JourneyTrackingRefreshRequested());

      expect(bloc1.state.status, JourneyTrackingStatus.unavailable);
      expect(bloc1.state.ineligibilityReason, TrackingIneligibilityReason.ticketCancelled);
      expect(bloc2.state.status, JourneyTrackingStatus.loaded);
      expect(bloc2.state.tracking?.stage, DemoTrackingStage.leg2Boarding);
      expect(bloc2.state.tracking?.etaSummary.totalEffectiveDelayMinutes, 15);
    });
  });
}
