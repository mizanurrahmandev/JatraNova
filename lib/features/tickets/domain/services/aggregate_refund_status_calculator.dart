import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

/// Pure-Dart domain calculator for aggregate booking `payment_status` (`D2`).
///
/// Compares total completed refund amount (`refund_completed_demo`) against
/// `originalPaidMinor` strictly in integer poisha. Pending (`refund_pending_demo`)
/// and 0% (`no_refund_applicable`) cancellations are never counted as completed
/// refunds.
abstract final class AggregateRefundStatusCalculator {
  /// Aggregates [cancellations] by summing only entries whose status is
  /// [TicketRefundStatus.refundCompletedDemo], then evaluates the resulting
  /// [BookingPaymentStatus].
  static Either<Failure, BookingPaymentStatus> calculateFromSummaries({
    required int originalPaidMinor,
    required Iterable<TicketCancellationSummaryEntity> cancellations,
  }) {
    var completedRefundMinor = 0;
    for (final cancellation in cancellations) {
      if (cancellation.refundAmountMinor < 0) {
        return const Left<Failure, BookingPaymentStatus>(
          Failure(type: FailureType.validation, code: 'invalid_refund_amount'),
        );
      }
      if (cancellation.refundStatus == TicketRefundStatus.refundCompletedDemo) {
        if (completedRefundMinor >
            0x7FFFFFFFFFFFFFFF - cancellation.refundAmountMinor) {
          return const Left<Failure, BookingPaymentStatus>(
            Failure(
              type: FailureType.validation,
              code: 'completed_refund_overflow',
            ),
          );
        }
        completedRefundMinor += cancellation.refundAmountMinor;
      }
    }

    return calculate(
      originalPaidMinor: originalPaidMinor,
      completedRefundMinor: completedRefundMinor,
    );
  }

  /// Evaluates aggregate [BookingPaymentStatus] from [originalPaidMinor] and
  /// [completedRefundMinor] in integer poisha.
  static Either<Failure, BookingPaymentStatus> calculate({
    required int originalPaidMinor,
    required int completedRefundMinor,
  }) {
    if (originalPaidMinor < 0 || completedRefundMinor < 0) {
      return const Left<Failure, BookingPaymentStatus>(
        Failure(type: FailureType.validation, code: 'invalid_refund_amount'),
      );
    }

    if (completedRefundMinor > originalPaidMinor) {
      return const Left<Failure, BookingPaymentStatus>(
        Failure(
          type: FailureType.conflict,
          code: 'completed_refund_exceeds_paid',
        ),
      );
    }

    if (completedRefundMinor == 0) {
      return const Right<Failure, BookingPaymentStatus>(
        BookingPaymentStatus.paid,
      );
    }

    if (completedRefundMinor < originalPaidMinor) {
      return const Right<Failure, BookingPaymentStatus>(
        BookingPaymentStatus.partiallyRefundedDemo,
      );
    }

    // `originalPaidMinor > 0` holds here because `completedRefundMinor > 0`
    // and `completedRefundMinor == originalPaidMinor`.
    return const Right<Failure, BookingPaymentStatus>(
      BookingPaymentStatus.refundedDemo,
    );
  }
}
