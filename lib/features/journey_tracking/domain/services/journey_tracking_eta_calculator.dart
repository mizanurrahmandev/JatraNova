import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_state_machine.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

/// Pure-Dart UTC journey assembler combining [JourneyTrackingTicketSnapshot],
/// [JourneyTrackingStateMachine], and `IBookingClock.nowUtcMs()` to build
/// [JourneyTrackingEntity] without calling `DateTime.now()`.
abstract final class JourneyTrackingEtaCalculator {
  /// Builds the full [JourneyTrackingEntity] for an eligible ticket snapshot.
  ///
  /// If schedule timestamps are invalid or stored tracking stages fail validation,
  /// degrades safely to `DemoTrackingStage.unavailable` and
  /// [TrackingEtaAvailability.unavailable].
  static JourneyTrackingEntity buildTrackingEntity({
    required JourneyTrackingTicketSnapshot snapshot,
    required bool isReadOnly,
    required int nowUtcMs,
  }) {
    final orderedLegs = List<JourneyTrackingLegInput>.from(snapshot.legs)
      ..sort((a, b) => a.legOrder.compareTo(b.legOrder));
    final evaluatedAtUtc = DateTime.fromMillisecondsSinceEpoch(
      nowUtcMs,
      isUtc: true,
    );

    final resolved = JourneyTrackingStateMachine.resolve(
      bookingType: snapshot.bookingType,
      orderedLegs: orderedLegs,
    );

    if (!resolved.isValid || !_hasValidSchedules(orderedLegs, snapshot.bookingType)) {
      return _buildUnavailableEntity(
        snapshot: snapshot,
        orderedLegs: orderedLegs,
        evaluatedAtUtc: evaluatedAtUtc,
      );
    }

    final builtLegs = _buildLegEntities(
      orderedLegs: orderedLegs,
      resolved: resolved,
      bookingType: snapshot.bookingType,
    );

    final etaSummary = _computeEtaSummary(
      bookingType: snapshot.bookingType,
      orderedLegs: orderedLegs,
      resolved: resolved,
    );

    final locationSnapshot = _computeLocationSnapshot(
      bookingType: snapshot.bookingType,
      orderedLegs: orderedLegs,
      resolved: resolved,
    );

    final canMutate = !isReadOnly && resolved.overallStage.isActive;
    final canReset =
        !isReadOnly &&
        resolved.overallStage != DemoTrackingStage.unavailable &&
        (resolved.overallStage != DemoTrackingStage.scheduled ||
            etaSummary.leg1DelayMinutes > 0 ||
            etaSummary.leg2DelayMinutes > 0);

    return JourneyTrackingEntity(
      ticketNumber: snapshot.ticketNumber,
      bookingNumber: snapshot.bookingNumber,
      bookingType: snapshot.bookingType,
      bookingStatus: snapshot.bookingStatus,
      ticketStatus: snapshot.ticketStatus,
      stage: resolved.overallStage,
      underlyingActiveStage: resolved.underlyingActiveStage,
      isReadOnly: isReadOnly,
      canAdvanceStage: canMutate,
      canSimulateDelay: canMutate,
      canResetTracking: canReset,
      activeLegOrder: resolved.activeLegOrder,
      legs: builtLegs,
      locationSnapshot: locationSnapshot,
      etaSummary: etaSummary,
      evaluatedAtUtc: evaluatedAtUtc,
    );
  }

  static bool _hasValidSchedules(
    List<JourneyTrackingLegInput> orderedLegs,
    BookingType bookingType,
  ) {
    if (orderedLegs.isEmpty) {
      return false;
    }
    for (final leg in orderedLegs) {
      if (leg.departureAtUtcMs <= 0 || leg.arrivalAtUtcMs <= leg.departureAtUtcMs) {
        return false;
      }
    }
    if (bookingType == BookingType.connecting) {
      if (orderedLegs.length != 2) {
        return false;
      }
      if (orderedLegs[1].departureAtUtcMs < orderedLegs[0].arrivalAtUtcMs) {
        return false;
      }
    }
    return true;
  }

  static List<JourneyTrackingLegEntity> _buildLegEntities({
    required List<JourneyTrackingLegInput> orderedLegs,
    required ResolvedBookingTrackingState resolved,
    required BookingType bookingType,
  }) {
    final result = <JourneyTrackingLegEntity>[];
    for (var i = 0; i < orderedLegs.length; i++) {
      final raw = orderedLegs[i];
      final isLeg1 = i == 0;
      final legStage = isLeg1
          ? resolved.leg1Stage
          : (resolved.leg2Stage ?? TrackingLegStage.scheduled);
      final isPaused = isLeg1
          ? resolved.leg1PausedOnDelay
          : resolved.leg2PausedOnDelay;

      final scheduledDep = DateTime.fromMillisecondsSinceEpoch(
        raw.departureAtUtcMs,
        isUtc: true,
      );
      final scheduledArr = DateTime.fromMillisecondsSinceEpoch(
        raw.arrivalAtUtcMs,
        isUtc: true,
      );

      final effectiveDelayMinutes = isLeg1
          ? raw.demoDelayMinutes
          : _effectiveLeg2DelayMinutes(orderedLegs);

      final simDep = scheduledDep.add(Duration(minutes: effectiveDelayMinutes));
      final simArr = scheduledArr.add(Duration(minutes: effectiveDelayMinutes));

      result.add(
        JourneyTrackingLegEntity(
          legOrder: raw.legOrder,
          operatorName: raw.operatorName,
          busName: raw.busName,
          busType: raw.busType,
          originName: raw.originName,
          destinationName: raw.destinationName,
          boardingPoint: raw.boardingPoint,
          dropOffPoint: raw.dropOffPoint,
          seatNumber: raw.seatNumber,
          boardingStatus: raw.boardingStatus,
          scheduledDepartureAtUtc: scheduledDep,
          scheduledArrivalAtUtc: scheduledArr,
          legStage: legStage,
          isPausedOnDelay: isPaused,
          delayMinutes: effectiveDelayMinutes,
          simulatedDepartureAtUtc: simDep,
          simulatedArrivalAtUtc: simArr,
          transferPoint: raw.transferPoint,
          bufferMinutes: raw.bufferMinutes,
        ),
      );
    }
    return result;
  }

  /// For Transit Leg 2, any Leg 1 arrival overflow beyond Leg 2's scheduled
  /// departure shifts Leg 2's baseline departure, and any explicit
  /// transfer-wait or Leg 2 delay (`leg2.demoDelayMinutes`) adds on top without
  /// double counting across `transferWaiting -> leg2Boarding`.
  static int _effectiveLeg2DelayMinutes(
    List<JourneyTrackingLegInput> orderedLegs,
  ) {
    final leg1 = orderedLegs[0];
    final leg2 = orderedLegs[1];
    final leg1SimArrMs =
        leg1.arrivalAtUtcMs + leg1.demoDelayMinutes * 60 * 1000;
    final excessWaitMs = leg1SimArrMs - leg2.departureAtUtcMs;
    final excessWaitMinutes = excessWaitMs > 0
        ? (excessWaitMs / (60 * 1000)).ceil()
        : 0;
    return excessWaitMinutes + leg2.demoDelayMinutes;
  }

  static TrackingEtaSummary _computeEtaSummary({
    required BookingType bookingType,
    required List<JourneyTrackingLegInput> orderedLegs,
    required ResolvedBookingTrackingState resolved,
  }) {
    final firstLeg = orderedLegs.first;
    final lastLeg = orderedLegs.last;
    final scheduledDep = DateTime.fromMillisecondsSinceEpoch(
      firstLeg.departureAtUtcMs,
      isUtc: true,
    );
    final scheduledArr = DateTime.fromMillisecondsSinceEpoch(
      lastLeg.arrivalAtUtcMs,
      isUtc: true,
    );

    final leg1Delay = firstLeg.demoDelayMinutes;
    final leg2ExplicitDelay = bookingType == BookingType.connecting
        ? orderedLegs[1].demoDelayMinutes
        : 0;

    final int totalEffectiveDelay;
    int? remainingTransferBufferMinutes;
    var isTransferBufferImpacted = false;

    if (bookingType == BookingType.direct) {
      totalEffectiveDelay = leg1Delay;
    } else {
      final effectiveLeg2Delay = _effectiveLeg2DelayMinutes(orderedLegs);
      final isLeg1Travel =
          resolved.underlyingActiveStage == DemoTrackingStage.scheduled ||
          resolved.underlyingActiveStage == DemoTrackingStage.boarding ||
          resolved.underlyingActiveStage == DemoTrackingStage.departed ||
          resolved.underlyingActiveStage == DemoTrackingStage.inTransit ||
          resolved.underlyingActiveStage ==
              DemoTrackingStage.approachingNextStop;
      totalEffectiveDelay = isLeg1Travel
          ? (effectiveLeg2Delay > 0 ? effectiveLeg2Delay : leg1Delay)
          : effectiveLeg2Delay;

      final scheduledWaitMs =
          orderedLegs[1].departureAtUtcMs - orderedLegs[0].arrivalAtUtcMs;
      final scheduledWaitMin = (scheduledWaitMs ~/ (60 * 1000));
      final leg1SimArrMs =
          orderedLegs[0].arrivalAtUtcMs + leg1Delay * 60 * 1000;
      final leg2SimDepMs =
          orderedLegs[1].departureAtUtcMs + effectiveLeg2Delay * 60 * 1000;
      final remainingMs = leg2SimDepMs - leg1SimArrMs;
      remainingTransferBufferMinutes = remainingMs > 0
          ? (remainingMs ~/ (60 * 1000))
          : 0;
      isTransferBufferImpacted =
          leg1Delay > 0 && remainingTransferBufferMinutes < scheduledWaitMin;
    }

    final simDep = scheduledDep.add(Duration(minutes: leg1Delay));
    final simArr = scheduledArr.add(
      Duration(
        minutes: bookingType == BookingType.direct
            ? leg1Delay
            : _effectiveLeg2DelayMinutes(orderedLegs),
      ),
    );

    final availability = resolved.overallStage == DemoTrackingStage.completed
        ? TrackingEtaAvailability.completed
        : TrackingEtaAvailability.available;

    return TrackingEtaSummary(
      availability: availability,
      scheduledDepartureAtUtc: scheduledDep,
      scheduledArrivalAtUtc: scheduledArr,
      simulatedDepartureAtUtc: simDep,
      simulatedArrivalAtUtc: simArr,
      leg1DelayMinutes: leg1Delay,
      leg2DelayMinutes: leg2ExplicitDelay,
      totalEffectiveDelayMinutes: totalEffectiveDelay,
      remainingTransferBufferMinutes: remainingTransferBufferMinutes,
      isTransferBufferImpacted: isTransferBufferImpacted,
    );
  }

  static TrackingLocationSnapshot _computeLocationSnapshot({
    required BookingType bookingType,
    required List<JourneyTrackingLegInput> orderedLegs,
    required ResolvedBookingTrackingState resolved,
  }) {
    final leg1 = orderedLegs.first;
    final underlying = resolved.underlyingActiveStage;
    final ratio = underlying.progressRatioFor(bookingType);

    if (bookingType == BookingType.direct) {
      return switch (underlying) {
        DemoTrackingStage.scheduled ||
        DemoTrackingStage.boarding => TrackingLocationSnapshot(
          currentSegmentStage: underlying,
          currentStopName: leg1.originName,
          currentPointName: leg1.boardingPoint,
          nextStopKind: TrackingNextStopKind.finalDestination,
          nextStopName: leg1.destinationName,
          nextStopPointName: leg1.dropOffPoint,
          progressRatio: ratio,
        ),
        DemoTrackingStage.departed ||
        DemoTrackingStage.inTransit ||
        DemoTrackingStage.approachingDestination => TrackingLocationSnapshot(
          currentSegmentStage: underlying,
          currentStopName: leg1.originName,
          currentPointName: leg1.boardingPoint,
          nextStopKind: TrackingNextStopKind.finalDestination,
          nextStopName: leg1.destinationName,
          nextStopPointName: leg1.dropOffPoint,
          progressRatio: ratio,
        ),
        DemoTrackingStage.completed => TrackingLocationSnapshot(
          currentSegmentStage: underlying,
          currentStopName: leg1.destinationName,
          currentPointName: leg1.dropOffPoint,
          nextStopKind: TrackingNextStopKind.none,
          progressRatio: 1.0,
        ),
        _ => TrackingLocationSnapshot(
          currentSegmentStage: underlying,
          currentStopName: leg1.originName,
          currentPointName: leg1.boardingPoint,
          nextStopKind: TrackingNextStopKind.none,
          progressRatio: 0.0,
        ),
      };
    }

    // Two-leg Transit journey.
    final leg2 = orderedLegs[1];
    final transferName =
        leg1.transferPoint?.trim().isNotEmpty == true
        ? leg1.transferPoint!.trim()
        : leg1.destinationName;

    return switch (underlying) {
      DemoTrackingStage.scheduled ||
      DemoTrackingStage.boarding ||
      DemoTrackingStage.departed ||
      DemoTrackingStage.inTransit ||
      DemoTrackingStage.approachingNextStop => TrackingLocationSnapshot(
        currentSegmentStage: underlying,
        currentStopName: leg1.originName,
        currentPointName: leg1.boardingPoint,
        nextStopKind: TrackingNextStopKind.transferPoint,
        nextStopName: transferName,
        nextStopPointName: leg1.dropOffPoint,
        progressRatio: ratio,
      ),
      DemoTrackingStage.arrivedAtTransferPoint ||
      DemoTrackingStage.transferWaiting => TrackingLocationSnapshot(
        currentSegmentStage: underlying,
        currentStopName: transferName,
        currentPointName: leg1.dropOffPoint,
        nextStopKind: TrackingNextStopKind.leg2BoardingPoint,
        nextStopName: leg2.destinationName,
        nextStopPointName: leg2.boardingPoint,
        progressRatio: ratio,
      ),
      DemoTrackingStage.leg2Boarding ||
      DemoTrackingStage.leg2Departed ||
      DemoTrackingStage.leg2InTransit ||
      DemoTrackingStage.approachingDestination => TrackingLocationSnapshot(
        currentSegmentStage: underlying,
        currentStopName: transferName,
        currentPointName: leg2.boardingPoint,
        nextStopKind: TrackingNextStopKind.finalDestination,
        nextStopName: leg2.destinationName,
        nextStopPointName: leg2.dropOffPoint,
        progressRatio: ratio,
      ),
      DemoTrackingStage.completed => TrackingLocationSnapshot(
        currentSegmentStage: underlying,
        currentStopName: leg2.destinationName,
        currentPointName: leg2.dropOffPoint,
        nextStopKind: TrackingNextStopKind.none,
        progressRatio: 1.0,
      ),
      _ => TrackingLocationSnapshot(
        currentSegmentStage: underlying,
        currentStopName: leg1.originName,
        currentPointName: leg1.boardingPoint,
        nextStopKind: TrackingNextStopKind.none,
        progressRatio: 0.0,
      ),
    };
  }

  static JourneyTrackingEntity _buildUnavailableEntity({
    required JourneyTrackingTicketSnapshot snapshot,
    required List<JourneyTrackingLegInput> orderedLegs,
    required DateTime evaluatedAtUtc,
  }) {
    final legs = orderedLegs
        .map(
          (leg) => JourneyTrackingLegEntity(
            legOrder: leg.legOrder,
            operatorName: leg.operatorName,
            busName: leg.busName,
            busType: leg.busType,
            originName: leg.originName,
            destinationName: leg.destinationName,
            boardingPoint: leg.boardingPoint,
            dropOffPoint: leg.dropOffPoint,
            seatNumber: leg.seatNumber,
            boardingStatus: leg.boardingStatus,
            scheduledDepartureAtUtc: DateTime.fromMillisecondsSinceEpoch(
              leg.departureAtUtcMs,
              isUtc: true,
            ),
            scheduledArrivalAtUtc: DateTime.fromMillisecondsSinceEpoch(
              leg.arrivalAtUtcMs,
              isUtc: true,
            ),
            legStage: TrackingLegStage.scheduled,
            isPausedOnDelay: false,
            delayMinutes: leg.demoDelayMinutes < 0 ? 0 : leg.demoDelayMinutes,
            transferPoint: leg.transferPoint,
            bufferMinutes: leg.bufferMinutes,
          ),
        )
        .toList(growable: false);

    return JourneyTrackingEntity(
      ticketNumber: snapshot.ticketNumber,
      bookingNumber: snapshot.bookingNumber,
      bookingType: snapshot.bookingType,
      bookingStatus: snapshot.bookingStatus,
      ticketStatus: snapshot.ticketStatus,
      stage: DemoTrackingStage.unavailable,
      underlyingActiveStage: DemoTrackingStage.unavailable,
      isReadOnly: true,
      canAdvanceStage: false,
      canSimulateDelay: false,
      canResetTracking: false,
      activeLegOrder: null,
      legs: legs,
      locationSnapshot: TrackingLocationSnapshot(
        currentSegmentStage: DemoTrackingStage.unavailable,
        currentStopName: orderedLegs.isNotEmpty ? orderedLegs.first.originName : '',
        currentPointName: orderedLegs.isNotEmpty ? orderedLegs.first.boardingPoint : '',
        nextStopKind: TrackingNextStopKind.none,
        progressRatio: 0.0,
      ),
      etaSummary: const TrackingEtaSummary(
        availability: TrackingEtaAvailability.unavailable,
        leg1DelayMinutes: 0,
        leg2DelayMinutes: 0,
        totalEffectiveDelayMinutes: 0,
      ),
      evaluatedAtUtc: evaluatedAtUtc,
    );
  }
}
