import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/aggregate_refund_status_calculator.dart';

void main() {
  TicketCancellationSummaryEntity summary({
    required int refundPercentage,
    required int refundAmountMinor,
    required TicketRefundStatus refundStatus,
  }) {
    return TicketCancellationSummaryEntity(
      refundPercentage: refundPercentage,
      refundAmountMinor: refundAmountMinor,
      refundStatus: refundStatus,
      cancelledAt: DateTime.utc(2026, 12, 20, 8),
    );
  }

  group('AggregateRefundStatusCalculator', () {
    test('zero completed refund returns paid', () {
      final result = AggregateRefundStatusCalculator.calculate(
        originalPaidMinor: 200000,
        completedRefundMinor: 0,
      );

      expect(
        result.getOrElse(() => throw StateError('Expected Right')),
        BookingPaymentStatus.paid,
      );
    });

    test('partial completed refund returns partiallyRefundedDemo', () {
      final result = AggregateRefundStatusCalculator.calculate(
        originalPaidMinor: 200000,
        completedRefundMinor: 75000,
      );

      expect(
        result.getOrElse(() => throw StateError('Expected Right')),
        BookingPaymentStatus.partiallyRefundedDemo,
      );
    });

    test('completed refund equal to positive originalPaidMinor returns refundedDemo', () {
      final result = AggregateRefundStatusCalculator.calculate(
        originalPaidMinor: 200000,
        completedRefundMinor: 200000,
      );

      expect(
        result.getOrElse(() => throw StateError('Expected Right')),
        BookingPaymentStatus.refundedDemo,
      );
    });

    test('all tickets cancelled at 75% completed stays partiallyRefundedDemo, never refundedDemo', () {
      final result = AggregateRefundStatusCalculator.calculateFromSummaries(
        originalPaidMinor: 200000,
        cancellations: <TicketCancellationSummaryEntity>[
          summary(
            refundPercentage: 75,
            refundAmountMinor: 75000,
            refundStatus: TicketRefundStatus.refundCompletedDemo,
          ),
          summary(
            refundPercentage: 75,
            refundAmountMinor: 75000,
            refundStatus: TicketRefundStatus.refundCompletedDemo,
          ),
        ],
      );

      expect(
        result.getOrElse(() => throw StateError('Expected Right')),
        BookingPaymentStatus.partiallyRefundedDemo,
      );
    });

    test('pending refunds do not affect aggregate payment status', () {
      final pendingOnly = AggregateRefundStatusCalculator.calculateFromSummaries(
        originalPaidMinor: 200000,
        cancellations: <TicketCancellationSummaryEntity>[
          summary(
            refundPercentage: 100,
            refundAmountMinor: 100000,
            refundStatus: TicketRefundStatus.refundPendingDemo,
          ),
          summary(
            refundPercentage: 75,
            refundAmountMinor: 75000,
            refundStatus: TicketRefundStatus.refundPendingDemo,
          ),
        ],
      );
      expect(
        pendingOnly.getOrElse(() => throw StateError('Expected Right')),
        BookingPaymentStatus.paid,
      );

      final oneCompletedOnePending =
          AggregateRefundStatusCalculator.calculateFromSummaries(
            originalPaidMinor: 200000,
            cancellations: <TicketCancellationSummaryEntity>[
              summary(
                refundPercentage: 100,
                refundAmountMinor: 100000,
                refundStatus: TicketRefundStatus.refundCompletedDemo,
              ),
              summary(
                refundPercentage: 100,
                refundAmountMinor: 100000,
                refundStatus: TicketRefundStatus.refundPendingDemo,
              ),
            ],
          );
      expect(
        oneCompletedOnePending.getOrElse(
          () => throw StateError('Expected Right'),
        ),
        BookingPaymentStatus.partiallyRefundedDemo,
      );
    });

    test('0% noRefundApplicable does not mark booking partially refunded or refunded', () {
      final allZeroTier = AggregateRefundStatusCalculator.calculateFromSummaries(
        originalPaidMinor: 200000,
        cancellations: <TicketCancellationSummaryEntity>[
          summary(
            refundPercentage: 0,
            refundAmountMinor: 0,
            refundStatus: TicketRefundStatus.noRefundApplicable,
          ),
          summary(
            refundPercentage: 0,
            refundAmountMinor: 0,
            refundStatus: TicketRefundStatus.noRefundApplicable,
          ),
        ],
      );
      expect(
        allZeroTier.getOrElse(() => throw StateError('Expected Right')),
        BookingPaymentStatus.paid,
      );

      // Even when 1 ticket completed 100% and 1 ticket was 0% no_refund_applicable,
      // completed sum (100000) < originalPaidMinor (200000) => partiallyRefundedDemo.
      final mixedWithZero =
          AggregateRefundStatusCalculator.calculateFromSummaries(
            originalPaidMinor: 200000,
            cancellations: <TicketCancellationSummaryEntity>[
              summary(
                refundPercentage: 100,
                refundAmountMinor: 100000,
                refundStatus: TicketRefundStatus.refundCompletedDemo,
              ),
              summary(
                refundPercentage: 0,
                refundAmountMinor: 0,
                refundStatus: TicketRefundStatus.noRefundApplicable,
              ),
            ],
          );
      expect(
        mixedWithZero.getOrElse(() => throw StateError('Expected Right')),
        BookingPaymentStatus.partiallyRefundedDemo,
      );
    });

    test('zero originalPaidMinor never becomes refundedDemo', () {
      final result = AggregateRefundStatusCalculator.calculate(
        originalPaidMinor: 0,
        completedRefundMinor: 0,
      );

      expect(
        result.getOrElse(() => throw StateError('Expected Right')),
        BookingPaymentStatus.paid,
      );
    });

    test('negative values fail safely with validation failure', () {
      final negPaid = AggregateRefundStatusCalculator.calculate(
        originalPaidMinor: -100,
        completedRefundMinor: 0,
      );
      expect(
        negPaid.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'invalid_refund_amount'),
      );

      final negRefund = AggregateRefundStatusCalculator.calculate(
        originalPaidMinor: 1000,
        completedRefundMinor: -1,
      );
      expect(
        negRefund.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'invalid_refund_amount'),
      );
    });

    test('over-refund (completedRefundMinor > originalPaidMinor) fails safely with conflict', () {
      final result = AggregateRefundStatusCalculator.calculate(
        originalPaidMinor: 200000,
        completedRefundMinor: 200001,
      );

      expect(
        result.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'completed_refund_exceeds_paid'),
      );
    });
  });
}
