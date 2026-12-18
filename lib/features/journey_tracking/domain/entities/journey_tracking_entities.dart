import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

/// Raw authoritative leg snapshot loaded from SQLite before applying tracking
/// eligibility, state-machine progression, and ETA derivations.
class JourneyTrackingLegInput extends Equatable {
  const JourneyTrackingLegInput({
    required this.legOrder,
    required this.operatorId,
    required this.operatorName,
    required this.busName,
    required this.busType,
    required this.originName,
    required this.destinationName,
    required this.boardingPoint,
    required this.dropOffPoint,
    required this.seatNumber,
    required this.boardingStatus,
    required this.departureAtUtcMs,
    required this.arrivalAtUtcMs,
    required this.demoTrackingStageRaw,
    required this.demoDelayMinutes,
    this.transferPoint,
    this.bufferMinutes,
  });

  final int legOrder;
  final String operatorId;
  final String operatorName;
  final String busName;
  final String busType;
  final String originName;
  final String destinationName;
  final String boardingPoint;
  final String dropOffPoint;
  final String seatNumber;
  final TicketLegBoardingStatus boardingStatus;
  final int departureAtUtcMs;
  final int arrivalAtUtcMs;
  final String? demoTrackingStageRaw;
  final int demoDelayMinutes;
  final String? transferPoint;
  final int? bufferMinutes;

  @override
  List<Object?> get props => <Object?>[
    legOrder,
    operatorId,
    operatorName,
    busName,
    busType,
    originName,
    destinationName,
    boardingPoint,
    dropOffPoint,
    seatNumber,
    boardingStatus,
    departureAtUtcMs,
    arrivalAtUtcMs,
    demoTrackingStageRaw,
    demoDelayMinutes,
    transferPoint,
    bufferMinutes,
  ];
}

/// Complete domain input required to evaluate Journey Tracking eligibility and
/// build [JourneyTrackingEntity] without touching SQLite or `DateTime.now()`.
class JourneyTrackingTicketSnapshot extends Equatable {
  const JourneyTrackingTicketSnapshot({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.ticketStatus,
    required this.bookingStatus,
    required this.bookingType,
    required this.ticketOwnerUserId,
    required this.bookingUserId,
    required this.ticketHolderMobileCanonical,
    required this.isTransferredReplacementTicket,
    required this.legs,
  });

  final String ticketNumber;
  final String bookingNumber;
  final TicketStatus ticketStatus;
  final BookingStatus bookingStatus;
  final BookingType bookingType;
  final String? ticketOwnerUserId;
  final String? bookingUserId;
  final String ticketHolderMobileCanonical;
  final bool isTransferredReplacementTicket;
  final List<JourneyTrackingLegInput> legs;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    bookingNumber,
    ticketStatus,
    bookingStatus,
    bookingType,
    ticketOwnerUserId,
    bookingUserId,
    ticketHolderMobileCanonical,
    isTransferredReplacementTicket,
    legs,
  ];
}

/// Pure eligibility evaluation result distinguishing eligible authenticated
/// owner tracking (`canMutateDemoControls == true`), eligible read-only guest
/// tracking (`canMutateDemoControls == false`), and explicit ineligibility.
class JourneyTrackingEligibilityResult extends Equatable {
  const JourneyTrackingEligibilityResult._({
    required this.isEligible,
    required this.isGuestReadOnly,
    required this.canMutateDemoControls,
    this.ineligibilityReason,
  });

  const JourneyTrackingEligibilityResult.eligible({
    required bool isGuestReadOnly,
  }) : this._(
         isEligible: true,
         isGuestReadOnly: isGuestReadOnly,
         canMutateDemoControls: !isGuestReadOnly,
       );

  const JourneyTrackingEligibilityResult.ineligible(
    TrackingIneligibilityReason reason, {
    bool isGuestReadOnly = false,
  }) : this._(
         isEligible: false,
         isGuestReadOnly: isGuestReadOnly,
         canMutateDemoControls: false,
         ineligibilityReason: reason,
       );

  final bool isEligible;
  final bool isGuestReadOnly;
  final bool canMutateDemoControls;
  final TrackingIneligibilityReason? ineligibilityReason;

  @override
  List<Object?> get props => <Object?>[
    isEligible,
    isGuestReadOnly,
    canMutateDemoControls,
    ineligibilityReason,
  ];
}

/// Simulated location & next-stop summary derived strictly from verified stops
/// and demo stage progression (never GPS coordinates or invented stops).
class TrackingLocationSnapshot extends Equatable {
  const TrackingLocationSnapshot({
    required this.currentSegmentStage,
    required this.currentStopName,
    required this.currentPointName,
    required this.nextStopKind,
    this.nextStopName,
    this.nextStopPointName,
    required this.progressRatio,
    this.isSimulated = true,
  });

  final DemoTrackingStage currentSegmentStage;
  final String currentStopName;
  final String currentPointName;
  final TrackingNextStopKind nextStopKind;
  final String? nextStopName;
  final String? nextStopPointName;
  final double progressRatio;
  final bool isSimulated;

  @override
  List<Object?> get props => <Object?>[
    currentSegmentStage,
    currentStopName,
    currentPointName,
    nextStopKind,
    nextStopName,
    nextStopPointName,
    progressRatio,
    isSimulated,
  ];
}

/// Separates authoritative scheduled UTC timestamps from simulated demo ETA
/// and delay impact.
class TrackingEtaSummary extends Equatable {
  const TrackingEtaSummary({
    required this.availability,
    this.scheduledDepartureAtUtc,
    this.scheduledArrivalAtUtc,
    this.simulatedDepartureAtUtc,
    this.simulatedArrivalAtUtc,
    required this.leg1DelayMinutes,
    required this.leg2DelayMinutes,
    required this.totalEffectiveDelayMinutes,
    this.remainingTransferBufferMinutes,
    this.isTransferBufferImpacted = false,
  });

  final TrackingEtaAvailability availability;
  final DateTime? scheduledDepartureAtUtc;
  final DateTime? scheduledArrivalAtUtc;
  final DateTime? simulatedDepartureAtUtc;
  final DateTime? simulatedArrivalAtUtc;
  final int leg1DelayMinutes;
  final int leg2DelayMinutes;
  final int totalEffectiveDelayMinutes;
  final int? remainingTransferBufferMinutes;
  final bool isTransferBufferImpacted;

  bool get isDelayed => totalEffectiveDelayMinutes > 0;

  @override
  List<Object?> get props => <Object?>[
    availability,
    scheduledDepartureAtUtc,
    scheduledArrivalAtUtc,
    simulatedDepartureAtUtc,
    simulatedArrivalAtUtc,
    leg1DelayMinutes,
    leg2DelayMinutes,
    totalEffectiveDelayMinutes,
    remainingTransferBufferMinutes,
    isTransferBufferImpacted,
  ];
}

/// Immutable per-leg Journey Tracking snapshot.
class JourneyTrackingLegEntity extends Equatable {
  const JourneyTrackingLegEntity({
    required this.legOrder,
    required this.operatorName,
    required this.busName,
    required this.busType,
    required this.originName,
    required this.destinationName,
    required this.boardingPoint,
    required this.dropOffPoint,
    required this.seatNumber,
    required this.boardingStatus,
    required this.scheduledDepartureAtUtc,
    required this.scheduledArrivalAtUtc,
    required this.legStage,
    required this.isPausedOnDelay,
    required this.delayMinutes,
    this.simulatedDepartureAtUtc,
    this.simulatedArrivalAtUtc,
    this.transferPoint,
    this.bufferMinutes,
  });

  final int legOrder;
  final String operatorName;
  final String busName;
  final String busType;
  final String originName;
  final String destinationName;
  final String boardingPoint;
  final String dropOffPoint;
  final String seatNumber;
  final TicketLegBoardingStatus boardingStatus;
  final DateTime scheduledDepartureAtUtc;
  final DateTime scheduledArrivalAtUtc;
  final TrackingLegStage legStage;
  final bool isPausedOnDelay;
  final int delayMinutes;
  final DateTime? simulatedDepartureAtUtc;
  final DateTime? simulatedArrivalAtUtc;
  final String? transferPoint;
  final int? bufferMinutes;

  bool get isCompleted => legStage == TrackingLegStage.completed;

  @override
  List<Object?> get props => <Object?>[
    legOrder,
    operatorName,
    busName,
    busType,
    originName,
    destinationName,
    boardingPoint,
    dropOffPoint,
    seatNumber,
    boardingStatus,
    scheduledDepartureAtUtc,
    scheduledArrivalAtUtc,
    legStage,
    isPausedOnDelay,
    delayMinutes,
    simulatedDepartureAtUtc,
    simulatedArrivalAtUtc,
    transferPoint,
    bufferMinutes,
  ];
}

/// Shared booking-level Journey Tracking aggregate observed consistently by all
/// valid passenger tickets under the same Master Booking.
///
/// Intentionally omits database UUIDs, QR secrets, and unrelated passenger PII.
class JourneyTrackingEntity extends Equatable {
  const JourneyTrackingEntity({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.bookingType,
    required this.bookingStatus,
    required this.ticketStatus,
    required this.stage,
    required this.underlyingActiveStage,
    required this.isReadOnly,
    required this.canAdvanceStage,
    required this.canSimulateDelay,
    required this.canResetTracking,
    required this.activeLegOrder,
    required this.legs,
    required this.locationSnapshot,
    required this.etaSummary,
    required this.evaluatedAtUtc,
    this.isSimulatedDemo = true,
  });

  final String ticketNumber;
  final String bookingNumber;
  final BookingType bookingType;
  final BookingStatus bookingStatus;
  final TicketStatus ticketStatus;
  final DemoTrackingStage stage;
  final DemoTrackingStage underlyingActiveStage;
  final bool isReadOnly;
  final bool canAdvanceStage;
  final bool canSimulateDelay;
  final bool canResetTracking;
  final int? activeLegOrder;
  final List<JourneyTrackingLegEntity> legs;
  final TrackingLocationSnapshot locationSnapshot;
  final TrackingEtaSummary etaSummary;
  final DateTime evaluatedAtUtc;
  final bool isSimulatedDemo;

  bool get isConnecting => bookingType == BookingType.connecting;
  bool get isDelayed =>
      stage == DemoTrackingStage.delayed || etaSummary.isDelayed;
  bool get isCompleted => stage == DemoTrackingStage.completed;
  bool get isUnavailable => stage == DemoTrackingStage.unavailable;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    bookingNumber,
    bookingType,
    bookingStatus,
    ticketStatus,
    stage,
    underlyingActiveStage,
    isReadOnly,
    canAdvanceStage,
    canSimulateDelay,
    canResetTracking,
    activeLegOrder,
    legs,
    locationSnapshot,
    etaSummary,
    evaluatedAtUtc,
    isSimulatedDemo,
  ];
}

/// Result of loading Journey Tracking for an authenticated owner or verified
/// guest lookup.
class JourneyTrackingLoadResult extends Equatable {
  const JourneyTrackingLoadResult._({
    required this.status,
    this.tracking,
    this.ineligibilityReason,
  });

  const JourneyTrackingLoadResult.found(JourneyTrackingEntity tracking)
    : this._(status: JourneyTrackingLoadStatus.found, tracking: tracking);

  const JourneyTrackingLoadResult.ineligible(
    TrackingIneligibilityReason reason,
  ) : this._(
        status: JourneyTrackingLoadStatus.ineligible,
        ineligibilityReason: reason,
      );

  const JourneyTrackingLoadResult.revokedExchanged()
    : this._(
        status: JourneyTrackingLoadStatus.revokedExchanged,
        ineligibilityReason: TrackingIneligibilityReason.ticketRevokedExchanged,
      );

  const JourneyTrackingLoadResult.notFound()
    : this._(
        status: JourneyTrackingLoadStatus.notFound,
        ineligibilityReason: TrackingIneligibilityReason.ticketNotFound,
      );

  final JourneyTrackingLoadStatus status;
  final JourneyTrackingEntity? tracking;
  final TrackingIneligibilityReason? ineligibilityReason;

  @override
  List<Object?> get props => <Object?>[status, tracking, ineligibilityReason];
}

/// Pure transition outcome emitted by the Journey Tracking state machine before
/// persistence updates `booking_legs`.
class JourneyTrackingTransitionOutcome extends Equatable {
  const JourneyTrackingTransitionOutcome({
    required this.nextOverallStage,
    required this.leg1EncodedStage,
    required this.leg1DelayMinutes,
    this.leg2EncodedStage,
    this.leg2DelayMinutes,
    required this.wasChanged,
  });

  final DemoTrackingStage nextOverallStage;
  final String leg1EncodedStage;
  final int leg1DelayMinutes;
  final String? leg2EncodedStage;
  final int? leg2DelayMinutes;
  final bool wasChanged;

  @override
  List<Object?> get props => <Object?>[
    nextOverallStage,
    leg1EncodedStage,
    leg1DelayMinutes,
    leg2EncodedStage,
    leg2DelayMinutes,
    wasChanged,
  ];
}
