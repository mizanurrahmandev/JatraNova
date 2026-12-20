import 'package:intl/intl.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/bus_type_l10n.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Localization and visual badge tone mapper for Journey Tracking UI (`Step 3`).
abstract final class JourneyTrackingL10nMapper {
  static String formatNumber(int value, String localeCode) =>
      NumberFormat('#,##0', localeCode).format(value);

  static String formatDelayBadge(
    AppLocalizations l10n,
    int delayMinutes,
    String localeCode,
  ) {
    if (delayMinutes <= 0) {
      return l10n.onScheduleLabel;
    }
    return l10n.simulatedDelayMinutesValue(formatNumber(delayMinutes, localeCode));
  }

  static String formatDateTime(DateTime? utcDateTime, String localeCode) {
    if (utcDateTime == null) {
      return '--';
    }
    final localOrWall = utcDateTime;
    final dateFmt = DateFormat('EEE, d MMM y', localeCode);
    final timeFmt = DateFormat.jm(localeCode);
    return '${dateFmt.format(localOrWall)} • ${timeFmt.format(localOrWall)}';
  }

  static String formatDate(DateTime? utcDateTime, String localeCode) {
    if (utcDateTime == null) {
      return '--';
    }
    return DateFormat('EEE, d MMM y', localeCode).format(utcDateTime);
  }

  static String formatTime(DateTime? utcDateTime, String localeCode) {
    if (utcDateTime == null) {
      return '--';
    }
    return DateFormat.jm(localeCode).format(utcDateTime);
  }

  static String resolveBusType(AppLocalizations l10n, String busType) =>
      BusTypeL10n.resolve(l10n, busType);

  static String stageLabel(AppLocalizations l10n, DemoTrackingStage stage) {
    return switch (stage) {
      DemoTrackingStage.scheduled => l10n.trackingStageScheduled,
      DemoTrackingStage.boarding => l10n.trackingStageBoarding,
      DemoTrackingStage.departed => l10n.trackingStageDeparted,
      DemoTrackingStage.inTransit => l10n.trackingStageInTransit,
      DemoTrackingStage.approachingNextStop => l10n.trackingStageApproachingNextStop,
      DemoTrackingStage.arrivedAtTransferPoint =>
        l10n.trackingStageArrivedAtTransferPoint,
      DemoTrackingStage.transferWaiting => l10n.trackingStageTransferWaiting,
      DemoTrackingStage.leg2Boarding => l10n.trackingStageLeg2Boarding,
      DemoTrackingStage.leg2Departed => l10n.trackingStageLeg2Departed,
      DemoTrackingStage.leg2InTransit => l10n.trackingStageLeg2InTransit,
      DemoTrackingStage.approachingDestination =>
        l10n.trackingStageApproachingDestination,
      DemoTrackingStage.completed => l10n.trackingStageCompleted,
      DemoTrackingStage.delayed => l10n.trackingStageDelayed,
      DemoTrackingStage.unavailable => l10n.trackingStageUnavailable,
    };
  }

  static String legStageLabel(
    AppLocalizations l10n,
    TrackingLegStage stage, {
    required bool isLeg2,
    required bool isPausedOnDelay,
  }) {
    if (isPausedOnDelay) {
      return l10n.trackingStageDelayed;
    }
    return switch (stage) {
      TrackingLegStage.scheduled => l10n.trackingStageScheduled,
      TrackingLegStage.boarding =>
        isLeg2 ? l10n.trackingStageLeg2Boarding : l10n.trackingStageBoarding,
      TrackingLegStage.departed =>
        isLeg2 ? l10n.trackingStageLeg2Departed : l10n.trackingStageDeparted,
      TrackingLegStage.inTransit =>
        isLeg2 ? l10n.trackingStageLeg2InTransit : l10n.trackingStageInTransit,
      TrackingLegStage.approachingNextStop =>
        l10n.trackingStageApproachingNextStop,
      TrackingLegStage.arrivedAtTransferPoint =>
        l10n.trackingStageArrivedAtTransferPoint,
      TrackingLegStage.transferWaiting => l10n.trackingStageTransferWaiting,
      TrackingLegStage.approachingDestination =>
        l10n.trackingStageApproachingDestination,
      TrackingLegStage.completed => l10n.trackingStageCompleted,
    };
  }

  static AppBadgeTone stageTone(DemoTrackingStage stage) {
    return switch (stage) {
      DemoTrackingStage.completed => AppBadgeTone.success,
      DemoTrackingStage.delayed => AppBadgeTone.warning,
      DemoTrackingStage.unavailable => AppBadgeTone.error,
      DemoTrackingStage.scheduled => AppBadgeTone.neutral,
      _ => AppBadgeTone.info,
    };
  }

  static String mutationSuccessMessage(
    AppLocalizations l10n,
    JourneyTrackingMutationType? type,
  ) {
    return switch (type) {
      JourneyTrackingMutationType.advanceStage =>
        l10n.trackingAdvanceSuccessNotice,
      JourneyTrackingMutationType.simulateDelay =>
        l10n.trackingDelaySuccessNotice,
      JourneyTrackingMutationType.resetTracking =>
        l10n.trackingResetSuccessNotice,
      null => l10n.trackingAdvanceSuccessNotice,
    };
  }

  static String unavailableMessage(
    AppLocalizations l10n,
    TrackingIneligibilityReason? reason,
  ) {
    return switch (reason) {
      TrackingIneligibilityReason.ticketCancelled =>
        l10n.trackingUnavailableCancelled,
      TrackingIneligibilityReason.ticketRevokedExchanged =>
        l10n.trackingUnavailableRevoked,
      TrackingIneligibilityReason.ticketExpired ||
      TrackingIneligibilityReason.ticketAlreadyUsed =>
        l10n.trackingUnavailableExpiredOrUsed,
      _ => l10n.trackingUnavailableSubtitle,
    };
  }

  static String failureMessage(
    AppLocalizations l10n,
    FailureType? failureType,
    String? failureCode,
  ) {
    if (failureCode == 'guest_mutation_forbidden') {
      return l10n.trackingGuestMutationForbidden;
    }
    if (failureCode == 'stale_tracking_stage' ||
        failureCode == 'stale_tracking_delay') {
      return l10n.trackingStaleConflictError;
    }
    return switch (failureType) {
      FailureType.database => l10n.errorDatabase,
      FailureType.notFound => l10n.trackingUnavailableSubtitle,
      FailureType.validation => l10n.errorValidation,
      FailureType.conflict => l10n.errorConflict,
      FailureType.notEligible => l10n.errorNotEligible,
      FailureType.unauthorized => l10n.errorUnauthorized,
      FailureType.holdExpired => l10n.errorHoldExpired,
      FailureType.unknown || null => l10n.errorGeneric,
    };
  }
}
