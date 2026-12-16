import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

/// Booking-level payment lifecycle values from `bookings.payment_status`.
enum BookingPaymentStatus {
  pending,
  paid,
  partiallyRefundedDemo,
  refundedDemo,
}

/// Payment attempt outcome values from `demo_payments.status`.
enum DemoPaymentAttemptStatus { pending, success, failed, cancelled }

/// Refund lifecycle values from `ticket_cancellations.refund_status`.
enum TicketRefundStatus {
  refundPendingDemo,
  refundCompletedDemo,
  noRefundApplicable,
}

/// Non-PII Ticket Flex status derived from `ticket_exchange_requests.status`.
enum TicketFlexStatus {
  none,
  pending,
  approved,
  rejected,
  cancelled,
  declined,
  completed,
}

/// Outcome of loading Ticket Details for an authenticated owner or verified
/// guest lookup.
enum TicketDetailsLoadStatus { found, revokedExchanged, notFound }

/// Authoritative snapshot of the latest/settled `demo_payments` attempt for a
/// booking. Contains no idempotency keys or database UUIDs.
class TicketPaymentSummaryEntity extends Equatable {
  const TicketPaymentSummaryEntity({
    required this.method,
    required this.attemptStatus,
    required this.amountMinor,
    this.completedAt,
  });

  final DemoPaymentMethod method;
  final DemoPaymentAttemptStatus attemptStatus;
  final int amountMinor;
  final DateTime? completedAt;

  @override
  List<Object?> get props => <Object?>[
    method,
    attemptStatus,
    amountMinor,
    completedAt,
  ];
}

/// Authoritative snapshot of a stored `ticket_cancellations` row.
class TicketCancellationSummaryEntity extends Equatable {
  const TicketCancellationSummaryEntity({
    required this.refundPercentage,
    required this.refundAmountMinor,
    required this.refundStatus,
    required this.cancelledAt,
    this.reason,
  });

  final int refundPercentage;
  final int refundAmountMinor;
  final TicketRefundStatus refundStatus;
  final DateTime cancelledAt;
  final String? reason;

  @override
  List<Object?> get props => <Object?>[
    refundPercentage,
    refundAmountMinor,
    refundStatus,
    cancelledAt,
    reason,
  ];
}

/// Immutable domain aggregate for the authenticated/verified Ticket Details
/// view (`Phase 2.5 Step 2.5`).
///
/// Intentionally excludes SQLite UUIDs (`ticket_id`, `booking_id`,
/// `owner_user_id`), raw QR tokens, encrypted QR payloads, `token_hash`,
/// idempotency keys, and Ticket Flex receiver PII.
class TicketDetailsEntity extends Equatable {
  const TicketDetailsEntity({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.passengerGroupIndex,
    required this.ticketStatus,
    required this.bookingStatus,
    required this.bookingType,
    required this.bookingPaymentStatus,
    required this.originalTicketPriceMinor,
    required this.bookingTotalAmountMinor,
    required this.issuedAt,
    required this.bookingCreatedAt,
    required this.holderName,
    required this.holderMobile,
    this.holderEmail,
    required this.legs,
    required this.hasActiveQr,
    required this.canOpenETicket,
    required this.canExportPdf,
    this.ticketFlexStatus = TicketFlexStatus.none,
    this.isTransferredReplacementTicket = false,
    this.paymentSummary,
    this.cancellationSummary,
  });

  final String ticketNumber;
  final String bookingNumber;
  final int passengerGroupIndex;
  final TicketStatus ticketStatus;
  final BookingStatus bookingStatus;
  final BookingType bookingType;
  final BookingPaymentStatus bookingPaymentStatus;
  final int originalTicketPriceMinor;
  final int bookingTotalAmountMinor;
  final DateTime issuedAt;
  final DateTime bookingCreatedAt;
  final String holderName;
  final String holderMobile;
  final String? holderEmail;
  final List<GuestTicketLegEntity> legs;
  final bool hasActiveQr;
  final bool canOpenETicket;
  final bool canExportPdf;
  final TicketFlexStatus ticketFlexStatus;
  /// Safe boolean flag (`D7B`) indicating whether this ticket was issued as a
  /// Ticket Flex replacement (`ticket_exchange_history.new_ticket_id`) without
  /// exposing internal history rows or sender/receiver identifiers.
  final bool isTransferredReplacementTicket;
  final TicketPaymentSummaryEntity? paymentSummary;
  final TicketCancellationSummaryEntity? cancellationSummary;

  bool get isConnecting => bookingType == BookingType.connecting;

  /// Whether this ticket was revoked after a completed Ticket Flex transfer.
  bool get isRevokedFromTicketFlex =>
      ticketStatus == TicketStatus.revokedExchanged;

  String get originName => legs.isNotEmpty ? legs.first.originName : '';

  String get destinationName =>
      legs.isNotEmpty ? legs.last.destinationName : '';

  String get routeSummary =>
      legs.isEmpty ? '' : '$originName → $destinationName';

  DateTime? get departureAt =>
      legs.isNotEmpty ? legs.first.departureAt : null;

  DateTime? get arrivalAt => legs.isNotEmpty ? legs.last.arrivalAt : null;

  String get seatNumbersSummary =>
      legs.map((GuestTicketLegEntity leg) => leg.seatNumber).join(', ');

  String? get transferPoint =>
      isConnecting && legs.isNotEmpty ? legs.first.transferPoint : null;

  int? get bufferMinutes =>
      isConnecting && legs.isNotEmpty ? legs.first.bufferMinutes : null;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    bookingNumber,
    passengerGroupIndex,
    ticketStatus,
    bookingStatus,
    bookingType,
    bookingPaymentStatus,
    originalTicketPriceMinor,
    bookingTotalAmountMinor,
    issuedAt,
    bookingCreatedAt,
    holderName,
    holderMobile,
    holderEmail,
    legs,
    hasActiveQr,
    canOpenETicket,
    canExportPdf,
    ticketFlexStatus,
    isTransferredReplacementTicket,
    paymentSummary,
    cancellationSummary,
  ];
}

/// Typed outcome of loading [TicketDetailsEntity].
class TicketDetailsLoadResult extends Equatable {
  const TicketDetailsLoadResult._({required this.status, this.details});

  const TicketDetailsLoadResult.found(TicketDetailsEntity details)
    : this._(status: TicketDetailsLoadStatus.found, details: details);

  const TicketDetailsLoadResult.revokedExchanged()
    : this._(status: TicketDetailsLoadStatus.revokedExchanged);

  const TicketDetailsLoadResult.notFound()
    : this._(status: TicketDetailsLoadStatus.notFound);

  final TicketDetailsLoadStatus status;
  final TicketDetailsEntity? details;

  @override
  List<Object?> get props => <Object?>[status, details];
}

/// Typed navigation arguments passed when opening `TicketDetailsPage`.
///
/// Intentionally excludes `ownerUserId`, SQLite UUIDs, QR secrets, and keeps
/// optional [guestMobile] strictly in-memory (omitted from `toString`).
class TicketDetailsArgs extends Equatable {
  const TicketDetailsArgs({
    required this.ticketNumber,
    this.guestMobile,
  });

  final String ticketNumber;
  final String? guestMobile;

  bool get isValid => ticketNumber.trim().isNotEmpty;

  @override
  String toString() => 'TicketDetailsArgs(ticketNumber: $ticketNumber)';

  @override
  List<Object?> get props => <Object?>[ticketNumber, guestMobile];
}
