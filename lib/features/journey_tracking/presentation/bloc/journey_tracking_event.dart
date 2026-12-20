import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';

abstract class JourneyTrackingEvent extends Equatable {
  const JourneyTrackingEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Loads Journey Tracking eligibility and booking-level progress for
/// [ticketNumber].
///
/// Authenticated identity is never accepted from UI events; it is resolved
/// strictly from [SessionBloc.state]. Guest lookups require [guestMobile].
class JourneyTrackingStarted extends JourneyTrackingEvent {
  const JourneyTrackingStarted({
    required this.ticketNumber,
    this.guestMobile,
    this.languageCode = AppConstants.defaultLanguageCode,
    this.forceRefresh = false,
  });

  final String ticketNumber;
  final String? guestMobile;
  final String languageCode;
  final bool forceRefresh;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    guestMobile,
    languageCode,
    forceRefresh,
  ];

  @override
  String toString() =>
      'JourneyTrackingStarted(ticketNumber: $ticketNumber, hasGuestMobile: ${guestMobile != null && guestMobile!.trim().isNotEmpty}, languageCode: $languageCode, forceRefresh: $forceRefresh)';
}

/// Reloads authoritative tracking progress using the active ticket and session
/// context (supports pull-to-refresh, retry, and locale updates).
class JourneyTrackingRefreshRequested extends JourneyTrackingEvent {
  const JourneyTrackingRefreshRequested({
    this.ticketNumber,
    this.guestMobile,
    this.languageCode,
  });

  final String? ticketNumber;
  final String? guestMobile;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[ticketNumber, guestMobile, languageCode];

  @override
  String toString() =>
      'JourneyTrackingRefreshRequested(ticketNumber: $ticketNumber, hasGuestMobile: ${guestMobile != null && guestMobile!.trim().isNotEmpty}, languageCode: $languageCode)';
}

/// Advances the authenticated owner's booking-level demo stage by one step in
/// the Direct or Transit sequence, guarded by [expectedStage].
class JourneyTrackingAdvanceStageRequested extends JourneyTrackingEvent {
  const JourneyTrackingAdvanceStageRequested({
    this.ticketNumber,
    this.expectedStage,
    this.languageCode,
  });

  final String? ticketNumber;
  final DemoTrackingStage? expectedStage;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    expectedStage,
    languageCode,
  ];
}

/// Simulates a +15 minute demo delay on the active leg (or Leg 2 during
/// transfer waiting) for an eligible authenticated owner, guarded by
/// [expectedStage] and [expectedTotalDelayMinutes].
class JourneyTrackingDelaySimulated extends JourneyTrackingEvent {
  const JourneyTrackingDelaySimulated({
    this.ticketNumber,
    this.expectedStage,
    this.expectedTotalDelayMinutes,
    this.languageCode,
  });

  final String? ticketNumber;
  final DemoTrackingStage? expectedStage;
  final int? expectedTotalDelayMinutes;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    expectedStage,
    expectedTotalDelayMinutes,
    languageCode,
  ];
}

/// Resets demo tracking stage and delay back to `scheduled` (`0` delay) for
/// an eligible authenticated owner without altering booking or ticket records.
class JourneyTrackingResetRequested extends JourneyTrackingEvent {
  const JourneyTrackingResetRequested({
    this.ticketNumber,
    this.languageCode,
  });

  final String? ticketNumber;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[ticketNumber, languageCode];
}

/// Internal notification emitted when [SessionBloc] identity or
/// authentication state changes.
class JourneyTrackingSessionChanged extends JourneyTrackingEvent {
  const JourneyTrackingSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
