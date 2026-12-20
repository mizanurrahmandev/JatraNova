import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_notification_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_state_machine.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/journey_tracking_auth_guard.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Pure detector mapping committed Journey Tracking mutations to the 5 approved
/// offline notification events (`Step 5`).
///
/// Booking-level event deduplication keys intentionally use `(ownerUserId,
/// bookingNumber, eventType, legOrder)` so multiple passenger tickets under the
/// same booking never emit duplicate notifications for one shared event.
abstract final class JourneyTrackingNotificationEventDetector {
  static JourneyTrackingNotificationRequest? detect({
    required JourneyTrackingNotificationTrigger trigger,
    required JourneyTrackingEntity entity,
    required String ownerUserId,
    required String languageCode,
  }) {
    final trimmedOwnerId = ownerUserId.trim();
    final trimmedTicket = entity.ticketNumber.trim();
    final trimmedBooking = entity.bookingNumber.trim();
    if (trimmedOwnerId.isEmpty ||
        trimmedTicket.isEmpty ||
        trimmedBooking.isEmpty ||
        entity.isReadOnly ||
        entity.isUnavailable ||
        entity.legs.isEmpty) {
      return null;
    }

    final normalizedLang = normalizeJourneyTrackingLanguageCode(languageCode);
    final l10n = lookupAppLocalizations(Locale(normalizedLang));

    switch (trigger) {
      case JourneyTrackingNotificationTrigger.stageAdvanced:
        return _detectStageTransition(
          entity: entity,
          ownerUserId: trimmedOwnerId,
          ticketNumber: trimmedTicket,
          bookingNumber: trimmedBooking,
          languageCode: normalizedLang,
          l10n: l10n,
        );
      case JourneyTrackingNotificationTrigger.delaySimulated:
        return _detectSimulatedDelay(
          entity: entity,
          ownerUserId: trimmedOwnerId,
          ticketNumber: trimmedTicket,
          bookingNumber: trimmedBooking,
          languageCode: normalizedLang,
          l10n: l10n,
        );
    }
  }

  static JourneyTrackingNotificationRequest? _detectStageTransition({
    required JourneyTrackingEntity entity,
    required String ownerUserId,
    required String ticketNumber,
    required String bookingNumber,
    required String languageCode,
    required AppLocalizations l10n,
  }) {
    final leg1 = entity.legs.first;
    final leg2 = entity.legs.length >= 2 ? entity.legs[1] : null;

    switch (entity.stage) {
      case DemoTrackingStage.departed:
        final legStr = _formatInt(1, languageCode);
        return _buildRequest(
          dedupKey: buildStageDedupKey(
            ownerUserId: ownerUserId,
            bookingNumber: bookingNumber,
            eventType: JourneyTrackingNotificationEventType.departure,
            legOrder: 1,
          ),
          ticketNumber: ticketNumber,
          bookingNumber: bookingNumber,
          ownerUserId: ownerUserId,
          legOrder: 1,
          eventType: JourneyTrackingNotificationEventType.departure,
          title: entity.isConnecting
              ? l10n.trackingNotifDepartedTransitTitle(legStr)
              : l10n.trackingNotifDepartedDirectTitle,
          body: entity.isConnecting
              ? l10n.trackingNotifDepartedTransitBody(
                  legStr,
                  leg1.originName,
                  leg1.destinationName,
                )
              : l10n.trackingNotifDepartedDirectBody(
                  leg1.originName,
                  leg1.destinationName,
                ),
          l10n: l10n,
        );

      case DemoTrackingStage.leg2Departed:
        if (!entity.isConnecting || leg2 == null) {
          return null;
        }
        final legStr = _formatInt(2, languageCode);
        return _buildRequest(
          dedupKey: buildStageDedupKey(
            ownerUserId: ownerUserId,
            bookingNumber: bookingNumber,
            eventType: JourneyTrackingNotificationEventType.departure,
            legOrder: 2,
          ),
          ticketNumber: ticketNumber,
          bookingNumber: bookingNumber,
          ownerUserId: ownerUserId,
          legOrder: 2,
          eventType: JourneyTrackingNotificationEventType.departure,
          title: l10n.trackingNotifDepartedTransitTitle(legStr),
          body: l10n.trackingNotifDepartedTransitBody(
            legStr,
            leg2.originName,
            leg2.destinationName,
          ),
          l10n: l10n,
        );

      case DemoTrackingStage.arrivedAtTransferPoint:
        if (!entity.isConnecting) {
          return null;
        }
        final hubName =
            leg1.transferPoint ??
            (entity.locationSnapshot.currentStopName.trim().isNotEmpty
                ? entity.locationSnapshot.currentStopName
                : leg1.destinationName);
        return _buildRequest(
          dedupKey: buildStageDedupKey(
            ownerUserId: ownerUserId,
            bookingNumber: bookingNumber,
            eventType: JourneyTrackingNotificationEventType.transferHubArrival,
            legOrder: 1,
          ),
          ticketNumber: ticketNumber,
          bookingNumber: bookingNumber,
          ownerUserId: ownerUserId,
          legOrder: 1,
          eventType: JourneyTrackingNotificationEventType.transferHubArrival,
          title: l10n.trackingNotifTransferArrivalTitle,
          body: l10n.trackingNotifTransferArrivalBody(hubName),
          l10n: l10n,
        );

      case DemoTrackingStage.leg2Boarding:
        if (!entity.isConnecting || leg2 == null) {
          return null;
        }
        return _buildRequest(
          dedupKey: buildStageDedupKey(
            ownerUserId: ownerUserId,
            bookingNumber: bookingNumber,
            eventType: JourneyTrackingNotificationEventType.leg2Boarding,
            legOrder: 2,
          ),
          ticketNumber: ticketNumber,
          bookingNumber: bookingNumber,
          ownerUserId: ownerUserId,
          legOrder: 2,
          eventType: JourneyTrackingNotificationEventType.leg2Boarding,
          title: l10n.trackingNotifLeg2BoardingTitle,
          body: l10n.trackingNotifLeg2BoardingBody(
            leg2.originName,
            leg2.destinationName,
          ),
          l10n: l10n,
        );

      case DemoTrackingStage.completed:
        final completedLegOrder = entity.isConnecting ? 2 : 1;
        final finalDestination = entity.legs.last.destinationName;
        return _buildRequest(
          dedupKey: buildStageDedupKey(
            ownerUserId: ownerUserId,
            bookingNumber: bookingNumber,
            eventType: JourneyTrackingNotificationEventType.journeyCompleted,
            legOrder: completedLegOrder,
          ),
          ticketNumber: ticketNumber,
          bookingNumber: bookingNumber,
          ownerUserId: ownerUserId,
          legOrder: completedLegOrder,
          eventType: JourneyTrackingNotificationEventType.journeyCompleted,
          title: l10n.trackingNotifCompletedTitle,
          body: l10n.trackingNotifCompletedBody(finalDestination),
          l10n: l10n,
        );

      default:
        return null;
    }
  }

  static JourneyTrackingNotificationRequest? _detectSimulatedDelay({
    required JourneyTrackingEntity entity,
    required String ownerUserId,
    required String ticketNumber,
    required String bookingNumber,
    required String languageCode,
    required AppLocalizations l10n,
  }) {
    if (entity.stage != DemoTrackingStage.delayed) {
      return null;
    }

    final leg1 = entity.legs.first;
    final leg2 = entity.legs.length >= 2 ? entity.legs[1] : null;
    final affectedLegOrder = _resolveDelayedLegOrder(entity);
    final delayStepStr = _formatInt(
      JourneyTrackingStateMachine.demoDelayStepMinutes,
      languageCode,
    );
    final finalDestination = entity.legs.last.destinationName;

    return _buildRequest(
      dedupKey: buildDelayDedupKey(
        ownerUserId: ownerUserId,
        bookingNumber: bookingNumber,
        legOrder: affectedLegOrder,
        leg1DelayMinutes: leg1.delayMinutes,
        leg2DelayMinutes: leg2?.delayMinutes ?? 0,
      ),
      ticketNumber: ticketNumber,
      bookingNumber: bookingNumber,
      ownerUserId: ownerUserId,
      legOrder: affectedLegOrder,
      eventType: JourneyTrackingNotificationEventType.simulatedDelay,
      title: l10n.trackingNotifDelayTitle,
      body: entity.isConnecting
          ? l10n.trackingNotifDelayTransitBody(
              delayStepStr,
              _formatInt(affectedLegOrder, languageCode),
            )
          : l10n.trackingNotifDelayDirectBody(
              delayStepStr,
              leg1.originName,
              finalDestination,
            ),
      l10n: l10n,
    );
  }

  static int _resolveDelayedLegOrder(JourneyTrackingEntity entity) {
    if (!entity.isConnecting || entity.legs.length < 2) {
      return 1;
    }
    final isTransferOrLeg2 =
        entity.activeLegOrder == 2 ||
        entity.underlyingActiveStage ==
            DemoTrackingStage.arrivedAtTransferPoint ||
        entity.underlyingActiveStage == DemoTrackingStage.transferWaiting ||
        entity.underlyingActiveStage == DemoTrackingStage.leg2Boarding ||
        entity.underlyingActiveStage == DemoTrackingStage.leg2Departed ||
        entity.underlyingActiveStage == DemoTrackingStage.leg2InTransit ||
        entity.underlyingActiveStage == DemoTrackingStage.approachingDestination;
    return isTransferOrLeg2 ? 2 : 1;
  }

  static String bookingScopePrefix({
    required String ownerUserId,
    required String bookingNumber,
  }) => 'jt|$ownerUserId|$bookingNumber|';

  static String buildStageDedupKey({
    required String ownerUserId,
    required String bookingNumber,
    required JourneyTrackingNotificationEventType eventType,
    required int legOrder,
  }) =>
      '${bookingScopePrefix(ownerUserId: ownerUserId, bookingNumber: bookingNumber)}${eventType.name}|leg_$legOrder';

  static String buildDelayDedupKey({
    required String ownerUserId,
    required String bookingNumber,
    required int legOrder,
    required int leg1DelayMinutes,
    required int leg2DelayMinutes,
  }) =>
      '${bookingScopePrefix(ownerUserId: ownerUserId, bookingNumber: bookingNumber)}${JourneyTrackingNotificationEventType.simulatedDelay.name}|leg_$legOrder|l1_${leg1DelayMinutes}_l2_$leg2DelayMinutes';

  static JourneyTrackingNotificationRequest _buildRequest({
    required String dedupKey,
    required String ticketNumber,
    required String bookingNumber,
    required String ownerUserId,
    required int legOrder,
    required JourneyTrackingNotificationEventType eventType,
    required String title,
    required String body,
    required AppLocalizations l10n,
  }) {
    return JourneyTrackingNotificationRequest(
      dedupKey: dedupKey,
      notificationId: _stableNotificationId(dedupKey),
      ticketNumber: ticketNumber,
      bookingNumber: bookingNumber,
      ownerUserId: ownerUserId,
      legOrder: legOrder,
      eventType: eventType,
      title: title,
      body: body,
      channelName: l10n.trackingNotifChannelName,
      channelDescription: l10n.trackingNotifChannelDescription,
    );
  }

  static String _formatInt(int value, String languageCode) =>
      NumberFormat('#,##0', languageCode).format(value);

  /// Deterministic 31-bit FNV-1a hash avoiding random or colliding IDs.
  static int _stableNotificationId(String key) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}
