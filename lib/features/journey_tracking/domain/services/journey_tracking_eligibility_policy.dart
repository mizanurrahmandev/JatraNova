import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/my_ticket_classifier.dart';

/// Pure-Dart domain policy determining whether an authenticated owner or a
/// verified guest lookup may track a Master E-Ticket, and whether manual demo
/// simulation controls are permitted.
abstract final class JourneyTrackingEligibilityPolicy {
  static JourneyTrackingEligibilityResult evaluate({
    required JourneyTrackingTicketSnapshot snapshot,
    String? authenticatedUserId,
    String? guestNormalizedMobile,
    bool requireMutationAccess = false,
  }) {
    final trimmedUserId = authenticatedUserId?.trim();
    final trimmedGuestMobile = guestNormalizedMobile?.trim();

    final isAuthenticated =
        trimmedUserId != null && trimmedUserId.isNotEmpty;
    final hasGuestMobile =
        trimmedGuestMobile != null && trimmedGuestMobile.isNotEmpty;

    if (!isAuthenticated && !hasGuestMobile) {
      return const JourneyTrackingEligibilityResult.ineligible(
        TrackingIneligibilityReason
            .authenticationOrGuestVerificationRequired,
      );
    }

    final isGuest = !isAuthenticated;
    if (requireMutationAccess && isGuest) {
      return const JourneyTrackingEligibilityResult.ineligible(
        TrackingIneligibilityReason.guestMutationForbidden,
        isGuestReadOnly: true,
      );
    }

    if (isAuthenticated) {
      final ownerId = snapshot.ticketOwnerUserId?.trim();
      if (ownerId == null || ownerId != trimmedUserId) {
        return const JourneyTrackingEligibilityResult.ineligible(
          TrackingIneligibilityReason.unauthorizedAccess,
        );
      }
    } else {
      final canonicalInputMobile =
          AuthInputNormalizer.normalizeBangladeshMobile(trimmedGuestMobile!);
      final canonicalHolderMobile =
          AuthInputNormalizer.normalizeBangladeshMobile(
            snapshot.ticketHolderMobileCanonical,
          ) ??
          snapshot.ticketHolderMobileCanonical.trim();

      if (canonicalInputMobile == null ||
          canonicalInputMobile != canonicalHolderMobile) {
        return const JourneyTrackingEligibilityResult.ineligible(
          TrackingIneligibilityReason.invalidGuestLookup,
          isGuestReadOnly: true,
        );
      }
    }

    switch (snapshot.ticketStatus) {
      case TicketStatus.revokedExchanged:
        return JourneyTrackingEligibilityResult.ineligible(
          TrackingIneligibilityReason.ticketRevokedExchanged,
          isGuestReadOnly: isGuest,
        );
      case TicketStatus.cancelled:
        return JourneyTrackingEligibilityResult.ineligible(
          TrackingIneligibilityReason.ticketCancelled,
          isGuestReadOnly: isGuest,
        );
      case TicketStatus.invalidated:
        return JourneyTrackingEligibilityResult.ineligible(
          TrackingIneligibilityReason.ticketInvalidated,
          isGuestReadOnly: isGuest,
        );
      case TicketStatus.expired:
        return JourneyTrackingEligibilityResult.ineligible(
          TrackingIneligibilityReason.ticketExpired,
          isGuestReadOnly: isGuest,
        );
      case TicketStatus.used:
      case TicketStatus.partiallyUsed:
        return JourneyTrackingEligibilityResult.ineligible(
          TrackingIneligibilityReason.ticketAlreadyUsed,
          isGuestReadOnly: isGuest,
        );
      case TicketStatus.issued:
        break;
    }

    if (!MyTicketClassifier.isBookingStatusActive(snapshot.bookingStatus)) {
      return JourneyTrackingEligibilityResult.ineligible(
        TrackingIneligibilityReason.bookingNotConfirmed,
        isGuestReadOnly: isGuest,
      );
    }

    final legValidationReason = _validateLegs(snapshot);
    if (legValidationReason != null) {
      return JourneyTrackingEligibilityResult.ineligible(
        legValidationReason,
        isGuestReadOnly: isGuest,
      );
    }

    return JourneyTrackingEligibilityResult.eligible(
      isGuestReadOnly: isGuest,
    );
  }

  static TrackingIneligibilityReason? _validateLegs(
    JourneyTrackingTicketSnapshot snapshot,
  ) {
    final legs = List<JourneyTrackingLegInput>.from(snapshot.legs)
      ..sort((a, b) => a.legOrder.compareTo(b.legOrder));

    if (snapshot.bookingType == BookingType.direct) {
      if (legs.length != 1 || legs.first.legOrder != 1) {
        return TrackingIneligibilityReason.invalidJourneyLegs;
      }
    } else {
      if (legs.length != 2 ||
          legs[0].legOrder != 1 ||
          legs[1].legOrder != 2) {
        return TrackingIneligibilityReason.invalidJourneyLegs;
      }
      if (legs[0].operatorId.trim().isEmpty ||
          legs[0].operatorId != legs[1].operatorId) {
        return TrackingIneligibilityReason.invalidJourneyLegs;
      }
      final transferPoint =
          legs[0].transferPoint?.trim().isNotEmpty == true
          ? legs[0].transferPoint!.trim()
          : legs[1].transferPoint?.trim();
      if (transferPoint == null || transferPoint.isEmpty) {
        return TrackingIneligibilityReason.invalidJourneyLegs;
      }
      if (legs[1].departureAtUtcMs < legs[0].arrivalAtUtcMs) {
        return TrackingIneligibilityReason.missingScheduleData;
      }
    }

    final allLegsCancelled = legs.every(
      (leg) => leg.boardingStatus == TicketLegBoardingStatus.cancelled,
    );
    if (allLegsCancelled) {
      return TrackingIneligibilityReason.ticketCancelled;
    }

    final allLegsInvalidated = legs.every(
      (leg) => leg.boardingStatus == TicketLegBoardingStatus.invalidated,
    );
    if (allLegsInvalidated) {
      return TrackingIneligibilityReason.ticketInvalidated;
    }

    final hasNonActiveLeg = legs.any(
      (leg) =>
          leg.boardingStatus == TicketLegBoardingStatus.cancelled ||
          leg.boardingStatus == TicketLegBoardingStatus.invalidated,
    );
    if (hasNonActiveLeg) {
      return TrackingIneligibilityReason.invalidJourneyLegs;
    }

    for (final leg in legs) {
      if (leg.originName.trim().isEmpty ||
          leg.destinationName.trim().isEmpty ||
          leg.boardingPoint.trim().isEmpty ||
          leg.dropOffPoint.trim().isEmpty ||
          leg.departureAtUtcMs <= 0 ||
          leg.arrivalAtUtcMs <= leg.departureAtUtcMs ||
          leg.demoDelayMinutes < 0) {
        return TrackingIneligibilityReason.missingScheduleData;
      }
    }

    return null;
  }
}
