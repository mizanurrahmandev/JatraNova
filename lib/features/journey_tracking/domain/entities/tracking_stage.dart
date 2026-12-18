import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

/// Deterministic demo tracking stages supported across Direct and Transit
/// journeys.
///
/// Every active stage represents **simulated local demo progress** (`L-09`),
/// never real-time GPS telemetry.
enum DemoTrackingStage {
  scheduled,
  boarding,
  departed,
  inTransit,
  approachingNextStop,
  arrivedAtTransferPoint,
  transferWaiting,
  leg2Boarding,
  leg2Departed,
  leg2InTransit,
  approachingDestination,
  completed,
  delayed,
  unavailable,
}

extension DemoTrackingStageX on DemoTrackingStage {
  /// Stable persistence/diagnostic token for this stage.
  String get storageKey => switch (this) {
    DemoTrackingStage.scheduled => 'scheduled',
    DemoTrackingStage.boarding => 'boarding',
    DemoTrackingStage.departed => 'departed',
    DemoTrackingStage.inTransit => 'in_transit',
    DemoTrackingStage.approachingNextStop => 'approaching_next_stop',
    DemoTrackingStage.arrivedAtTransferPoint => 'arrived_at_transfer_point',
    DemoTrackingStage.transferWaiting => 'transfer_waiting',
    DemoTrackingStage.leg2Boarding => 'leg2_boarding',
    DemoTrackingStage.leg2Departed => 'leg2_departed',
    DemoTrackingStage.leg2InTransit => 'leg2_in_transit',
    DemoTrackingStage.approachingDestination => 'approaching_destination',
    DemoTrackingStage.completed => 'completed',
    DemoTrackingStage.delayed => 'delayed',
    DemoTrackingStage.unavailable => 'unavailable',
  };

  /// Whether this stage cannot advance forward or accept simulated delays.
  bool get isTerminal =>
      this == DemoTrackingStage.completed ||
      this == DemoTrackingStage.unavailable;

  /// Whether this stage represents a recoverable pause that resumes forward on
  /// stage advancement.
  bool get isRecoverable => this == DemoTrackingStage.delayed;

  /// Whether the stage is actively progressing along the journey (excludes
  /// [completed] and [unavailable]).
  bool get isActive => !isTerminal;

  /// Whether the stage is restricted exclusively to two-leg Transit journeys.
  bool get isTransitOnly => switch (this) {
    DemoTrackingStage.approachingNextStop ||
    DemoTrackingStage.arrivedAtTransferPoint ||
    DemoTrackingStage.transferWaiting ||
    DemoTrackingStage.leg2Boarding ||
    DemoTrackingStage.leg2Departed ||
    DemoTrackingStage.leg2InTransit => true,
    _ => false,
  };

  /// Normalized progress ratio (`0.0` .. `1.0`) for UI/timeline consumers when
  /// [bookingType] is known. Returns `0.0` for [unavailable] or [scheduled].
  double progressRatioFor(BookingType bookingType) {
    return switch (bookingType) {
      BookingType.direct => switch (this) {
        DemoTrackingStage.scheduled || DemoTrackingStage.unavailable => 0.0,
        DemoTrackingStage.boarding => 0.15,
        DemoTrackingStage.departed => 0.35,
        DemoTrackingStage.inTransit => 0.65,
        DemoTrackingStage.approachingDestination => 0.88,
        DemoTrackingStage.completed => 1.0,
        DemoTrackingStage.delayed => 0.0,
        _ => 0.0,
      },
      BookingType.connecting => switch (this) {
        DemoTrackingStage.scheduled || DemoTrackingStage.unavailable => 0.0,
        DemoTrackingStage.boarding => 0.08,
        DemoTrackingStage.departed => 0.18,
        DemoTrackingStage.inTransit => 0.32,
        DemoTrackingStage.approachingNextStop => 0.44,
        DemoTrackingStage.arrivedAtTransferPoint => 0.50,
        DemoTrackingStage.transferWaiting => 0.55,
        DemoTrackingStage.leg2Boarding => 0.65,
        DemoTrackingStage.leg2Departed => 0.75,
        DemoTrackingStage.leg2InTransit => 0.86,
        DemoTrackingStage.approachingDestination => 0.94,
        DemoTrackingStage.completed => 1.0,
        DemoTrackingStage.delayed => 0.0,
      },
    };
  }
}

/// Per-leg tracking stage stored on `booking_legs.demo_tracking_stage`.
enum TrackingLegStage {
  scheduled,
  boarding,
  departed,
  inTransit,
  approachingNextStop,
  arrivedAtTransferPoint,
  transferWaiting,
  approachingDestination,
  completed,
}

extension TrackingLegStageX on TrackingLegStage {
  String get storageKey => switch (this) {
    TrackingLegStage.scheduled => 'scheduled',
    TrackingLegStage.boarding => 'boarding',
    TrackingLegStage.departed => 'departed',
    TrackingLegStage.inTransit => 'in_transit',
    TrackingLegStage.approachingNextStop => 'approaching_next_stop',
    TrackingLegStage.arrivedAtTransferPoint => 'arrived_at_transfer_point',
    TrackingLegStage.transferWaiting => 'transfer_waiting',
    TrackingLegStage.approachingDestination => 'approaching_destination',
    TrackingLegStage.completed => 'completed',
  };

  static TrackingLegStage? tryParse(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    return switch (normalized) {
      null || '' || 'scheduled' => TrackingLegStage.scheduled,
      'boarding' => TrackingLegStage.boarding,
      'departed' => TrackingLegStage.departed,
      'in_transit' => TrackingLegStage.inTransit,
      'approaching_next_stop' => TrackingLegStage.approachingNextStop,
      'arrived_at_transfer_point' => TrackingLegStage.arrivedAtTransferPoint,
      'transfer_waiting' => TrackingLegStage.transferWaiting,
      'approaching_destination' => TrackingLegStage.approachingDestination,
      'completed' => TrackingLegStage.completed,
      _ => null,
    };
  }
}

/// Decoded SQLite `booking_legs.demo_tracking_stage` payload separating an
/// active delay wrapper (`delayed|<underlying_stage>`) from the leg's concrete
/// corridor stage.
class ParsedLegTrackingStorage {
  const ParsedLegTrackingStorage({
    required this.legStage,
    required this.isPausedOnDelay,
    required this.isValid,
  });

  const ParsedLegTrackingStorage.invalid()
    : legStage = TrackingLegStage.scheduled,
      isPausedOnDelay = false,
      isValid = false;

  final TrackingLegStage legStage;
  final bool isPausedOnDelay;
  final bool isValid;

  String encode() {
    final base = legStage.storageKey;
    return isPausedOnDelay ? 'delayed|$base' : base;
  }

  static ParsedLegTrackingStorage decode(String? rawValue) {
    final trimmed = rawValue?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return const ParsedLegTrackingStorage(
        legStage: TrackingLegStage.scheduled,
        isPausedOnDelay: false,
        isValid: true,
      );
    }

    if (trimmed.startsWith('delayed|')) {
      final inner = trimmed.substring('delayed|'.length);
      final parsedInner = TrackingLegStageX.tryParse(inner);
      if (parsedInner == null || parsedInner == TrackingLegStage.completed) {
        return const ParsedLegTrackingStorage.invalid();
      }
      return ParsedLegTrackingStorage(
        legStage: parsedInner,
        isPausedOnDelay: true,
        isValid: true,
      );
    }

    final parsed = TrackingLegStageX.tryParse(trimmed);
    if (parsed == null) {
      return const ParsedLegTrackingStorage.invalid();
    }
    return ParsedLegTrackingStorage(
      legStage: parsed,
      isPausedOnDelay: false,
      isValid: true,
    );
  }
}

/// Stable domain reason explaining why Journey Tracking is unavailable or a
/// transition was rejected.
enum TrackingIneligibilityReason {
  authenticationOrGuestVerificationRequired,
  ticketNotFound,
  unauthorizedAccess,
  ticketCancelled,
  ticketRevokedExchanged,
  ticketInvalidated,
  ticketExpired,
  ticketAlreadyUsed,
  ticketNotIssued,
  bookingNotConfirmed,
  invalidGuestLookup,
  invalidJourneyLegs,
  missingScheduleData,
  guestMutationForbidden,
}

/// Distinguishes whether a simulated ETA can be derived from authoritative
/// schedule and delay data.
enum TrackingEtaAvailability { available, completed, unavailable }

/// Authoritative next stop classification derived strictly from point-to-point
/// journey endpoints and optional transfer hub (never invented waypoints).
enum TrackingNextStopKind {
  boardingPoint,
  transferPoint,
  leg2BoardingPoint,
  finalDestination,
  none,
}

/// Outcome of loading a ticket's Journey Tracking state.
enum JourneyTrackingLoadStatus { found, ineligible, revokedExchanged, notFound }
