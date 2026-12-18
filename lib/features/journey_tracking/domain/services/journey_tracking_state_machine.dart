import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

/// Resolved snapshot of a booking's tracking stages decoded from `booking_legs`.
class ResolvedBookingTrackingState {
  const ResolvedBookingTrackingState({
    required this.overallStage,
    required this.underlyingActiveStage,
    required this.activeLegOrder,
    required this.leg1Stage,
    required this.leg1PausedOnDelay,
    required this.leg1DelayMinutes,
    this.leg2Stage,
    this.leg2PausedOnDelay = false,
    this.leg2DelayMinutes = 0,
    required this.isValid,
  });

  const ResolvedBookingTrackingState.unavailable()
    : overallStage = DemoTrackingStage.unavailable,
      underlyingActiveStage = DemoTrackingStage.unavailable,
      activeLegOrder = null,
      leg1Stage = TrackingLegStage.scheduled,
      leg1PausedOnDelay = false,
      leg1DelayMinutes = 0,
      leg2Stage = null,
      leg2PausedOnDelay = false,
      leg2DelayMinutes = 0,
      isValid = false;

  final DemoTrackingStage overallStage;
  final DemoTrackingStage underlyingActiveStage;
  final int? activeLegOrder;
  final TrackingLegStage leg1Stage;
  final bool leg1PausedOnDelay;
  final int leg1DelayMinutes;
  final TrackingLegStage? leg2Stage;
  final bool leg2PausedOnDelay;
  final int leg2DelayMinutes;
  final bool isValid;
}

/// Deterministic state machine governing Direct and two-leg Transit demo
/// tracking progression, +15m delay simulation, forward recovery from `delayed`,
/// duplicate/stale rejection, and reset semantics.
abstract final class JourneyTrackingStateMachine {
  static const int demoDelayStepMinutes = 15;
  static const int maxDemoDelayMinutes = 720;

  static const List<DemoTrackingStage> directSequence = <DemoTrackingStage>[
    DemoTrackingStage.scheduled,
    DemoTrackingStage.boarding,
    DemoTrackingStage.departed,
    DemoTrackingStage.inTransit,
    DemoTrackingStage.approachingDestination,
    DemoTrackingStage.completed,
  ];

  static const List<DemoTrackingStage> transitSequence = <DemoTrackingStage>[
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
  ];

  static List<DemoTrackingStage> sequenceFor(BookingType bookingType) =>
      bookingType == BookingType.direct ? directSequence : transitSequence;

  /// Resolves the unified [DemoTrackingStage] and per-leg stages from raw
  /// `booking_legs` rows. Rejects illegal cross-leg states (e.g., Leg 2 active
  /// while Leg 1 is incomplete) by returning an invalid `unavailable` state.
  static ResolvedBookingTrackingState resolve({
    required BookingType bookingType,
    required List<JourneyTrackingLegInput> orderedLegs,
  }) {
    if (bookingType == BookingType.direct) {
      if (orderedLegs.length != 1) {
        return const ResolvedBookingTrackingState.unavailable();
      }
      final leg1 = orderedLegs.first;
      final parsed1 = ParsedLegTrackingStorage.decode(leg1.demoTrackingStageRaw);
      if (!parsed1.isValid || leg1.demoDelayMinutes < 0) {
        return const ResolvedBookingTrackingState.unavailable();
      }
      final mapped1 = _mapDirectLegStage(parsed1.legStage);
      if (mapped1 == null) {
        return const ResolvedBookingTrackingState.unavailable();
      }
      final overall = parsed1.isPausedOnDelay
          ? DemoTrackingStage.delayed
          : mapped1;
      return ResolvedBookingTrackingState(
        overallStage: overall,
        underlyingActiveStage: mapped1,
        activeLegOrder: 1,
        leg1Stage: parsed1.legStage,
        leg1PausedOnDelay: parsed1.isPausedOnDelay,
        leg1DelayMinutes: leg1.demoDelayMinutes,
        isValid: true,
      );
    }

    // Two-leg Transit journey.
    if (orderedLegs.length != 2) {
      return const ResolvedBookingTrackingState.unavailable();
    }
    final leg1 = orderedLegs[0];
    final leg2 = orderedLegs[1];
    final parsed1 = ParsedLegTrackingStorage.decode(leg1.demoTrackingStageRaw);
    final parsed2 = ParsedLegTrackingStorage.decode(leg2.demoTrackingStageRaw);
    if (!parsed1.isValid ||
        !parsed2.isValid ||
        leg1.demoDelayMinutes < 0 ||
        leg2.demoDelayMinutes < 0) {
      return const ResolvedBookingTrackingState.unavailable();
    }

    // Leg 2 cannot advance, pause on delay, or accumulate pre-hub delay
    // before Leg 1 reaches the transfer hub.
    if (parsed1.legStage != TrackingLegStage.completed &&
        (parsed2.legStage != TrackingLegStage.scheduled ||
            parsed2.isPausedOnDelay)) {
      return const ResolvedBookingTrackingState.unavailable();
    }
    if (_isBeforeTransferHub(parsed1.legStage) && leg2.demoDelayMinutes > 0) {
      return const ResolvedBookingTrackingState.unavailable();
    }

    if (parsed1.legStage != TrackingLegStage.completed) {
      final mapped1 = _mapTransitLeg1Stage(parsed1.legStage);
      if (mapped1 == null) {
        return const ResolvedBookingTrackingState.unavailable();
      }
      final overall = parsed1.isPausedOnDelay
          ? DemoTrackingStage.delayed
          : mapped1;
      return ResolvedBookingTrackingState(
        overallStage: overall,
        underlyingActiveStage: mapped1,
        activeLegOrder: 1,
        leg1Stage: parsed1.legStage,
        leg1PausedOnDelay: parsed1.isPausedOnDelay,
        leg1DelayMinutes: leg1.demoDelayMinutes,
        leg2Stage: parsed2.legStage,
        leg2PausedOnDelay: false,
        leg2DelayMinutes: leg2.demoDelayMinutes,
        isValid: true,
      );
    }

    // Leg 1 is completed; Leg 2 governs the journey.
    if (parsed1.isPausedOnDelay) {
      return const ResolvedBookingTrackingState.unavailable();
    }
    final mapped2 = _mapTransitLeg2Stage(parsed2.legStage);
    if (mapped2 == null) {
      return const ResolvedBookingTrackingState.unavailable();
    }
    final overall = parsed2.isPausedOnDelay
        ? DemoTrackingStage.delayed
        : mapped2;
    return ResolvedBookingTrackingState(
      overallStage: overall,
      underlyingActiveStage: mapped2,
      activeLegOrder: 2,
      leg1Stage: TrackingLegStage.completed,
      leg1PausedOnDelay: false,
      leg1DelayMinutes: leg1.demoDelayMinutes,
      leg2Stage: parsed2.legStage,
      leg2PausedOnDelay: parsed2.isPausedOnDelay,
      leg2DelayMinutes: leg2.demoDelayMinutes,
      isValid: true,
    );
  }

  /// Validates and computes the next forward tracking transition.
  ///
  /// When [currentStage] is [DemoTrackingStage.delayed], advancing recovers
  /// cleanly forward to the step immediately following [underlyingActiveStage]
  /// while preserving accumulated delay minutes for simulated ETA accuracy.
  static Either<Failure, JourneyTrackingTransitionOutcome> advance({
    required JourneyTrackingEntity current,
    DemoTrackingStage? expectedStage,
  }) {
    if (current.isReadOnly) {
      return const Left<Failure, JourneyTrackingTransitionOutcome>(
        Failure(
          type: FailureType.unauthorized,
          code: 'guest_mutation_forbidden',
        ),
      );
    }
    if (current.stage.isTerminal) {
      return const Left<Failure, JourneyTrackingTransitionOutcome>(
        Failure(type: FailureType.notEligible, code: 'tracking_terminal_state'),
      );
    }
    if (expectedStage != null && expectedStage != current.stage) {
      return const Left<Failure, JourneyTrackingTransitionOutcome>(
        Failure(type: FailureType.conflict, code: 'stale_tracking_stage'),
      );
    }

    final seq = sequenceFor(current.bookingType);
    final idx = seq.indexOf(current.underlyingActiveStage);
    if (idx < 0 || idx >= seq.length - 1) {
      return const Left<Failure, JourneyTrackingTransitionOutcome>(
        Failure(
          type: FailureType.notEligible,
          code: 'invalid_tracking_transition',
        ),
      );
    }

    final nextStage = seq[idx + 1];
    return Right<Failure, JourneyTrackingTransitionOutcome>(
      _encodeForStage(
        bookingType: current.bookingType,
        targetStage: nextStage,
        leg1DelayMinutes: current.etaSummary.leg1DelayMinutes,
        leg2DelayMinutes: current.etaSummary.leg2DelayMinutes,
        isPausedOnDelay: false,
      ),
    );
  }

  /// Deterministically adds +15 minutes simulated delay to the active leg
  /// (or Leg 2 while waiting at the transfer hub) and enters
  /// [DemoTrackingStage.delayed].
  static Either<Failure, JourneyTrackingTransitionOutcome> simulateDelay({
    required JourneyTrackingEntity current,
    DemoTrackingStage? expectedStage,
    int? expectedTotalDelayMinutes,
  }) {
    if (current.isReadOnly) {
      return const Left<Failure, JourneyTrackingTransitionOutcome>(
        Failure(
          type: FailureType.unauthorized,
          code: 'guest_mutation_forbidden',
        ),
      );
    }
    if (current.stage.isTerminal) {
      return const Left<Failure, JourneyTrackingTransitionOutcome>(
        Failure(type: FailureType.notEligible, code: 'tracking_terminal_state'),
      );
    }
    if (expectedStage != null && expectedStage != current.stage) {
      return const Left<Failure, JourneyTrackingTransitionOutcome>(
        Failure(type: FailureType.conflict, code: 'stale_tracking_stage'),
      );
    }
    if (expectedTotalDelayMinutes != null &&
        expectedTotalDelayMinutes !=
            current.etaSummary.totalEffectiveDelayMinutes) {
      return const Left<Failure, JourneyTrackingTransitionOutcome>(
        Failure(type: FailureType.conflict, code: 'stale_tracking_delay'),
      );
    }

    var leg1Delay = current.etaSummary.leg1DelayMinutes;
    var leg2Delay = current.etaSummary.leg2DelayMinutes;

    if (current.bookingType == BookingType.direct) {
      if (leg1Delay >= maxDemoDelayMinutes) {
        return Right<Failure, JourneyTrackingTransitionOutcome>(
          _encodeForStage(
            bookingType: current.bookingType,
            targetStage: current.underlyingActiveStage,
            leg1DelayMinutes: leg1Delay,
            leg2DelayMinutes: 0,
            isPausedOnDelay: true,
            wasChanged: current.stage != DemoTrackingStage.delayed,
          ),
        );
      }
      leg1Delay = (leg1Delay + demoDelayStepMinutes).clamp(
        0,
        maxDemoDelayMinutes,
      );
    } else {
      final isTransferWaitOrHub =
          current.underlyingActiveStage ==
              DemoTrackingStage.arrivedAtTransferPoint ||
          current.underlyingActiveStage == DemoTrackingStage.transferWaiting;
      final isLeg2 =
          current.underlyingActiveStage == DemoTrackingStage.leg2Boarding ||
          current.underlyingActiveStage == DemoTrackingStage.leg2Departed ||
          current.underlyingActiveStage == DemoTrackingStage.leg2InTransit ||
          current.underlyingActiveStage ==
              DemoTrackingStage.approachingDestination;

      if (isTransferWaitOrHub || isLeg2) {
        if (leg2Delay >= maxDemoDelayMinutes) {
          return Right<Failure, JourneyTrackingTransitionOutcome>(
            _encodeForStage(
              bookingType: current.bookingType,
              targetStage: current.underlyingActiveStage,
              leg1DelayMinutes: leg1Delay,
              leg2DelayMinutes: leg2Delay,
              isPausedOnDelay: true,
              wasChanged: current.stage != DemoTrackingStage.delayed,
            ),
          );
        }
        leg2Delay = (leg2Delay + demoDelayStepMinutes).clamp(
          0,
          maxDemoDelayMinutes,
        );
      } else {
        if (leg1Delay >= maxDemoDelayMinutes) {
          return Right<Failure, JourneyTrackingTransitionOutcome>(
            _encodeForStage(
              bookingType: current.bookingType,
              targetStage: current.underlyingActiveStage,
              leg1DelayMinutes: leg1Delay,
              leg2DelayMinutes: leg2Delay,
              isPausedOnDelay: true,
              wasChanged: current.stage != DemoTrackingStage.delayed,
            ),
          );
        }
        leg1Delay = (leg1Delay + demoDelayStepMinutes).clamp(
          0,
          maxDemoDelayMinutes,
        );
      }
    }

    return Right<Failure, JourneyTrackingTransitionOutcome>(
      _encodeForStage(
        bookingType: current.bookingType,
        targetStage: current.underlyingActiveStage,
        leg1DelayMinutes: leg1Delay,
        leg2DelayMinutes: leg2Delay,
        isPausedOnDelay: true,
      ),
    );
  }

  /// Restores the initial `scheduled` stage and zero delay across all booking
  /// legs. Idempotent if already at initial state (`wasChanged: false`).
  static Either<Failure, JourneyTrackingTransitionOutcome> reset({
    required JourneyTrackingEntity current,
  }) {
    if (current.isReadOnly) {
      return const Left<Failure, JourneyTrackingTransitionOutcome>(
        Failure(
          type: FailureType.unauthorized,
          code: 'guest_mutation_forbidden',
        ),
      );
    }
    if (current.stage == DemoTrackingStage.unavailable) {
      return const Left<Failure, JourneyTrackingTransitionOutcome>(
        Failure(type: FailureType.notEligible, code: 'tracking_unavailable'),
      );
    }

    final alreadyInitial =
        current.stage == DemoTrackingStage.scheduled &&
        current.etaSummary.leg1DelayMinutes == 0 &&
        current.etaSummary.leg2DelayMinutes == 0;

    return Right<Failure, JourneyTrackingTransitionOutcome>(
      JourneyTrackingTransitionOutcome(
        nextOverallStage: DemoTrackingStage.scheduled,
        leg1EncodedStage: TrackingLegStage.scheduled.storageKey,
        leg1DelayMinutes: 0,
        leg2EncodedStage: current.bookingType == BookingType.connecting
            ? TrackingLegStage.scheduled.storageKey
            : null,
        leg2DelayMinutes: current.bookingType == BookingType.connecting
            ? 0
            : null,
        wasChanged: !alreadyInitial,
      ),
    );
  }

  static DemoTrackingStage? _mapDirectLegStage(TrackingLegStage legStage) {
    return switch (legStage) {
      TrackingLegStage.scheduled => DemoTrackingStage.scheduled,
      TrackingLegStage.boarding => DemoTrackingStage.boarding,
      TrackingLegStage.departed => DemoTrackingStage.departed,
      TrackingLegStage.inTransit => DemoTrackingStage.inTransit,
      TrackingLegStage.approachingDestination =>
        DemoTrackingStage.approachingDestination,
      TrackingLegStage.completed => DemoTrackingStage.completed,
      _ => null,
    };
  }

  static DemoTrackingStage? _mapTransitLeg1Stage(TrackingLegStage legStage) {
    return switch (legStage) {
      TrackingLegStage.scheduled => DemoTrackingStage.scheduled,
      TrackingLegStage.boarding => DemoTrackingStage.boarding,
      TrackingLegStage.departed => DemoTrackingStage.departed,
      TrackingLegStage.inTransit => DemoTrackingStage.inTransit,
      TrackingLegStage.approachingNextStop =>
        DemoTrackingStage.approachingNextStop,
      TrackingLegStage.arrivedAtTransferPoint =>
        DemoTrackingStage.arrivedAtTransferPoint,
      TrackingLegStage.transferWaiting => DemoTrackingStage.transferWaiting,
      TrackingLegStage.completed => null,
      TrackingLegStage.approachingDestination => null,
    };
  }

  static bool _isBeforeTransferHub(TrackingLegStage leg1Stage) {
    return leg1Stage == TrackingLegStage.scheduled ||
        leg1Stage == TrackingLegStage.boarding ||
        leg1Stage == TrackingLegStage.departed ||
        leg1Stage == TrackingLegStage.inTransit ||
        leg1Stage == TrackingLegStage.approachingNextStop;
  }

  static DemoTrackingStage? _mapTransitLeg2Stage(TrackingLegStage legStage) {
    return switch (legStage) {
      TrackingLegStage.boarding => DemoTrackingStage.leg2Boarding,
      TrackingLegStage.departed => DemoTrackingStage.leg2Departed,
      TrackingLegStage.inTransit => DemoTrackingStage.leg2InTransit,
      TrackingLegStage.approachingDestination =>
        DemoTrackingStage.approachingDestination,
      TrackingLegStage.completed => DemoTrackingStage.completed,
      _ => null,
    };
  }

  static JourneyTrackingTransitionOutcome _encodeForStage({
    required BookingType bookingType,
    required DemoTrackingStage targetStage,
    required int leg1DelayMinutes,
    required int leg2DelayMinutes,
    required bool isPausedOnDelay,
    bool wasChanged = true,
  }) {
    final nextOverall = isPausedOnDelay
        ? DemoTrackingStage.delayed
        : targetStage;

    if (bookingType == BookingType.direct) {
      final leg1 = switch (targetStage) {
        DemoTrackingStage.scheduled => TrackingLegStage.scheduled,
        DemoTrackingStage.boarding => TrackingLegStage.boarding,
        DemoTrackingStage.departed => TrackingLegStage.departed,
        DemoTrackingStage.inTransit => TrackingLegStage.inTransit,
        DemoTrackingStage.approachingDestination =>
          TrackingLegStage.approachingDestination,
        DemoTrackingStage.completed => TrackingLegStage.completed,
        _ => throw ArgumentError.value(targetStage, 'targetStage'),
      };
      return JourneyTrackingTransitionOutcome(
        nextOverallStage: nextOverall,
        leg1EncodedStage: ParsedLegTrackingStorage(
          legStage: leg1,
          isPausedOnDelay: isPausedOnDelay,
          isValid: true,
        ).encode(),
        leg1DelayMinutes: leg1DelayMinutes,
        wasChanged: wasChanged,
      );
    }

    // Transit encoding across Leg 1 and Leg 2 rows.
    final bool isLeg2Stage =
        targetStage == DemoTrackingStage.leg2Boarding ||
        targetStage == DemoTrackingStage.leg2Departed ||
        targetStage == DemoTrackingStage.leg2InTransit ||
        targetStage == DemoTrackingStage.approachingDestination ||
        targetStage == DemoTrackingStage.completed;

    if (!isLeg2Stage) {
      final leg1 = switch (targetStage) {
        DemoTrackingStage.scheduled => TrackingLegStage.scheduled,
        DemoTrackingStage.boarding => TrackingLegStage.boarding,
        DemoTrackingStage.departed => TrackingLegStage.departed,
        DemoTrackingStage.inTransit => TrackingLegStage.inTransit,
        DemoTrackingStage.approachingNextStop =>
          TrackingLegStage.approachingNextStop,
        DemoTrackingStage.arrivedAtTransferPoint =>
          TrackingLegStage.arrivedAtTransferPoint,
        DemoTrackingStage.transferWaiting => TrackingLegStage.transferWaiting,
        _ => throw ArgumentError.value(targetStage, 'targetStage'),
      };
      return JourneyTrackingTransitionOutcome(
        nextOverallStage: nextOverall,
        leg1EncodedStage: ParsedLegTrackingStorage(
          legStage: leg1,
          isPausedOnDelay: isPausedOnDelay,
          isValid: true,
        ).encode(),
        leg1DelayMinutes: leg1DelayMinutes,
        leg2EncodedStage: TrackingLegStage.scheduled.storageKey,
        leg2DelayMinutes: leg2DelayMinutes,
        wasChanged: wasChanged,
      );
    }

    final leg2 = switch (targetStage) {
      DemoTrackingStage.leg2Boarding => TrackingLegStage.boarding,
      DemoTrackingStage.leg2Departed => TrackingLegStage.departed,
      DemoTrackingStage.leg2InTransit => TrackingLegStage.inTransit,
      DemoTrackingStage.approachingDestination =>
        TrackingLegStage.approachingDestination,
      DemoTrackingStage.completed => TrackingLegStage.completed,
      _ => throw ArgumentError.value(targetStage, 'targetStage'),
    };
    return JourneyTrackingTransitionOutcome(
      nextOverallStage: nextOverall,
      leg1EncodedStage: TrackingLegStage.completed.storageKey,
      leg1DelayMinutes: leg1DelayMinutes,
      leg2EncodedStage: ParsedLegTrackingStorage(
        legStage: leg2,
        isPausedOnDelay: isPausedOnDelay,
        isValid: true,
      ).encode(),
      leg2DelayMinutes: leg2DelayMinutes,
      wasChanged: wasChanged,
    );
  }
}
