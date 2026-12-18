import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_eta_calculator.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_state_machine.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

void main() {
  final nowUtcMs = DateTime.utc(2026, 12, 17, 7, 0).millisecondsSinceEpoch;
  final leg1DepMs = DateTime.utc(2026, 12, 18, 1, 0).millisecondsSinceEpoch;
  final leg1ArrMs = DateTime.utc(2026, 12, 18, 7, 0).millisecondsSinceEpoch;
  final leg2DepMs = DateTime.utc(2026, 12, 18, 8, 0).millisecondsSinceEpoch;
  final leg2ArrMs = DateTime.utc(2026, 12, 18, 10, 30).millisecondsSinceEpoch;

  JourneyTrackingTicketSnapshot buildDirectSnapshot({
    String stage = 'scheduled',
    int delayMinutes = 0,
    int? arrivalAtUtcMs,
  }) {
    return JourneyTrackingTicketSnapshot(
      ticketNumber: 'TKT-DIRECT-1',
      bookingNumber: 'JN-DIRECT-1',
      ticketStatus: TicketStatus.issued,
      bookingStatus: BookingStatus.confirmed,
      bookingType: BookingType.direct,
      ticketOwnerUserId: 'user_rahim',
      bookingUserId: 'user_rahim',
      ticketHolderMobileCanonical: '01711000001',
      isTransferredReplacementTicket: false,
      legs: <JourneyTrackingLegInput>[
        JourneyTrackingLegInput(
          legOrder: 1,
          operatorId: 'op_demo_jatranova',
          operatorName: 'JatraNova Demo Coach',
          busName: 'Demo Express AC',
          busType: 'ac_business',
          originName: 'Dhaka',
          destinationName: 'Rajshahi',
          boardingPoint: 'Gabtoli Demo Counter',
          dropOffPoint: 'Rajshahi Shiroil Demo Stand',
          seatNumber: 'B1',
          boardingStatus: TicketLegBoardingStatus.pending,
          departureAtUtcMs: leg1DepMs,
          arrivalAtUtcMs: arrivalAtUtcMs ?? leg1ArrMs,
          demoTrackingStageRaw: stage,
          demoDelayMinutes: delayMinutes,
        ),
      ],
    );
  }

  JourneyTrackingTicketSnapshot buildTransitSnapshot({
    String leg1Stage = 'scheduled',
    int leg1Delay = 0,
    String leg2Stage = 'scheduled',
    int leg2Delay = 0,
  }) {
    return JourneyTrackingTicketSnapshot(
      ticketNumber: 'TKT-TRANSIT-1',
      bookingNumber: 'JN-TRANSIT-1',
      ticketStatus: TicketStatus.issued,
      bookingStatus: BookingStatus.confirmed,
      bookingType: BookingType.connecting,
      ticketOwnerUserId: 'user_rahim',
      bookingUserId: 'user_rahim',
      ticketHolderMobileCanonical: '01711000001',
      isTransferredReplacementTicket: false,
      legs: <JourneyTrackingLegInput>[
        JourneyTrackingLegInput(
          legOrder: 1,
          operatorId: 'op_demo_jatranova',
          operatorName: 'JatraNova Demo Coach',
          busName: 'Demo Northbound Leg 1',
          busType: 'ac_business',
          originName: 'Dhaka',
          destinationName: 'Rangpur',
          boardingPoint: 'Kallyanpur Demo Counter',
          dropOffPoint: 'Rangpur Demo Hub Terminal',
          seatNumber: 'B1',
          boardingStatus: TicketLegBoardingStatus.pending,
          departureAtUtcMs: leg1DepMs,
          arrivalAtUtcMs: leg1ArrMs,
          demoTrackingStageRaw: leg1Stage,
          demoDelayMinutes: leg1Delay,
          transferPoint: 'Rangpur',
          bufferMinutes: 60,
        ),
        JourneyTrackingLegInput(
          legOrder: 2,
          operatorId: 'op_demo_jatranova',
          operatorName: 'JatraNova Demo Coach',
          busName: 'Demo Hub Shuttle Leg 2',
          busType: 'ac_business',
          originName: 'Rangpur',
          destinationName: 'Bogura',
          boardingPoint: 'Rangpur Demo Hub Terminal (Bay 2)',
          dropOffPoint: 'Satmatha Demo Stand',
          seatNumber: 'C1',
          boardingStatus: TicketLegBoardingStatus.pending,
          departureAtUtcMs: leg2DepMs,
          arrivalAtUtcMs: leg2ArrMs,
          demoTrackingStageRaw: leg2Stage,
          demoDelayMinutes: leg2Delay,
          transferPoint: 'Rangpur',
          bufferMinutes: 60,
        ),
      ],
    );
  }

  group('Direct State Machine', () {
    test('walks full Direct sequence without Transit-only stages', () {
      var snap = buildDirectSnapshot();
      final visited = <DemoTrackingStage>[];

      var entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: snap,
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );
      visited.add(entity.stage);

      while (entity.canAdvanceStage) {
        final res = JourneyTrackingStateMachine.advance(current: entity);
        expect(res.isRight(), isTrue);
        final outcome = res.getOrElse(() => throw StateError('expected right'));
        snap = buildDirectSnapshot(
          stage: outcome.leg1EncodedStage,
          delayMinutes: outcome.leg1DelayMinutes,
        );
        entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: snap,
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        );
        visited.add(entity.stage);
      }

      expect(visited, <DemoTrackingStage>[
        DemoTrackingStage.scheduled,
        DemoTrackingStage.boarding,
        DemoTrackingStage.departed,
        DemoTrackingStage.inTransit,
        DemoTrackingStage.approachingDestination,
        DemoTrackingStage.completed,
      ]);
      expect(entity.locationSnapshot.nextStopKind, TrackingNextStopKind.none);
      expect(entity.locationSnapshot.progressRatio, 1.0);
      expect(entity.etaSummary.availability, TrackingEtaAvailability.completed);
    });

    test('rejects Transit-only stages on Direct journeys', () {
      for (final badStage in <String>[
        'approaching_next_stop',
        'arrived_at_transfer_point',
        'transfer_waiting',
      ]) {
        final entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: buildDirectSnapshot(stage: badStage),
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        );
        expect(entity.stage, DemoTrackingStage.unavailable);
        expect(entity.canAdvanceStage, isFalse);
      }
    });
  });

  group('Transit Two-Leg State Machine', () {
    test('walks full two-leg Transit sequence with transfer hub gating', () {
      var snap = buildTransitSnapshot();
      final visited = <DemoTrackingStage>[];

      var entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: snap,
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );
      visited.add(entity.stage);

      while (entity.canAdvanceStage) {
        final outcome = JourneyTrackingStateMachine.advance(
          current: entity,
        ).getOrElse(() => throw StateError('expected right'));
        snap = buildTransitSnapshot(
          leg1Stage: outcome.leg1EncodedStage,
          leg1Delay: outcome.leg1DelayMinutes,
          leg2Stage: outcome.leg2EncodedStage!,
          leg2Delay: outcome.leg2DelayMinutes!,
        );
        entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: snap,
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        );
        visited.add(entity.stage);

        if (entity.stage == DemoTrackingStage.arrivedAtTransferPoint ||
            entity.stage == DemoTrackingStage.transferWaiting) {
          expect(
            entity.locationSnapshot.nextStopKind,
            TrackingNextStopKind.leg2BoardingPoint,
          );
          expect(
            entity.locationSnapshot.nextStopPointName,
            'Rangpur Demo Hub Terminal (Bay 2)',
          );
          expect(entity.legs[1].legStage, TrackingLegStage.scheduled);
        }
      }

      expect(visited, <DemoTrackingStage>[
        DemoTrackingStage.scheduled,
        DemoTrackingStage.boarding,
        DemoTrackingStage.departed,
        DemoTrackingStage.inTransit,
        DemoTrackingStage.approachingNextStop,
        DemoTrackingStage.arrivedAtTransferPoint,
        DemoTrackingStage.transferWaiting,
        DemoTrackingStage.leg2Boarding,
        DemoTrackingStage.leg2Departed,
        DemoTrackingStage.leg2InTransit,
        DemoTrackingStage.approachingDestination,
        DemoTrackingStage.completed,
      ]);
      expect(entity.legs[0].isCompleted, isTrue);
      expect(entity.legs[1].isCompleted, isTrue);
    });

    test('fails closed to unavailable if Leg 2 advances before Leg 1 completes', () {
      final entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: buildTransitSnapshot(
          leg1Stage: 'in_transit',
          leg2Stage: 'boarding',
        ),
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );
      expect(entity.stage, DemoTrackingStage.unavailable);
      expect(entity.canAdvanceStage, isFalse);
    });
  });

  group('Delay, Terminal Protection, Duplicate Handling, ETA & Reset', () {
    test('simulates +15m delay deterministically and recovers forward', () {
      final entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: buildDirectSnapshot(stage: 'in_transit', delayMinutes: 0),
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );

      final delayedOutcome = JourneyTrackingStateMachine.simulateDelay(
        current: entity,
      ).getOrElse(() => throw StateError('expected right'));
      expect(delayedOutcome.nextOverallStage, DemoTrackingStage.delayed);
      expect(delayedOutcome.leg1DelayMinutes, 15);
      expect(delayedOutcome.leg1EncodedStage, 'delayed|in_transit');

      final delayedEntity = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: buildDirectSnapshot(
          stage: delayedOutcome.leg1EncodedStage,
          delayMinutes: delayedOutcome.leg1DelayMinutes,
        ),
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );
      expect(delayedEntity.stage, DemoTrackingStage.delayed);
      expect(delayedEntity.isDelayed, isTrue);
      expect(
        delayedEntity.etaSummary.simulatedArrivalAtUtc,
        DateTime.fromMillisecondsSinceEpoch(leg1ArrMs, isUtc: true)
            .add(const Duration(minutes: 15)),
      );

      // Recovering forward moves past inTransit -> approachingDestination while preserving +15m ETA shift.
      final recovered = JourneyTrackingStateMachine.advance(
        current: delayedEntity,
      ).getOrElse(() => throw StateError('expected right'));
      expect(
        recovered.nextOverallStage,
        DemoTrackingStage.approachingDestination,
      );
      expect(recovered.leg1DelayMinutes, 15);
      expect(recovered.leg1EncodedStage, 'approaching_destination');
    });

    test(
      'Transit Leg 1 excessive delay reduces transfer buffer and pushes Leg 2 ETA',
      () {
        final entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: buildTransitSnapshot(leg1Stage: 'in_transit', leg1Delay: 75),
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        );

        expect(entity.etaSummary.remainingTransferBufferMinutes, 0);
        expect(entity.etaSummary.isTransferBufferImpacted, isTrue);
        expect(entity.etaSummary.totalEffectiveDelayMinutes, 15);
        expect(
          entity.etaSummary.simulatedArrivalAtUtc,
          DateTime.fromMillisecondsSinceEpoch(leg2ArrMs, isUtc: true)
              .add(const Duration(minutes: 15)),
        );
      },
    );

    test('protects terminal stages and rejects stale/duplicate transitions', () {
      final completed = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: buildDirectSnapshot(stage: 'completed'),
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );
      final advCompleted = JourneyTrackingStateMachine.advance(
        current: completed,
      );
      expect(
        advCompleted,
        const Left<Failure, JourneyTrackingTransitionOutcome>(
          Failure(type: FailureType.notEligible, code: 'tracking_terminal_state'),
        ),
      );

      final delayCompleted = JourneyTrackingStateMachine.simulateDelay(
        current: completed,
      );
      expect(
        delayCompleted,
        const Left<Failure, JourneyTrackingTransitionOutcome>(
          Failure(type: FailureType.notEligible, code: 'tracking_terminal_state'),
        ),
      );

      final staleCheck = JourneyTrackingStateMachine.advance(
        current: JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: buildDirectSnapshot(stage: 'departed'),
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        ),
        expectedStage: DemoTrackingStage.boarding,
      );
      expect(
        staleCheck,
        const Left<Failure, JourneyTrackingTransitionOutcome>(
          Failure(type: FailureType.conflict, code: 'stale_tracking_stage'),
        ),
      );
    });

    test('marks ETA unavailable when source schedule timestamps are invalid', () {
      final entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: buildDirectSnapshot(arrivalAtUtcMs: leg1DepMs),
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );

      expect(entity.stage, DemoTrackingStage.unavailable);
      expect(
        entity.etaSummary.availability,
        TrackingEtaAvailability.unavailable,
      );
      expect(entity.etaSummary.simulatedArrivalAtUtc, isNull);
    });

    test('reset restores scheduled + 0 delay and is idempotent when clean', () {
      final dirty = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: buildTransitSnapshot(
          leg1Stage: 'completed',
          leg1Delay: 15,
          leg2Stage: 'delayed|in_transit',
          leg2Delay: 30,
        ),
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );

      final resetOutcome = JourneyTrackingStateMachine.reset(
        current: dirty,
      ).getOrElse(() => throw StateError('expected right'));
      expect(resetOutcome.wasChanged, isTrue);
      expect(resetOutcome.nextOverallStage, DemoTrackingStage.scheduled);
      expect(resetOutcome.leg1EncodedStage, 'scheduled');
      expect(resetOutcome.leg1DelayMinutes, 0);
      expect(resetOutcome.leg2EncodedStage, 'scheduled');
      expect(resetOutcome.leg2DelayMinutes, 0);

      final clean = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: buildTransitSnapshot(),
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );
      final noopReset = JourneyTrackingStateMachine.reset(
        current: clean,
      ).getOrElse(() => throw StateError('expected right'));
      expect(noopReset.wasChanged, isFalse);
    });

    test(
      'transferWaiting +15m delay keeps Leg 2 scheduled, reflects in ETA, and does not double count on leg2Boarding',
      () {
        final atHub = JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: buildTransitSnapshot(
            leg1Stage: 'transfer_waiting',
            leg1Delay: 0,
            leg2Stage: 'scheduled',
            leg2Delay: 0,
          ),
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        );
        expect(atHub.stage, DemoTrackingStage.transferWaiting);
        expect(atHub.legs[1].legStage, TrackingLegStage.scheduled);

        final delayOutcome = JourneyTrackingStateMachine.simulateDelay(
          current: atHub,
          expectedStage: DemoTrackingStage.transferWaiting,
          expectedTotalDelayMinutes: 0,
        ).getOrElse(() => throw StateError('expected right'));

        expect(delayOutcome.nextOverallStage, DemoTrackingStage.delayed);
        expect(delayOutcome.leg1EncodedStage, 'delayed|transfer_waiting');
        expect(delayOutcome.leg1DelayMinutes, 0);
        expect(delayOutcome.leg2EncodedStage, 'scheduled');
        expect(delayOutcome.leg2DelayMinutes, 15);

        final delayedHubEntity =
            JourneyTrackingEtaCalculator.buildTrackingEntity(
              snapshot: buildTransitSnapshot(
                leg1Stage: delayOutcome.leg1EncodedStage,
                leg1Delay: delayOutcome.leg1DelayMinutes,
                leg2Stage: delayOutcome.leg2EncodedStage!,
                leg2Delay: delayOutcome.leg2DelayMinutes!,
              ),
              isReadOnly: false,
              nowUtcMs: nowUtcMs,
            );

        expect(delayedHubEntity.stage, DemoTrackingStage.delayed);
        expect(delayedHubEntity.isUnavailable, isFalse);
        expect(
          delayedHubEntity.underlyingActiveStage,
          DemoTrackingStage.transferWaiting,
        );
        expect(delayedHubEntity.legs[1].legStage, TrackingLegStage.scheduled);
        expect(delayedHubEntity.legs[1].isPausedOnDelay, isFalse);
        expect(delayedHubEntity.legs[1].delayMinutes, 15);
        expect(delayedHubEntity.etaSummary.totalEffectiveDelayMinutes, 15);
        expect(delayedHubEntity.etaSummary.remainingTransferBufferMinutes, 75);
        expect(
          delayedHubEntity.legs[1].simulatedDepartureAtUtc,
          DateTime.fromMillisecondsSinceEpoch(
            leg2DepMs,
            isUtc: true,
          ).add(const Duration(minutes: 15)),
        );
        expect(
          delayedHubEntity.etaSummary.simulatedArrivalAtUtc,
          DateTime.fromMillisecondsSinceEpoch(
            leg2ArrMs,
            isUtc: true,
          ).add(const Duration(minutes: 15)),
        );

        // Transitioning to Leg 2 Boarding preserves 15m without double counting.
        final leg2BoardOutcome = JourneyTrackingStateMachine.advance(
          current: delayedHubEntity,
        ).getOrElse(() => throw StateError('expected right'));
        expect(leg2BoardOutcome.nextOverallStage, DemoTrackingStage.leg2Boarding);
        expect(leg2BoardOutcome.leg1EncodedStage, 'completed');
        expect(leg2BoardOutcome.leg2EncodedStage, 'boarding');
        expect(leg2BoardOutcome.leg2DelayMinutes, 15);

        final leg2BoardEntity =
            JourneyTrackingEtaCalculator.buildTrackingEntity(
              snapshot: buildTransitSnapshot(
                leg1Stage: leg2BoardOutcome.leg1EncodedStage,
                leg1Delay: leg2BoardOutcome.leg1DelayMinutes,
                leg2Stage: leg2BoardOutcome.leg2EncodedStage!,
                leg2Delay: leg2BoardOutcome.leg2DelayMinutes!,
              ),
              isReadOnly: false,
              nowUtcMs: nowUtcMs,
            );
        expect(leg2BoardEntity.stage, DemoTrackingStage.leg2Boarding);
        expect(leg2BoardEntity.legs[1].legStage, TrackingLegStage.boarding);
        expect(leg2BoardEntity.etaSummary.totalEffectiveDelayMinutes, 15);
        expect(
          leg2BoardEntity.etaSummary.simulatedArrivalAtUtc,
          DateTime.fromMillisecondsSinceEpoch(
            leg2ArrMs,
            isUtc: true,
          ).add(const Duration(minutes: 15)),
        );
      },
    );

    test(
      'transferWaiting delay adds deterministically after absorbed or overflowing Leg 1 delays and resets cleanly',
      () {
        // Case A: Leg 1 absorbed 15m inside 60m buffer -> transferWaiting +15m sets onward delay 0 -> 15.
        final absorbedHub = JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: buildTransitSnapshot(
            leg1Stage: 'transfer_waiting',
            leg1Delay: 15,
          ),
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        );
        expect(absorbedHub.etaSummary.totalEffectiveDelayMinutes, 0);
        expect(absorbedHub.etaSummary.remainingTransferBufferMinutes, 45);

        final delayAfterAbsorbed = JourneyTrackingStateMachine.simulateDelay(
          current: absorbedHub,
          expectedStage: DemoTrackingStage.transferWaiting,
          expectedTotalDelayMinutes: 0,
        ).getOrElse(() => throw StateError('expected right'));
        expect(delayAfterAbsorbed.leg2EncodedStage, 'scheduled');
        expect(delayAfterAbsorbed.leg2DelayMinutes, 15);

        // Case B: Leg 1 overflowed 75m (15m past Leg 2 dep) -> transferWaiting +15m yields 30m total.
        final overflowHub = JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: buildTransitSnapshot(
            leg1Stage: 'transfer_waiting',
            leg1Delay: 75,
          ),
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        );
        expect(overflowHub.etaSummary.totalEffectiveDelayMinutes, 15);

        final delayAfterOverflow = JourneyTrackingStateMachine.simulateDelay(
          current: overflowHub,
        ).getOrElse(() => throw StateError('expected right'));
        final overflowDelayedEntity =
            JourneyTrackingEtaCalculator.buildTrackingEntity(
              snapshot: buildTransitSnapshot(
                leg1Stage: delayAfterOverflow.leg1EncodedStage,
                leg1Delay: delayAfterOverflow.leg1DelayMinutes,
                leg2Stage: delayAfterOverflow.leg2EncodedStage!,
                leg2Delay: delayAfterOverflow.leg2DelayMinutes!,
              ),
              isReadOnly: false,
              nowUtcMs: nowUtcMs,
            );
        expect(overflowDelayedEntity.etaSummary.totalEffectiveDelayMinutes, 30);
        expect(
          overflowDelayedEntity.etaSummary.remainingTransferBufferMinutes,
          15,
        );

        // Reset restores clean initial state.
        final resetOutcome = JourneyTrackingStateMachine.reset(
          current: overflowDelayedEntity,
        ).getOrElse(() => throw StateError('expected right'));
        expect(resetOutcome.wasChanged, isTrue);
        expect(resetOutcome.leg1EncodedStage, 'scheduled');
        expect(resetOutcome.leg1DelayMinutes, 0);
        expect(resetOutcome.leg2EncodedStage, 'scheduled');
        expect(resetOutcome.leg2DelayMinutes, 0);
      },
    );

    test(
      'handles multiple +15m delays, Leg 1/Leg 2 travel delays, and 720-minute cap safely',
      () {
        // Leg 1 active travel delay + multiple steps.
        var entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: buildTransitSnapshot(leg1Stage: 'departed', leg1Delay: 0),
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        );
        for (var step = 1; step <= 3; step++) {
          final outcome = JourneyTrackingStateMachine.simulateDelay(
            current: entity,
          ).getOrElse(() => throw StateError('expected right'));
          expect(outcome.leg1DelayMinutes, step * 15);
          expect(outcome.leg2EncodedStage, 'scheduled');
          entity = JourneyTrackingEtaCalculator.buildTrackingEntity(
            snapshot: buildTransitSnapshot(
              leg1Stage: outcome.leg1EncodedStage,
              leg1Delay: outcome.leg1DelayMinutes,
              leg2Stage: outcome.leg2EncodedStage!,
              leg2Delay: outcome.leg2DelayMinutes!,
            ),
            isReadOnly: false,
            nowUtcMs: nowUtcMs,
          );
        }
        expect(entity.stage, DemoTrackingStage.delayed);
        expect(entity.etaSummary.totalEffectiveDelayMinutes, 45);
        final recoverLeg1 = JourneyTrackingStateMachine.advance(
          current: entity,
        ).getOrElse(() => throw StateError('expected right'));
        expect(recoverLeg1.nextOverallStage, DemoTrackingStage.inTransit);
        expect(recoverLeg1.leg1DelayMinutes, 45);

        // Leg 2 travel delay + recovery.
        final leg2Active = JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: buildTransitSnapshot(
            leg1Stage: 'completed',
            leg1Delay: 0,
            leg2Stage: 'in_transit',
            leg2Delay: 15,
          ),
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        );
        final leg2Delayed = JourneyTrackingStateMachine.simulateDelay(
          current: leg2Active,
        ).getOrElse(() => throw StateError('expected right'));
        expect(leg2Delayed.leg2EncodedStage, 'delayed|in_transit');
        expect(leg2Delayed.leg2DelayMinutes, 30);

        // Cap at 720 minutes.
        final atCapAlreadyDelayed =
            JourneyTrackingEtaCalculator.buildTrackingEntity(
              snapshot: buildDirectSnapshot(
                stage: 'delayed|in_transit',
                delayMinutes: 720,
              ),
              isReadOnly: false,
              nowUtcMs: nowUtcMs,
            );
        final capOutcome = JourneyTrackingStateMachine.simulateDelay(
          current: atCapAlreadyDelayed,
        ).getOrElse(() => throw StateError('expected right'));
        expect(capOutcome.leg1DelayMinutes, 720);
        expect(capOutcome.wasChanged, isFalse);
      },
    );

    test('fails closed to unavailable on invalid persisted delayed-stage combinations', () {
      final invalidDirect = JourneyTrackingEtaCalculator.buildTrackingEntity(
        snapshot: buildDirectSnapshot(stage: 'delayed|completed'),
        isReadOnly: false,
        nowUtcMs: nowUtcMs,
      );
      expect(invalidDirect.stage, DemoTrackingStage.unavailable);

      final invalidTransitCases = <JourneyTrackingTicketSnapshot>[
        buildTransitSnapshot(leg1Stage: 'delayed|completed', leg2Stage: 'scheduled'),
        buildTransitSnapshot(leg1Stage: 'in_transit', leg2Stage: 'scheduled', leg2Delay: 15),
        buildTransitSnapshot(leg1Stage: 'completed', leg2Stage: 'scheduled'),
        buildTransitSnapshot(leg1Stage: 'completed', leg2Stage: 'delayed|scheduled'),
        buildTransitSnapshot(leg1Stage: 'in_transit', leg2Stage: 'delayed|boarding'),
        buildTransitSnapshot(leg1Stage: 'delayed|in_transit', leg2Stage: 'completed'),
      ];

      for (final badSnapshot in invalidTransitCases) {
        final resolved = JourneyTrackingEtaCalculator.buildTrackingEntity(
          snapshot: badSnapshot,
          isReadOnly: false,
          nowUtcMs: nowUtcMs,
        );
        expect(resolved.stage, DemoTrackingStage.unavailable);
        expect(resolved.canAdvanceStage, isFalse);
        expect(resolved.canSimulateDelay, isFalse);
      }
    });
  });
}
