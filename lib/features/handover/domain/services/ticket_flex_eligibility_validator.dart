import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

/// Stable domain reasons explaining why a ticket cannot use Ticket Flex.
enum TicketFlexIneligibilityReason {
  unauthenticatedOwner,
  guestBookingNotAllowed,
  connectingJourneyExcluded,
  ticketNotIssued,
  bookingNotActive,
  ticketAlreadyCancelled,
  transferredReplacementTicket,
  activeRequestAlreadyExists,
  invalidLegs,
  operatorExchangeDisabled,
  invalidCutoffPolicy,
  cutoffPassed,
}

/// Authoritative domain inputs required to evaluate Ticket Flex eligibility
/// without touching SQLite, UI, or `DateTime.now()`.
class TicketFlexEligibilityInput extends Equatable {
  const TicketFlexEligibilityInput({
    required this.actingUserId,
    required this.ticketOwnerUserId,
    required this.bookingUserId,
    required this.bookingType,
    required this.bookingStatus,
    required this.ticketStatus,
    required this.hasExistingCancellation,
    required this.isTransferredReplacementTicket,
    required this.hasActiveFlexRequest,
    required this.legCount,
    required this.leg1Order,
    required this.leg1BoardingStatus,
    required this.operatorAllowsExchange,
    required this.exchangeCutoffMinutes,
    required this.leg1DepartureAtUtcMs,
    required this.nowUtcMs,
  });

  final String actingUserId;
  final String? ticketOwnerUserId;
  final String? bookingUserId;
  final BookingType bookingType;
  final BookingStatus bookingStatus;
  final TicketStatus ticketStatus;
  final bool hasExistingCancellation;
  final bool isTransferredReplacementTicket;
  final bool hasActiveFlexRequest;
  final int legCount;
  final int? leg1Order;
  final TicketLegBoardingStatus? leg1BoardingStatus;
  final bool operatorAllowsExchange;
  final int exchangeCutoffMinutes;
  final int leg1DepartureAtUtcMs;
  final int nowUtcMs;

  @override
  List<Object?> get props => <Object?>[
    actingUserId,
    ticketOwnerUserId,
    bookingUserId,
    bookingType,
    bookingStatus,
    ticketStatus,
    hasExistingCancellation,
    isTransferredReplacementTicket,
    hasActiveFlexRequest,
    legCount,
    leg1Order,
    leg1BoardingStatus,
    operatorAllowsExchange,
    exchangeCutoffMinutes,
    leg1DepartureAtUtcMs,
    nowUtcMs,
  ];
}

/// Pure domain outcome of [TicketFlexEligibilityValidator.evaluate].
class TicketFlexEligibilityEvaluation extends Equatable {
  const TicketFlexEligibilityEvaluation.eligible({
    required this.cutoffDeadlineUtcMs,
  }) : isEligible = true,
       ineligibilityReason = null;

  const TicketFlexEligibilityEvaluation.ineligible({
    required TicketFlexIneligibilityReason reason,
    this.cutoffDeadlineUtcMs,
  }) : isEligible = false,
       ineligibilityReason = reason;

  final bool isEligible;
  final TicketFlexIneligibilityReason? ineligibilityReason;
  final int? cutoffDeadlineUtcMs;

  @override
  List<Object?> get props => <Object?>[
    isEligible,
    ineligibilityReason,
    cutoffDeadlineUtcMs,
  ];
}

/// Pure-Dart domain validator for Ticket Flex eligibility (`D4`, `D5`, `D7B`,
/// `Project Flow §9.3`).
abstract final class TicketFlexEligibilityValidator {
  static const int msPerMinute = 60 * 1000;
  static const int _maxSafeInt = 0x7FFFFFFFFFFFFFFF;
  static const int _minSafeInt = -0x7FFFFFFFFFFFFFFF - 1;

  /// Maximum cutoff minutes convertible to milliseconds without signed 64-bit
  /// multiplication overflow.
  static const int maxSupportedCutoffMinutes = _maxSafeInt ~/ msPerMinute;

  /// Evaluates all domain eligibility and cutoff rules from [input].
  ///
  /// The request is eligible only when `nowUtcMs < cutoffDeadlineUtcMs`, where
  /// `cutoffDeadlineUtcMs = leg1DepartureAtUtcMs - (exchangeCutoffMinutes * 60000)`.
  static TicketFlexEligibilityEvaluation evaluate(
    TicketFlexEligibilityInput input,
  ) {
    final cutoffComputation = computeCutoffDeadlineUtcMs(
      departureAtUtcMs: input.leg1DepartureAtUtcMs,
      exchangeCutoffMinutes: input.exchangeCutoffMinutes,
    );

    final trimmedActor = input.actingUserId.trim();
    final trimmedOwner = input.ticketOwnerUserId?.trim();
    if (trimmedActor.isEmpty ||
        trimmedOwner == null ||
        trimmedOwner.isEmpty ||
        trimmedOwner != trimmedActor) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.unauthenticatedOwner,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    final trimmedBookingUser = input.bookingUserId?.trim();
    if (trimmedBookingUser == null || trimmedBookingUser.isEmpty) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.guestBookingNotAllowed,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    if (input.bookingType != BookingType.direct) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.connectingJourneyExcluded,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    if (input.hasExistingCancellation ||
        input.ticketStatus == TicketStatus.cancelled) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.ticketAlreadyCancelled,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    if (input.isTransferredReplacementTicket) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.transferredReplacementTicket,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    if (input.ticketStatus != TicketStatus.issued) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.ticketNotIssued,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    if (input.bookingStatus != BookingStatus.confirmed &&
        input.bookingStatus != BookingStatus.partiallyCancelled) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.bookingNotActive,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    if (input.hasActiveFlexRequest) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.activeRequestAlreadyExists,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    if (input.legCount != 1 ||
        input.leg1Order != 1 ||
        input.leg1BoardingStatus != TicketLegBoardingStatus.pending) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.invalidLegs,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    if (!input.operatorAllowsExchange) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.operatorExchangeDisabled,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    if (cutoffComputation == null) {
      return const TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.invalidCutoffPolicy,
      );
    }

    if (input.nowUtcMs >= cutoffComputation) {
      return TicketFlexEligibilityEvaluation.ineligible(
        reason: TicketFlexIneligibilityReason.cutoffPassed,
        cutoffDeadlineUtcMs: cutoffComputation,
      );
    }

    return TicketFlexEligibilityEvaluation.eligible(
      cutoffDeadlineUtcMs: cutoffComputation,
    );
  }

  /// Computes `departureAtUtcMs - (exchangeCutoffMinutes * 60000)` safely,
  /// returning `null` if [exchangeCutoffMinutes] is negative or subtraction
  /// overflows 64-bit signed integer bounds.
  static int? computeCutoffDeadlineUtcMs({
    required int departureAtUtcMs,
    required int exchangeCutoffMinutes,
  }) {
    if (exchangeCutoffMinutes < 0 ||
        exchangeCutoffMinutes > maxSupportedCutoffMinutes) {
      return null;
    }
    final cutoffMs = exchangeCutoffMinutes * msPerMinute;
    if (departureAtUtcMs < _minSafeInt + cutoffMs) {
      return null;
    }
    return departureAtUtcMs - cutoffMs;
  }
}
