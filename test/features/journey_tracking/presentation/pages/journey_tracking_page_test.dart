import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_route_args.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_state_machine.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_bloc.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_event.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_state.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/pages/journey_tracking_page.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockJourneyTrackingBloc extends Mock implements JourneyTrackingBloc {}

class _MockLocaleBloc extends Mock implements LocaleBloc {}

class _FakeJourneyTrackingEvent extends Fake implements JourneyTrackingEvent {}

class _FakeLocaleEvent extends Fake implements LocaleEvent {}

JourneyTrackingEntity _buildDirectTracking({
  DemoTrackingStage stage = DemoTrackingStage.inTransit,
  DemoTrackingStage? underlyingActiveStage,
  bool isReadOnly = false,
  int delayMinutes = 0,
  String origin = 'Dhaka',
  String destination = 'Rajshahi',
  String boardingPoint = 'Gabtoli Terminal',
  String dropOffPoint = 'Shiroil Counter',
  String ticketNumber = 'TKT-DIR-001',
}) {
  final effectiveUnderlying =
      underlyingActiveStage ??
      (stage == DemoTrackingStage.delayed
          ? DemoTrackingStage.inTransit
          : stage);
  final scheduledDep = DateTime.utc(2026, 12, 20, 4, 0);
  final scheduledArr = DateTime.utc(2026, 12, 20, 10, 0);
  final isCompleted = effectiveUnderlying == DemoTrackingStage.completed;
  final isDelayed = delayMinutes > 0;
  final isPausedOnDelay = stage == DemoTrackingStage.delayed;
  final legStage = switch (effectiveUnderlying) {
    DemoTrackingStage.scheduled => TrackingLegStage.scheduled,
    DemoTrackingStage.boarding => TrackingLegStage.boarding,
    DemoTrackingStage.departed => TrackingLegStage.departed,
    DemoTrackingStage.inTransit => TrackingLegStage.inTransit,
    DemoTrackingStage.approachingDestination =>
      TrackingLegStage.approachingDestination,
    DemoTrackingStage.completed => TrackingLegStage.completed,
    _ => TrackingLegStage.inTransit,
  };

  return JourneyTrackingEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'JN-DIR-001',
    bookingType: BookingType.direct,
    bookingStatus: BookingStatus.confirmed,
    ticketStatus: TicketStatus.issued,
    stage: stage,
    underlyingActiveStage: effectiveUnderlying,
    isReadOnly: isReadOnly,
    canAdvanceStage: !isReadOnly && !isCompleted,
    canSimulateDelay: !isReadOnly && !isCompleted && delayMinutes < 720,
    canResetTracking: !isReadOnly,
    activeLegOrder: 1,
    legs: <JourneyTrackingLegEntity>[
      JourneyTrackingLegEntity(
        legOrder: 1,
        operatorName: 'Demo Green Line',
        busName: 'Padma Express',
        busType: 'ac_business',
        originName: origin,
        destinationName: destination,
        boardingPoint: boardingPoint,
        dropOffPoint: dropOffPoint,
        seatNumber: 'A1',
        boardingStatus: TicketLegBoardingStatus.pending,
        scheduledDepartureAtUtc: scheduledDep,
        scheduledArrivalAtUtc: scheduledArr,
        legStage: legStage,
        isPausedOnDelay: isPausedOnDelay,
        delayMinutes: delayMinutes,
        simulatedDepartureAtUtc: scheduledDep.add(
          Duration(minutes: delayMinutes),
        ),
        simulatedArrivalAtUtc: scheduledArr.add(
          Duration(minutes: delayMinutes),
        ),
      ),
    ],
    locationSnapshot: TrackingLocationSnapshot(
      currentSegmentStage: stage,
      currentStopName: isCompleted ? destination : origin,
      currentPointName: isCompleted ? dropOffPoint : boardingPoint,
      nextStopKind: isCompleted
          ? TrackingNextStopKind.none
          : TrackingNextStopKind.finalDestination,
      nextStopName: isCompleted ? null : destination,
      nextStopPointName: isCompleted ? null : dropOffPoint,
      progressRatio: effectiveUnderlying.progressRatioFor(BookingType.direct),
    ),
    etaSummary: TrackingEtaSummary(
      availability: isCompleted
          ? TrackingEtaAvailability.completed
          : TrackingEtaAvailability.available,
      scheduledDepartureAtUtc: scheduledDep,
      scheduledArrivalAtUtc: scheduledArr,
      simulatedDepartureAtUtc: scheduledDep.add(
        Duration(minutes: delayMinutes),
      ),
      simulatedArrivalAtUtc: scheduledArr.add(
        Duration(minutes: delayMinutes),
      ),
      leg1DelayMinutes: delayMinutes,
      leg2DelayMinutes: 0,
      totalEffectiveDelayMinutes: delayMinutes,
    ),
    evaluatedAtUtc: DateTime.utc(2026, 12, 20, 6, 0),
    isSimulatedDemo: isDelayed || true,
  );
}

JourneyTrackingEntity _buildTransitTracking({
  DemoTrackingStage stage = DemoTrackingStage.transferWaiting,
  DemoTrackingStage? underlyingActiveStage,
  bool isReadOnly = false,
  int leg1DelayMinutes = 0,
  int leg2DelayMinutes = 0,
  int? remainingTransferBufferMinutes = 45,
  bool isTransferBufferImpacted = false,
  String origin = 'Khulna',
  String transferHub = 'Jashore',
  String destination = 'Benapole',
  String ticketNumber = 'TKT-TRN-001',
}) {
  final effectiveUnderlying =
      underlyingActiveStage ??
      (stage == DemoTrackingStage.delayed
          ? DemoTrackingStage.inTransit
          : stage);
  final leg1Dep = DateTime.utc(2026, 12, 20, 4, 0);
  final leg1Arr = DateTime.utc(2026, 12, 20, 7, 0);
  final leg2Dep = DateTime.utc(2026, 12, 20, 7, 45);
  final leg2Arr = DateTime.utc(2026, 12, 20, 10, 0);

  final leg2Unlocked = switch (effectiveUnderlying) {
    DemoTrackingStage.leg2Boarding ||
    DemoTrackingStage.leg2Departed ||
    DemoTrackingStage.leg2InTransit ||
    DemoTrackingStage.approachingDestination ||
    DemoTrackingStage.completed => true,
    _ => false,
  };

  final leg1Stage = leg2Unlocked
      ? TrackingLegStage.completed
      : switch (effectiveUnderlying) {
          DemoTrackingStage.scheduled => TrackingLegStage.scheduled,
          DemoTrackingStage.boarding => TrackingLegStage.boarding,
          DemoTrackingStage.departed => TrackingLegStage.departed,
          DemoTrackingStage.inTransit => TrackingLegStage.inTransit,
          DemoTrackingStage.approachingNextStop =>
            TrackingLegStage.approachingNextStop,
          DemoTrackingStage.arrivedAtTransferPoint =>
            TrackingLegStage.arrivedAtTransferPoint,
          DemoTrackingStage.transferWaiting => TrackingLegStage.transferWaiting,
          _ => TrackingLegStage.completed,
        };

  final leg2Stage = !leg2Unlocked
      ? TrackingLegStage.scheduled
      : switch (effectiveUnderlying) {
          DemoTrackingStage.leg2Boarding => TrackingLegStage.boarding,
          DemoTrackingStage.leg2Departed => TrackingLegStage.departed,
          DemoTrackingStage.leg2InTransit => TrackingLegStage.inTransit,
          DemoTrackingStage.approachingDestination =>
            TrackingLegStage.approachingDestination,
          DemoTrackingStage.completed => TrackingLegStage.completed,
          _ => TrackingLegStage.scheduled,
        };

  final totalEffectiveDelay = leg1DelayMinutes + leg2DelayMinutes;
  final isCompleted = effectiveUnderlying == DemoTrackingStage.completed;

  return JourneyTrackingEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'JN-TRN-001',
    bookingType: BookingType.connecting,
    bookingStatus: BookingStatus.confirmed,
    ticketStatus: TicketStatus.issued,
    stage: stage,
    underlyingActiveStage: effectiveUnderlying,
    isReadOnly: isReadOnly,
    canAdvanceStage: !isReadOnly && !isCompleted,
    canSimulateDelay: !isReadOnly && !isCompleted,
    canResetTracking: !isReadOnly,
    activeLegOrder: leg2Unlocked ? 2 : 1,
    legs: <JourneyTrackingLegEntity>[
      JourneyTrackingLegEntity(
        legOrder: 1,
        operatorName: 'Demo Sundarban Express',
        busName: 'Rupsha Deluxe',
        busType: 'non_ac',
        originName: origin,
        destinationName: transferHub,
        boardingPoint: '$origin Counter',
        dropOffPoint: '$transferHub Hub',
        seatNumber: 'A1',
        boardingStatus: TicketLegBoardingStatus.pending,
        scheduledDepartureAtUtc: leg1Dep,
        scheduledArrivalAtUtc: leg1Arr,
        legStage: leg1Stage,
        isPausedOnDelay:
            stage == DemoTrackingStage.delayed && !leg2Unlocked,
        delayMinutes: leg1DelayMinutes,
        simulatedDepartureAtUtc: leg1Dep.add(
          Duration(minutes: leg1DelayMinutes),
        ),
        simulatedArrivalAtUtc: leg1Arr.add(
          Duration(minutes: leg1DelayMinutes),
        ),
        transferPoint: transferHub,
        bufferMinutes: 45,
      ),
      JourneyTrackingLegEntity(
        legOrder: 2,
        operatorName: 'Demo Sundarban Express',
        busName: 'Border Runner',
        busType: 'ac_business',
        originName: transferHub,
        destinationName: destination,
        boardingPoint: '$transferHub Hub',
        dropOffPoint: '$destination Terminal',
        seatNumber: 'B2',
        boardingStatus: TicketLegBoardingStatus.pending,
        scheduledDepartureAtUtc: leg2Dep,
        scheduledArrivalAtUtc: leg2Arr,
        legStage: leg2Stage,
        isPausedOnDelay:
            stage == DemoTrackingStage.delayed && leg2Unlocked,
        delayMinutes: leg2DelayMinutes,
        simulatedDepartureAtUtc: leg2Dep.add(
          Duration(minutes: totalEffectiveDelay),
        ),
        simulatedArrivalAtUtc: leg2Arr.add(
          Duration(minutes: totalEffectiveDelay),
        ),
        transferPoint: transferHub,
        bufferMinutes: 45,
      ),
    ],
    locationSnapshot: TrackingLocationSnapshot(
      currentSegmentStage: stage,
      currentStopName: leg2Unlocked ? transferHub : origin,
      currentPointName: leg2Unlocked ? '$transferHub Hub' : '$origin Counter',
      nextStopKind: isCompleted
          ? TrackingNextStopKind.none
          : (leg2Unlocked
                ? TrackingNextStopKind.finalDestination
                : TrackingNextStopKind.transferPoint),
      nextStopName: isCompleted
          ? null
          : (leg2Unlocked ? destination : transferHub),
      nextStopPointName: isCompleted
          ? null
          : (leg2Unlocked ? '$destination Terminal' : '$transferHub Hub'),
      progressRatio: effectiveUnderlying.progressRatioFor(
        BookingType.connecting,
      ),
    ),
    etaSummary: TrackingEtaSummary(
      availability: isCompleted
          ? TrackingEtaAvailability.completed
          : TrackingEtaAvailability.available,
      scheduledDepartureAtUtc: leg1Dep,
      scheduledArrivalAtUtc: leg2Arr,
      simulatedDepartureAtUtc: leg1Dep.add(
        Duration(minutes: leg1DelayMinutes),
      ),
      simulatedArrivalAtUtc: leg2Arr.add(
        Duration(minutes: totalEffectiveDelay),
      ),
      leg1DelayMinutes: leg1DelayMinutes,
      leg2DelayMinutes: leg2DelayMinutes,
      totalEffectiveDelayMinutes: totalEffectiveDelay,
      remainingTransferBufferMinutes: remainingTransferBufferMinutes,
      isTransferBufferImpacted: isTransferBufferImpacted,
    ),
    evaluatedAtUtc: DateTime.utc(2026, 12, 20, 6, 0),
  );
}

Widget _buildApp({
  required LocaleBloc localeBloc,
  required JourneyTrackingArgs args,
  ThemeMode themeMode = ThemeMode.light,
  Locale locale = const Locale('en'),
  Size designSize = const Size(390, 844),
}) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    builder: (context, child) {
      return BlocProvider<LocaleBloc>.value(
        value: localeBloc,
        child: MaterialApp(
          locale: locale,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: JourneyTrackingPage(args: args),
        ),
      );
    },
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeJourneyTrackingEvent());
    registerFallbackValue(_FakeLocaleEvent());
  });

  late _MockJourneyTrackingBloc trackingBloc;
  late _MockLocaleBloc localeBloc;

  setUp(() async {
    await getIt.reset();
    trackingBloc = _MockJourneyTrackingBloc();
    localeBloc = _MockLocaleBloc();

    getIt.registerFactory<JourneyTrackingBloc>(() => trackingBloc);

    when(() => localeBloc.state).thenReturn(
      const LocaleState(locale: Locale('en'), banglaNumeralsEnabled: false),
    );
    when(() => localeBloc.stream).thenAnswer(
      (_) => const Stream<LocaleState>.empty(),
    );
    when(() => localeBloc.close()).thenAnswer((_) async {});
    when(() => trackingBloc.add(any())).thenReturn(null);
    when(() => trackingBloc.close()).thenAnswer((_) async {});
  });

  tearDown(() async {
    await getIt.reset();
  });

  void stubTrackingState(JourneyTrackingState state) {
    when(() => trackingBloc.state).thenReturn(state);
    when(() => trackingBloc.stream).thenAnswer(
      (_) => Stream<JourneyTrackingState>.value(state),
    );
  }

  group('Direct Journey UI', () {
    testWidgets('renders loaded direct tracking without Transit-only widgets', (
      tester,
    ) async {
      final entity = _buildDirectTracking(
        stage: DemoTrackingStage.inTransit,
        delayMinutes: 15,
      );
      stubTrackingState(
        JourneyTrackingState(
          status: JourneyTrackingStatus.loaded,
          ticketNumber: entity.ticketNumber,
          tracking: entity,
        ),
      );

      await tester.pumpWidget(
        _buildApp(
          localeBloc: localeBloc,
          args: JourneyTrackingArgs(ticketNumber: entity.ticketNumber),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('journey_tracking_hero_card')), findsOneWidget);
      expect(find.text('Dhaka → Rajshahi'), findsOneWidget);
      expect(find.textContaining('TKT-DIR-001'), findsOneWidget);
      expect(find.textContaining('JN-DIR-001'), findsOneWidget);
      expect(find.textContaining('Demo Green Line'), findsWidgets);
      expect(find.byKey(const Key('journey_tracking_next_stop_tile')), findsOneWidget);
      expect(find.text('Rajshahi'), findsWidgets);
      expect(find.textContaining('+15 min'), findsWidgets);
      expect(find.byKey(const Key('journey_tracking_schematic_map')), findsOneWidget);
      expect(find.byKey(const Key('journey_tracking_eta_card')), findsOneWidget);
      expect(find.byKey(const Key('journey_tracking_timeline_card')), findsOneWidget);

      // No Transit-only sections shown for Direct journeys.
      expect(
        find.byKey(const Key('journey_tracking_transfer_hub_card')),
        findsNothing,
      );
      expect(find.byKey(const Key('journey_tracking_leg_2_card')), findsNothing);
      expect(
        find.byKey(const Key('journey_tracking_transfer_buffer_banner')),
        findsNothing,
      );

      verify(
        () => trackingBloc.add(
          const JourneyTrackingStarted(
            ticketNumber: 'TKT-DIR-001',
            languageCode: 'en',
          ),
        ),
      ).called(1);
    });

    testWidgets('renders all 6 Direct stage steps and completed state', (
      tester,
    ) async {
      final entity = _buildDirectTracking(stage: DemoTrackingStage.completed);
      stubTrackingState(
        JourneyTrackingState(
          status: JourneyTrackingStatus.loaded,
          ticketNumber: entity.ticketNumber,
          tracking: entity,
        ),
      );

      await tester.pumpWidget(
        _buildApp(
          localeBloc: localeBloc,
          args: JourneyTrackingArgs(ticketNumber: entity.ticketNumber),
        ),
      );
      await tester.pumpAndSettle();

      for (final stage in JourneyTrackingStateMachine.directSequence) {
        expect(
          find.byKey(Key('tracking_stage_step_${stage.storageKey}')),
          findsOneWidget,
        );
      }
      expect(find.text('Completed'), findsWidgets);
    });
  });

  group('Transit Journey UI', () {
    testWidgets(
      'displays two-leg timeline, dynamic Transfer Hub, Leg 2 gated note, and delay impact',
      (tester) async {
        final entity = _buildTransitTracking(
          stage: DemoTrackingStage.transferWaiting,
          leg1DelayMinutes: 15,
          remainingTransferBufferMinutes: 30,
          isTransferBufferImpacted: true,
          origin: 'Khulna',
          transferHub: 'Jashore',
          destination: 'Benapole',
        );
        stubTrackingState(
          JourneyTrackingState(
            status: JourneyTrackingStatus.loaded,
            ticketNumber: entity.ticketNumber,
            tracking: entity,
          ),
        );

        await tester.pumpWidget(
          _buildApp(
            localeBloc: localeBloc,
            args: JourneyTrackingArgs(ticketNumber: entity.ticketNumber),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Khulna → Benapole'), findsOneWidget);
        expect(find.byKey(const Key('journey_tracking_leg_1_card')), findsOneWidget);
        expect(find.byKey(const Key('journey_tracking_transfer_hub_card')), findsOneWidget);
        expect(find.byKey(const Key('journey_tracking_leg_2_card')), findsOneWidget);
        expect(find.byKey(const Key('journey_tracking_leg_2_locked_note')), findsOneWidget);
        expect(
          find.byKey(const Key('journey_tracking_transfer_buffer_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('Jashore'), findsWidgets);
        expect(find.textContaining('30 min'), findsWidgets);
      },
    );

    testWidgets('unlocks Leg 2 when Leg 1 completed and Leg 2 active', (
      tester,
    ) async {
      final entity = _buildTransitTracking(
        stage: DemoTrackingStage.leg2InTransit,
        origin: 'Dhaka',
        transferHub: 'Rangpur',
        destination: 'Bogura',
      );
      stubTrackingState(
        JourneyTrackingState(
          status: JourneyTrackingStatus.loaded,
          ticketNumber: entity.ticketNumber,
          tracking: entity,
        ),
      );

      await tester.pumpWidget(
        _buildApp(
          localeBloc: localeBloc,
          args: JourneyTrackingArgs(ticketNumber: entity.ticketNumber),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('journey_tracking_leg_2_card')), findsOneWidget);
      expect(
        find.byKey(const Key('journey_tracking_leg_2_locked_note')),
        findsNothing,
      );
    });
  });

  group('Permissions & States', () {
    testWidgets('authenticated owner sees active demo controls', (tester) async {
      final entity = _buildDirectTracking(isReadOnly: false);
      stubTrackingState(
        JourneyTrackingState(
          status: JourneyTrackingStatus.loaded,
          ticketNumber: entity.ticketNumber,
          tracking: entity,
        ),
      );

      await tester.pumpWidget(
        _buildApp(
          localeBloc: localeBloc,
          args: JourneyTrackingArgs(ticketNumber: entity.ticketNumber),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('journey_tracking_demo_controls_card')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('journey_tracking_advance_button')), findsOneWidget);
      expect(find.byKey(const Key('journey_tracking_delay_button')), findsOneWidget);
      expect(find.byKey(const Key('journey_tracking_reset_button')), findsOneWidget);
      expect(
        find.byKey(const Key('journey_tracking_guest_readonly_card')),
        findsNothing,
      );
    });

    testWidgets('guest sees read-only card and zero mutation controls', (
      tester,
    ) async {
      final entity = _buildDirectTracking(isReadOnly: true);
      stubTrackingState(
        JourneyTrackingState(
          status: JourneyTrackingStatus.loaded,
          ticketNumber: entity.ticketNumber,
          tracking: entity,
        ),
      );

      await tester.pumpWidget(
        _buildApp(
          localeBloc: localeBloc,
          args: JourneyTrackingArgs(
            ticketNumber: entity.ticketNumber,
            guestMobile: '+8801712345678',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('journey_tracking_guest_readonly_card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('journey_tracking_demo_controls_card')),
        findsNothing,
      );
      expect(find.byKey(const Key('journey_tracking_advance_button')), findsNothing);
      expect(find.byKey(const Key('journey_tracking_delay_button')), findsNothing);
      expect(find.byKey(const Key('journey_tracking_reset_button')), findsNothing);
    });

    testWidgets('unauthorized state hides all tracking data', (
      tester,
    ) async {
      stubTrackingState(
        const JourneyTrackingState(
          status: JourneyTrackingStatus.unauthorized,
          ticketNumber: 'TKT-SECRET-99',
          ineligibilityReason: TrackingIneligibilityReason.unauthorizedAccess,
        ),
      );

      await tester.pumpWidget(
        _buildApp(
          localeBloc: localeBloc,
          args: const JourneyTrackingArgs(ticketNumber: 'TKT-SECRET-99'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('journey_tracking_unauthorized_view')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('journey_tracking_hero_card')), findsNothing);
      expect(find.textContaining('Dhaka'), findsNothing);
    });

    testWidgets('unavailable state hides all tracking data', (tester) async {
      stubTrackingState(
        const JourneyTrackingState(
          status: JourneyTrackingStatus.unavailable,
          ticketNumber: 'TKT-CXL-01',
          ineligibilityReason: TrackingIneligibilityReason.ticketCancelled,
        ),
      );

      await tester.pumpWidget(
        _buildApp(
          localeBloc: localeBloc,
          args: const JourneyTrackingArgs(ticketNumber: 'TKT-CXL-01'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('journey_tracking_unavailable_view')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('journey_tracking_hero_card')), findsNothing);
    });

    testWidgets('error view dispatches refresh on retry tap', (tester) async {
      stubTrackingState(
        const JourneyTrackingState(
          status: JourneyTrackingStatus.error,
          ticketNumber: 'TKT-ERR-01',
          failureType: FailureType.database,
        ),
      );

      await tester.pumpWidget(
        _buildApp(
          localeBloc: localeBloc,
          args: const JourneyTrackingArgs(ticketNumber: 'TKT-ERR-01'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('journey_tracking_error_view')), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();

      verify(
        () => trackingBloc.add(
          const JourneyTrackingRefreshRequested(
            ticketNumber: 'TKT-ERR-01',
            languageCode: 'en',
          ),
        ),
      ).called(1);
    });
  });

  group('Demo Controls & Feedback', () {
    testWidgets(
      'dispatches advance, delay, confirmation-gated reset, prevents double tap during mutation, and shows SnackBar feedback',
      (tester) async {
        final entity = _buildDirectTracking(
          stage: DemoTrackingStage.departed,
          delayMinutes: 15,
        );
        final controller =
            StreamController<JourneyTrackingState>.broadcast(sync: true);
        addTearDown(controller.close);

        var currentState = JourneyTrackingState(
          status: JourneyTrackingStatus.loaded,
          ticketNumber: entity.ticketNumber,
          tracking: entity,
        );
        when(() => trackingBloc.state).thenAnswer((_) => currentState);
        when(() => trackingBloc.stream).thenAnswer((_) => controller.stream);

        await tester.pumpWidget(
          _buildApp(
            localeBloc: localeBloc,
            args: JourneyTrackingArgs(ticketNumber: entity.ticketNumber),
          ),
        );
        await tester.pumpAndSettle();

        // Advance Stage dispatch
        final advanceBtn = find.byKey(const Key('journey_tracking_advance_button'));
        await tester.ensureVisible(advanceBtn);
        await tester.tap(advanceBtn);
        await tester.pump();

        verify(
          () => trackingBloc.add(
            const JourneyTrackingAdvanceStageRequested(
              ticketNumber: 'TKT-DIR-001',
              expectedStage: DemoTrackingStage.departed,
              languageCode: 'en',
            ),
          ),
        ).called(1);

        // Simulate +15 min Delay dispatch
        final delayBtn = find.byKey(const Key('journey_tracking_delay_button'));
        await tester.ensureVisible(delayBtn);
        await tester.tap(delayBtn);
        await tester.pump();

        verify(
          () => trackingBloc.add(
            const JourneyTrackingDelaySimulated(
              ticketNumber: 'TKT-DIR-001',
              expectedStage: DemoTrackingStage.departed,
              expectedTotalDelayMinutes: 15,
              languageCode: 'en',
            ),
          ),
        ).called(1);

        // Reset Confirmation Dialog: Cancel first
        final resetBtn = find.byKey(const Key('journey_tracking_reset_button'));
        await tester.ensureVisible(resetBtn);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();

        expect(find.byType(Dialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        verifyNever(
          () => trackingBloc.add(any(that: isA<JourneyTrackingResetRequested>())),
        );

        // Reset Confirmation Dialog: Confirm
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();
        final confirmBtn = find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Reset Demo Tracking'),
        );
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();

        verify(
          () => trackingBloc.add(
            const JourneyTrackingResetRequested(
              ticketNumber: 'TKT-DIR-001',
              languageCode: 'en',
            ),
          ),
        ).called(1);

        // While mutating: content remains visible & buttons ignore duplicate taps
        currentState = JourneyTrackingState(
          status: JourneyTrackingStatus.mutating,
          ticketNumber: entity.ticketNumber,
          tracking: entity,
          activeMutation: JourneyTrackingMutationType.advanceStage,
        );
        controller.add(currentState);
        await tester.pump();
        await tester.pump();

        expect(find.byKey(const Key('journey_tracking_hero_card')), findsOneWidget);
        expect(
          find.byKey(const Key('journey_tracking_inline_progress')),
          findsOneWidget,
        );
        await tester.tap(advanceBtn);
        await tester.pump();
        verifyNever(
          () => trackingBloc.add(
            any(that: isA<JourneyTrackingAdvanceStageRequested>()),
          ),
        );

        // Mutation success triggers SnackBar
        currentState = JourneyTrackingState(
          status: JourneyTrackingStatus.mutationSuccess,
          ticketNumber: entity.ticketNumber,
          tracking: _buildDirectTracking(stage: DemoTrackingStage.inTransit),
          activeMutation: JourneyTrackingMutationType.advanceStage,
        );
        controller.add(currentState);
        await tester.pump();
        await tester.pump();

        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('Demo tracking stage advanced.'), findsOneWidget);

        // Post-mutation error preserves loaded tracking and shows error SnackBar
        currentState = JourneyTrackingState(
          status: JourneyTrackingStatus.error,
          ticketNumber: entity.ticketNumber,
          tracking: _buildDirectTracking(stage: DemoTrackingStage.inTransit),
          failureType: FailureType.conflict,
          failureCode: 'stale_tracking_stage',
        );
        controller.add(currentState);
        await tester.pump();
        await tester.pump();

        expect(find.byKey(const Key('journey_tracking_hero_card')), findsOneWidget);
        expect(find.byKey(const Key('journey_tracking_error_view')), findsNothing);
        expect(find.byType(SnackBar), findsOneWidget);
        expect(
          find.text(
            'Tracking state changed. Refreshed with the latest schedule progress.',
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('Responsive, Themes, Localization & Schematic Semantics', () {
    for (final testCase in <({String name, Size size, ThemeMode theme, Locale locale})>[
      (
        name: 'narrow phone light en',
        size: const Size(320, 640),
        theme: ThemeMode.light,
        locale: const Locale('en'),
      ),
      (
        name: 'tablet dark bn',
        size: const Size(800, 1280),
        theme: ThemeMode.dark,
        locale: const Locale('bn'),
      ),
      (
        name: 'landscape phone light bn',
        size: const Size(640, 360),
        theme: ThemeMode.light,
        locale: const Locale('bn'),
      ),
    ]) {
      testWidgets(
        'renders cleanly without overflow and exposes schematic semantics (${testCase.name})',
        (tester) async {
          await tester.binding.setSurfaceSize(testCase.size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          when(() => localeBloc.state).thenReturn(
            LocaleState(locale: testCase.locale, banglaNumeralsEnabled: false),
          );
          final entity = _buildTransitTracking(
            stage: DemoTrackingStage.arrivedAtTransferPoint,
            origin: 'Dhaka',
            transferHub: 'Rangpur',
            destination: 'Bogura',
          );
          stubTrackingState(
            JourneyTrackingState(
              status: JourneyTrackingStatus.loaded,
              ticketNumber: entity.ticketNumber,
              languageCode: testCase.locale.languageCode,
              tracking: entity,
            ),
          );

          await tester.pumpWidget(
            _buildApp(
              localeBloc: localeBloc,
              args: JourneyTrackingArgs(ticketNumber: entity.ticketNumber),
              themeMode: testCase.theme,
              locale: testCase.locale,
              designSize: testCase.size,
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(const Key('journey_tracking_schematic_map')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('schematic_origin_label')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('schematic_transfer_hub_label')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('schematic_destination_label')),
            findsOneWidget,
          );
          expect(find.bySemanticsLabel(RegExp('Dhaka')), findsWidgets);
          expect(find.bySemanticsLabel(RegExp('Rangpur')), findsWidgets);
          expect(find.bySemanticsLabel(RegExp('Bogura')), findsWidgets);
        },
      );
    }
  });
}
