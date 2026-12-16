import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

/// Specific domain reason why a ticket cannot currently be cancelled.
enum CancellationIneligibilityReason {
  ticketNotIssued,
  alreadyCancelled,
  bookingNotActive,
  activeTicketFlexRequest,
  transferredReplacementTicket,
  departurePassed,
  missingLegs,
}

/// Validated operator cancellation policy percentages (`PD-B12`).
class TicketCancellationPolicyConfig extends Equatable {
  const TicketCancellationPolicyConfig({
    this.fullRefundMinHours = 24,
    this.partialRefundMinHours = 6,
    this.fullRefundPercentage = 100,
    this.partialRefundPercentage = 75,
    this.lateCancelPercentage = 0,
  });

  final int fullRefundMinHours;
  final int partialRefundMinHours;
  final int fullRefundPercentage;
  final int partialRefundPercentage;
  final int lateCancelPercentage;

  @override
  List<Object?> get props => <Object?>[
    fullRefundMinHours,
    partialRefundMinHours,
    fullRefundPercentage,
    partialRefundPercentage,
    lateCancelPercentage,
  ];
}

/// Non-sensitive cancellation eligibility and policy preview (`D1`–`D4`, `D7B`).
///
/// Computed strictly from domain policy rules and current [IBookingClock] time.
/// Serves presentation preview only; transactional cancellation re-validates
/// every condition atomically inside SQLite.
class CancellationPreviewEntity extends Equatable {
  const CancellationPreviewEntity({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.bookingType,
    required this.ticketStatus,
    required this.bookingStatus,
    required this.originalTicketPriceMinor,
    required this.leg1DepartureAt,
    required this.evaluatedAt,
    required this.isEligible,
    required this.policyConfig,
    required this.affectedLegCount,
    this.ineligibilityReason,
    this.refundPercentage,
    this.estimatedRefundAmountMinor,
    this.initialRefundStatus,
  });

  final String ticketNumber;
  final String bookingNumber;
  final BookingType bookingType;
  final TicketStatus ticketStatus;
  final BookingStatus bookingStatus;
  final int originalTicketPriceMinor;
  final DateTime leg1DepartureAt;
  final DateTime evaluatedAt;
  final bool isEligible;
  final TicketCancellationPolicyConfig policyConfig;
  final int affectedLegCount;
  final CancellationIneligibilityReason? ineligibilityReason;
  final int? refundPercentage;
  final int? estimatedRefundAmountMinor;
  final TicketRefundStatus? initialRefundStatus;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    bookingNumber,
    bookingType,
    ticketStatus,
    bookingStatus,
    originalTicketPriceMinor,
    leg1DepartureAt,
    evaluatedAt,
    isEligible,
    policyConfig,
    affectedLegCount,
    ineligibilityReason,
    refundPercentage,
    estimatedRefundAmountMinor,
    initialRefundStatus,
  ];
}

/// Non-sensitive summary returned after an authenticated ticket cancellation.
class CancelTicketResultEntity extends Equatable {
  const CancelTicketResultEntity({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.ticketStatus,
    required this.bookingStatus,
    required this.bookingPaymentStatus,
    required this.refundPercentage,
    required this.refundAmountMinor,
    required this.refundStatus,
    required this.cancelledAt,
    required this.cancelledLegCount,
    this.reason,
  });

  final String ticketNumber;
  final String bookingNumber;
  final TicketStatus ticketStatus;
  final BookingStatus bookingStatus;
  final BookingPaymentStatus bookingPaymentStatus;
  final int refundPercentage;
  final int refundAmountMinor;
  final TicketRefundStatus refundStatus;
  final DateTime cancelledAt;
  final int cancelledLegCount;
  final String? reason;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    bookingNumber,
    ticketStatus,
    bookingStatus,
    bookingPaymentStatus,
    refundPercentage,
    refundAmountMinor,
    refundStatus,
    cancelledAt,
    cancelledLegCount,
    reason,
  ];
}

/// Non-sensitive summary returned after manual `Simulate Demo Refund Completion`.
class DemoRefundCompletionResultEntity extends Equatable {
  const DemoRefundCompletionResultEntity({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.refundPercentage,
    required this.refundAmountMinor,
    required this.refundStatus,
    required this.bookingPaymentStatus,
    required this.bookingCompletedRefundMinor,
    required this.bookingOriginalPaidMinor,
    required this.cancelledAt,
    required this.completedAt,
  });

  final String ticketNumber;
  final String bookingNumber;
  final int refundPercentage;
  final int refundAmountMinor;
  final TicketRefundStatus refundStatus;
  final BookingPaymentStatus bookingPaymentStatus;
  final int bookingCompletedRefundMinor;
  final int bookingOriginalPaidMinor;
  final DateTime cancelledAt;
  final DateTime completedAt;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    bookingNumber,
    refundPercentage,
    refundAmountMinor,
    refundStatus,
    bookingPaymentStatus,
    bookingCompletedRefundMinor,
    bookingOriginalPaidMinor,
    cancelledAt,
    completedAt,
  ];
}

/// Authenticated route arguments for `RoutePath.cancelTicket`.
///
/// Contains only the target [ticketNumber]; owner identity is always resolved
/// serverlessly inside [SessionBloc] and the cancellation usecase boundary.
class CancelTicketArgs extends Equatable {
  const CancelTicketArgs({required this.ticketNumber});

  final String ticketNumber;

  bool get isValid => ticketNumber.trim().isNotEmpty;

  @override
  List<Object?> get props => <Object?>[ticketNumber];
}

/// Authenticated route arguments for `RoutePath.refundStatus`.
///
/// Contains only the target [ticketNumber]; owner identity is always resolved
/// inside [SessionBloc] and the ticket details / refund usecase boundaries.
class RefundStatusArgs extends Equatable {
  const RefundStatusArgs({required this.ticketNumber});

  final String ticketNumber;

  bool get isValid => ticketNumber.trim().isNotEmpty;

  @override
  List<Object?> get props => <Object?>[ticketNumber];
}
