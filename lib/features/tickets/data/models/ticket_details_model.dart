import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/data/models/guest_ticket_model.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/my_ticket_classifier.dart';

/// Hand-written SQLite model for a single passenger ticket's full details.
///
/// Excludes internal UUIDs, `owner_user_id`, raw QR tokens, encrypted QR
/// payloads, `token_hash`, idempotency keys, and Ticket Flex receiver PII.
class TicketDetailsModel {
  const TicketDetailsModel({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.passengerGroupIndex,
    required this.ticketStatus,
    required this.bookingStatus,
    required this.bookingType,
    required this.bookingPaymentStatus,
    required this.originalTicketPriceMinor,
    required this.bookingTotalAmountMinor,
    required this.issuedAtUtcMs,
    required this.bookingCreatedAtUtcMs,
    required this.holderName,
    required this.holderMobile,
    this.holderEmail,
    required this.hasActiveQrRow,
    required this.legs,
    this.ticketFlexStatus = TicketFlexStatus.none,
    this.isTransferredReplacementTicket = false,
    this.paymentMethod,
    this.paymentAttemptStatus,
    this.paymentAmountMinor,
    this.paymentCompletedAtUtcMs,
    this.cancelRefundPercentage,
    this.cancelRefundAmountMinor,
    this.cancelRefundStatus,
    this.cancelCancelledAtUtcMs,
    this.cancelReason,
  });

  factory TicketDetailsModel.fromMap(
    Map<String, Object?> ticketRow, {
    required bool hasActiveQrRow,
    required List<GuestTicketLegModel> legs,
    Map<String, Object?>? paymentRow,
  }) {
    final rawEmail = ticketRow[TicketsCols.holderEmail] as String?;
    final trimmedEmail = rawEmail?.trim();
    final rawReason = ticketRow['cancel_reason'] as String?;
    final trimmedReason = rawReason?.trim();
    final rawFlexStatus = ticketRow['ticket_flex_status'] as String?;
    final rawCancelStatus = ticketRow['cancel_refund_status'] as String?;

    final isTransferredReplacement =
        (ticketRow['is_transferred_replacement'] as int? ?? 0) == 1;
    final originalTicketPriceMinor =
        ticketRow[TicketsCols.originalTicketPriceMinor]! as int;
    final rawBookingTotalAmountMinor =
        ticketRow[BookingsCols.totalAmountMinor]! as int;

    DemoPaymentMethod? paymentMethod;
    DemoPaymentAttemptStatus? paymentAttemptStatus;
    int? paymentAmountMinor;
    int? paymentCompletedAtUtcMs;

    if (!isTransferredReplacement && paymentRow != null) {
      final rawMethod = paymentRow[DemoPaymentsCols.method]! as String;
      paymentMethod = DemoPaymentMethod.fromStorageValue(rawMethod);
      if (paymentMethod == null) {
        throw FormatException('Unknown demo payment method: $rawMethod');
      }
      paymentAttemptStatus = parseDemoPaymentAttemptStatus(
        paymentRow[DemoPaymentsCols.status]! as String,
      );
      paymentAmountMinor = paymentRow[DemoPaymentsCols.amountMinor]! as int;
      paymentCompletedAtUtcMs = paymentRow[DemoPaymentsCols.completedAt] as int?;
    }

    return TicketDetailsModel(
      ticketNumber: ticketRow[TicketsCols.ticketNumber]! as String,
      bookingNumber: ticketRow[BookingsCols.bookingNumber]! as String,
      passengerGroupIndex:
          ticketRow[TicketsCols.passengerGroupIndex]! as int,
      ticketStatus: GuestTicketModel.parseTicketStatus(
        ticketRow[TicketsCols.status]! as String,
      ),
      bookingStatus: GuestTicketModel.parseBookingStatus(
        ticketRow[BookingsCols.bookingStatus]! as String,
      ),
      bookingType: GuestTicketModel.parseBookingType(
        ticketRow[BookingsCols.bookingType]! as String,
      ),
      bookingPaymentStatus: parseBookingPaymentStatus(
        ticketRow[BookingsCols.paymentStatus]! as String,
      ),
      originalTicketPriceMinor: originalTicketPriceMinor,
      bookingTotalAmountMinor: isTransferredReplacement
          ? originalTicketPriceMinor
          : rawBookingTotalAmountMinor,
      issuedAtUtcMs: ticketRow[TicketsCols.issuedAt]! as int,
      bookingCreatedAtUtcMs: ticketRow['booking_created_at']! as int,
      holderName: ticketRow[TicketsCols.holderName]! as String,
      holderMobile: ticketRow[TicketsCols.holderMobile]! as String,
      holderEmail: (trimmedEmail != null && trimmedEmail.isNotEmpty)
          ? trimmedEmail
          : null,
      hasActiveQrRow: hasActiveQrRow,
      legs: legs,
      ticketFlexStatus: rawFlexStatus == null
          ? TicketFlexStatus.none
          : parseTicketFlexStatus(rawFlexStatus),
      isTransferredReplacementTicket: isTransferredReplacement,
      paymentMethod: paymentMethod,
      paymentAttemptStatus: paymentAttemptStatus,
      paymentAmountMinor: paymentAmountMinor,
      paymentCompletedAtUtcMs: paymentCompletedAtUtcMs,
      cancelRefundPercentage: ticketRow['cancel_refund_percentage'] as int?,
      cancelRefundAmountMinor: ticketRow['cancel_refund_amount_minor'] as int?,
      cancelRefundStatus: rawCancelStatus == null
          ? null
          : parseTicketRefundStatus(rawCancelStatus),
      cancelCancelledAtUtcMs: ticketRow['cancel_cancelled_at'] as int?,
      cancelReason: (trimmedReason != null && trimmedReason.isNotEmpty)
          ? trimmedReason
          : null,
    );
  }

  final String ticketNumber;
  final String bookingNumber;
  final int passengerGroupIndex;
  final TicketStatus ticketStatus;
  final BookingStatus bookingStatus;
  final BookingType bookingType;
  final BookingPaymentStatus bookingPaymentStatus;
  final int originalTicketPriceMinor;
  final int bookingTotalAmountMinor;
  final int issuedAtUtcMs;
  final int bookingCreatedAtUtcMs;
  final String holderName;
  final String holderMobile;
  final String? holderEmail;
  final bool hasActiveQrRow;
  final List<GuestTicketLegModel> legs;
  final TicketFlexStatus ticketFlexStatus;
  final bool isTransferredReplacementTicket;

  final DemoPaymentMethod? paymentMethod;
  final DemoPaymentAttemptStatus? paymentAttemptStatus;
  final int? paymentAmountMinor;
  final int? paymentCompletedAtUtcMs;

  final int? cancelRefundPercentage;
  final int? cancelRefundAmountMinor;
  final TicketRefundStatus? cancelRefundStatus;
  final int? cancelCancelledAtUtcMs;
  final String? cancelReason;

  TicketDetailsEntity toEntity({required bool includeHolderEmail}) {
    final legEntities = legs
        .map((GuestTicketLegModel leg) => leg.toEntity())
        .toList(growable: false);
    final hasActiveQr = MyTicketClassifier.isEligibleForActiveQr(
      ticketStatus: ticketStatus,
      bookingStatus: bookingStatus,
      hasActiveQrTokenRow: hasActiveQrRow,
      legs: legEntities,
    );
    final isRevoked = ticketStatus == TicketStatus.revokedExchanged;

    final TicketPaymentSummaryEntity? paymentSummary =
        paymentMethod != null &&
            paymentAttemptStatus != null &&
            paymentAmountMinor != null
        ? TicketPaymentSummaryEntity(
            method: paymentMethod!,
            attemptStatus: paymentAttemptStatus!,
            amountMinor: paymentAmountMinor!,
            completedAt: paymentCompletedAtUtcMs == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(
                    paymentCompletedAtUtcMs!,
                    isUtc: true,
                  ).toLocal(),
          )
        : null;

    final TicketCancellationSummaryEntity? cancellationSummary =
        cancelRefundPercentage != null &&
            cancelRefundAmountMinor != null &&
            cancelRefundStatus != null &&
            cancelCancelledAtUtcMs != null
        ? TicketCancellationSummaryEntity(
            refundPercentage: cancelRefundPercentage!,
            refundAmountMinor: cancelRefundAmountMinor!,
            refundStatus: cancelRefundStatus!,
            cancelledAt: DateTime.fromMillisecondsSinceEpoch(
              cancelCancelledAtUtcMs!,
              isUtc: true,
            ).toLocal(),
            reason: cancelReason,
          )
        : null;

    return TicketDetailsEntity(
      ticketNumber: ticketNumber,
      bookingNumber: bookingNumber,
      passengerGroupIndex: passengerGroupIndex,
      ticketStatus: ticketStatus,
      bookingStatus: bookingStatus,
      bookingType: bookingType,
      bookingPaymentStatus: bookingPaymentStatus,
      originalTicketPriceMinor: originalTicketPriceMinor,
      bookingTotalAmountMinor: bookingTotalAmountMinor,
      issuedAt: DateTime.fromMillisecondsSinceEpoch(
        issuedAtUtcMs,
        isUtc: true,
      ).toLocal(),
      bookingCreatedAt: DateTime.fromMillisecondsSinceEpoch(
        bookingCreatedAtUtcMs,
        isUtc: true,
      ).toLocal(),
      holderName: holderName,
      holderMobile: holderMobile,
      holderEmail: includeHolderEmail ? holderEmail : null,
      legs: legEntities,
      hasActiveQr: hasActiveQr,
      canOpenETicket: !isRevoked,
      canExportPdf: !isRevoked,
      ticketFlexStatus: ticketFlexStatus,
      isTransferredReplacementTicket: isTransferredReplacementTicket,
      paymentSummary: paymentSummary,
      cancellationSummary: cancellationSummary,
    );
  }

  static BookingPaymentStatus parseBookingPaymentStatus(String value) {
    return switch (value) {
      'pending' => BookingPaymentStatus.pending,
      'paid' => BookingPaymentStatus.paid,
      'partially_refunded_demo' => BookingPaymentStatus.partiallyRefundedDemo,
      'refunded_demo' => BookingPaymentStatus.refundedDemo,
      _ => throw FormatException('Unknown booking payment status: $value'),
    };
  }

  static DemoPaymentAttemptStatus parseDemoPaymentAttemptStatus(String value) {
    return switch (value) {
      'pending' => DemoPaymentAttemptStatus.pending,
      'success' => DemoPaymentAttemptStatus.success,
      'failed' => DemoPaymentAttemptStatus.failed,
      'cancelled' => DemoPaymentAttemptStatus.cancelled,
      _ => throw FormatException('Unknown demo payment status: $value'),
    };
  }

  static TicketRefundStatus parseTicketRefundStatus(String value) {
    return switch (value) {
      'refund_pending_demo' => TicketRefundStatus.refundPendingDemo,
      'refund_completed_demo' => TicketRefundStatus.refundCompletedDemo,
      'no_refund_applicable' => TicketRefundStatus.noRefundApplicable,
      _ => throw FormatException('Unknown ticket refund status: $value'),
    };
  }

  static TicketFlexStatus parseTicketFlexStatus(String value) {
    return switch (value) {
      'pending' => TicketFlexStatus.pending,
      'approved' => TicketFlexStatus.approved,
      'rejected' => TicketFlexStatus.rejected,
      'cancelled' => TicketFlexStatus.cancelled,
      'declined' => TicketFlexStatus.declined,
      'completed' => TicketFlexStatus.completed,
      _ => throw FormatException('Unknown Ticket Flex request status: $value'),
    };
  }
}
