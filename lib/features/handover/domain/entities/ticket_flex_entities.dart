import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/domain/services/ticket_flex_eligibility_validator.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

/// Manual Demo Operator decision values (`D6`).
enum DemoOperatorFlexDecision { approve, reject }

/// Sender-scoped Ticket Flex eligibility & demo revenue split preview (`D4`,
/// `D5`, `D7B`).
class TicketFlexEligibilityEntity extends Equatable {
  const TicketFlexEligibilityEntity({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.bookingType,
    required this.ticketStatus,
    required this.bookingStatus,
    required this.isEligible,
    required this.originalTicketPriceMinor,
    required this.operatorName,
    required this.busName,
    required this.originName,
    required this.destinationName,
    required this.seatNumber,
    required this.departureAt,
    required this.exchangeCutoffMinutes,
    this.cutoffDeadlineAt,
    this.revenueSplitPreview,
    this.ineligibilityReason,
    this.activeRequestStatus,
  });

  final String ticketNumber;
  final String bookingNumber;
  final BookingType bookingType;
  final TicketStatus ticketStatus;
  final BookingStatus bookingStatus;
  final bool isEligible;
  final int originalTicketPriceMinor;
  final String operatorName;
  final String busName;
  final String originName;
  final String destinationName;
  final String seatNumber;
  final DateTime departureAt;
  final int exchangeCutoffMinutes;
  final DateTime? cutoffDeadlineAt;
  final TicketFlexRevenueSplit? revenueSplitPreview;
  final TicketFlexIneligibilityReason? ineligibilityReason;
  final TicketFlexStatus? activeRequestStatus;

  String get routeSummary => '$originName → $destinationName';

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    bookingNumber,
    bookingType,
    ticketStatus,
    bookingStatus,
    isEligible,
    originalTicketPriceMinor,
    operatorName,
    busName,
    originName,
    destinationName,
    seatNumber,
    departureAt,
    exchangeCutoffMinutes,
    cutoffDeadlineAt,
    revenueSplitPreview,
    ineligibilityReason,
    activeRequestStatus,
  ];
}

/// Sender-safe projection of a Ticket Flex request and history item (`D7A`).
///
/// Intentionally excludes replacement ticket IDs, replacement ticket numbers,
/// QR tokens/hashes, and receiver account secrets.
class SenderTicketFlexRequestEntity extends Equatable {
  const SenderTicketFlexRequestEntity({
    required this.requestId,
    required this.originalTicketNumber,
    required this.bookingNumber,
    required this.receiverNameSnapshot,
    required this.receiverMobileSnapshot,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.operatorName,
    required this.busName,
    required this.originName,
    required this.destinationName,
    required this.seatNumber,
    required this.departureAt,
    required this.originalTicketPriceMinor,
    this.optionalMessage,
    this.completedSplit,
    this.completedAt,
  });

  final String requestId;
  final String originalTicketNumber;
  final String bookingNumber;
  final String receiverNameSnapshot;
  final String receiverMobileSnapshot;
  final String? optionalMessage;
  final TicketFlexStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String operatorName;
  final String busName;
  final String originName;
  final String destinationName;
  final String seatNumber;
  final DateTime departureAt;
  final int originalTicketPriceMinor;

  /// Non-null only when [status] is [TicketFlexStatus.completed].
  final TicketFlexRevenueSplit? completedSplit;
  final DateTime? completedAt;

  String get routeSummary => '$originName → $destinationName';

  bool get canSenderCancel =>
      status == TicketFlexStatus.pending || status == TicketFlexStatus.approved;

  @override
  List<Object?> get props => <Object?>[
    requestId,
    originalTicketNumber,
    bookingNumber,
    receiverNameSnapshot,
    receiverMobileSnapshot,
    optionalMessage,
    status,
    createdAt,
    updatedAt,
    operatorName,
    busName,
    originName,
    destinationName,
    seatNumber,
    departureAt,
    originalTicketPriceMinor,
    completedSplit,
    completedAt,
  ];
}

/// Receiver-safe projection of an incoming or historical Ticket Flex request
/// (`D6`, `D7B`).
///
/// Never exposes sender-only payment methods, booking totals, unrelated booking
/// passengers, or QR secrets. [replacementTicketNumber] is only populated when
/// [status] is [TicketFlexStatus.completed] for the authorized receiver.
class ReceiverTicketFlexRequestEntity extends Equatable {
  const ReceiverTicketFlexRequestEntity({
    required this.requestId,
    required this.senderDisplayName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.operatorName,
    required this.busName,
    required this.originName,
    required this.destinationName,
    required this.seatNumber,
    required this.departureAt,
    required this.arrivalAt,
    required this.originalTicketPriceMinor,
    required this.revenueSplitPreview,
    this.optionalMessage,
    this.replacementTicketNumber,
    this.completedAt,
  });

  final String requestId;
  final String senderDisplayName;
  final String? optionalMessage;
  final TicketFlexStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String operatorName;
  final String busName;
  final String originName;
  final String destinationName;
  final String seatNumber;
  final DateTime departureAt;
  final DateTime arrivalAt;
  final int originalTicketPriceMinor;
  final TicketFlexRevenueSplit revenueSplitPreview;

  /// Exclusively populated for the authorized receiver after completion (`D7B`).
  final String? replacementTicketNumber;
  final DateTime? completedAt;

  String get routeSummary => '$originName → $destinationName';

  bool get canReceiverRespond => status == TicketFlexStatus.approved;

  @override
  List<Object?> get props => <Object?>[
    requestId,
    senderDisplayName,
    optionalMessage,
    status,
    createdAt,
    updatedAt,
    operatorName,
    busName,
    originName,
    destinationName,
    seatNumber,
    departureAt,
    arrivalAt,
    originalTicketPriceMinor,
    revenueSplitPreview,
    replacementTicketNumber,
    completedAt,
  ];
}

/// Exclusive receiver result returned after atomically accepting an approved
/// Ticket Flex request (`D7B`).
class ReceiverAcceptTicketFlexResultEntity extends Equatable {
  const ReceiverAcceptTicketFlexResultEntity({
    required this.requestId,
    required this.replacementTicketNumber,
    required this.bookingNumber,
    required this.operatorName,
    required this.busName,
    required this.originName,
    required this.destinationName,
    required this.seatNumber,
    required this.departureAt,
    required this.arrivalAt,
    required this.originalTicketPriceMinor,
    required this.revenueSplit,
    required this.completedAt,
  });

  final String requestId;
  final String replacementTicketNumber;
  final String bookingNumber;
  final String operatorName;
  final String busName;
  final String originName;
  final String destinationName;
  final String seatNumber;
  final DateTime departureAt;
  final DateTime arrivalAt;
  final int originalTicketPriceMinor;
  final TicketFlexRevenueSplit revenueSplit;
  final DateTime completedAt;

  /// Enforced business invariant (`D7B`): replacement tickets cannot be
  /// cancelled normally or transferred again via Ticket Flex.
  bool get canCancelOrTransferAgain => false;

  String get routeSummary => '$originName → $destinationName';

  @override
  List<Object?> get props => <Object?>[
    requestId,
    replacementTicketNumber,
    bookingNumber,
    operatorName,
    busName,
    originName,
    destinationName,
    seatNumber,
    departureAt,
    arrivalAt,
    originalTicketPriceMinor,
    revenueSplit,
    completedAt,
  ];
}

/// Safe outcome returned after the receiver declines an approved request.
class ReceiverDeclineTicketFlexResultEntity extends Equatable {
  const ReceiverDeclineTicketFlexResultEntity({
    required this.requestId,
    required this.status,
    required this.updatedAt,
  });

  final String requestId;
  final TicketFlexStatus status;
  final DateTime updatedAt;

  @override
  List<Object?> get props => <Object?>[requestId, status, updatedAt];
}

/// Demo Operator review summary (`D6`, Settings -> Demo Operator).
///
/// Contains only safe request details needed for simulated operator approval or
/// rejection without exposing QR secrets or account credentials.
class DemoOperatorFlexRequestEntity extends Equatable {
  const DemoOperatorFlexRequestEntity({
    required this.requestId,
    required this.originalTicketNumber,
    required this.senderDisplayName,
    required this.receiverNameSnapshot,
    required this.receiverMobileSnapshot,
    required this.operatorName,
    required this.busName,
    required this.originName,
    required this.destinationName,
    required this.seatNumber,
    required this.departureAt,
    required this.cutoffDeadlineAt,
    required this.originalTicketPriceMinor,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.optionalMessage,
  });

  final String requestId;
  final String originalTicketNumber;
  final String senderDisplayName;
  final String receiverNameSnapshot;
  final String receiverMobileSnapshot;
  final String? optionalMessage;
  final String operatorName;
  final String busName;
  final String originName;
  final String destinationName;
  final String seatNumber;
  final DateTime departureAt;
  final DateTime cutoffDeadlineAt;
  final int originalTicketPriceMinor;
  final TicketFlexStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get routeSummary => '$originName → $destinationName';

  @override
  List<Object?> get props => <Object?>[
    requestId,
    originalTicketNumber,
    senderDisplayName,
    receiverNameSnapshot,
    receiverMobileSnapshot,
    optionalMessage,
    operatorName,
    busName,
    originName,
    destinationName,
    seatNumber,
    departureAt,
    cutoffDeadlineAt,
    originalTicketPriceMinor,
    status,
    createdAt,
    updatedAt,
  ];
}

/// Outcome returned by Demo Operator Approve / Reject action (`D6`).
class DemoOperatorFlexDecisionEntity extends Equatable {
  const DemoOperatorFlexDecisionEntity({
    required this.requestId,
    required this.status,
    required this.updatedAt,
  });

  final String requestId;
  final TicketFlexStatus status;
  final DateTime updatedAt;

  @override
  List<Object?> get props => <Object?>[requestId, status, updatedAt];
}
