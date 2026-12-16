import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';

/// Immutable integer-poisha Ticket Flex 30/50/20 revenue allocation (`C-09`,
/// `Q-10`, `PD-P11`).
///
/// Represents a local demo allocation computed strictly from
/// [originalTicketPriceMinor]. Does not imply real payout or settlement.
class TicketFlexRevenueSplit extends Equatable {
  const TicketFlexRevenueSplit({
    required this.originalTicketPriceMinor,
    required this.operatorShareMinor,
    required this.exchangerShareMinor,
    required this.platformShareMinor,
  });

  final int originalTicketPriceMinor;
  final int operatorShareMinor;
  final int exchangerShareMinor;
  final int platformShareMinor;

  int get totalAllocatedMinor =>
      operatorShareMinor + exchangerShareMinor + platformShareMinor;

  bool get satisfiesConservationInvariant =>
      originalTicketPriceMinor >= 0 &&
      operatorShareMinor >= 0 &&
      exchangerShareMinor >= 0 &&
      platformShareMinor >= 0 &&
      totalAllocatedMinor == originalTicketPriceMinor;

  @override
  List<Object?> get props => <Object?>[
    originalTicketPriceMinor,
    operatorShareMinor,
    exchangerShareMinor,
    platformShareMinor,
  ];
}

/// Pure-Dart integer-poisha calculator for the approved Ticket Flex split:
/// - 30% Bus Operator (integer floor rounding)
/// - 20% JatraNova Platform (integer floor rounding)
/// - Remaining balance (~50%) to Ticket Exchanger
abstract final class HandoverCalculator {
  static const int operatorSharePercent = 30;
  static const int exchangerSharePercent = 50;
  static const int platformSharePercent = 20;

  static const int _maxSafeInt = 0x7FFFFFFFFFFFFFFF;

  /// Safe inclusive upper bound on [originalTicketPriceMinor] so `price * 30`
  /// cannot overflow signed 64-bit integer arithmetic.
  static const int maxSupportedOriginalPriceMinor =
      _maxSafeInt ~/ operatorSharePercent;

  /// Computes the integer-poisha 30/50/20 split strictly from
  /// [originalTicketPriceMinor].
  static Either<Failure, TicketFlexRevenueSplit> calculateSplit({
    required int originalTicketPriceMinor,
  }) {
    if (originalTicketPriceMinor < 0) {
      return const Left<Failure, TicketFlexRevenueSplit>(
        Failure(type: FailureType.validation, code: 'invalid_ticket_price'),
      );
    }
    if (originalTicketPriceMinor > maxSupportedOriginalPriceMinor) {
      return const Left<Failure, TicketFlexRevenueSplit>(
        Failure(type: FailureType.validation, code: 'revenue_split_overflow'),
      );
    }

    final operatorShareMinor =
        (originalTicketPriceMinor * operatorSharePercent) ~/ 100;
    final platformShareMinor =
        (originalTicketPriceMinor * platformSharePercent) ~/ 100;
    final exchangerShareMinor =
        originalTicketPriceMinor - operatorShareMinor - platformShareMinor;

    final split = TicketFlexRevenueSplit(
      originalTicketPriceMinor: originalTicketPriceMinor,
      operatorShareMinor: operatorShareMinor,
      exchangerShareMinor: exchangerShareMinor,
      platformShareMinor: platformShareMinor,
    );

    return validateSplit(split);
  }

  /// Validates an existing [TicketFlexRevenueSplit] against non-negativity
  /// and exact conservation invariants (`ticket_revenue_splits` CHECK).
  static Either<Failure, TicketFlexRevenueSplit> validateSplit(
    TicketFlexRevenueSplit split,
  ) {
    if (split.originalTicketPriceMinor < 0 ||
        split.operatorShareMinor < 0 ||
        split.exchangerShareMinor < 0 ||
        split.platformShareMinor < 0) {
      return const Left<Failure, TicketFlexRevenueSplit>(
        Failure(type: FailureType.validation, code: 'invalid_revenue_split'),
      );
    }

    if (split.operatorShareMinor >
            _maxSafeInt - split.exchangerShareMinor ||
        (split.operatorShareMinor + split.exchangerShareMinor) >
            _maxSafeInt - split.platformShareMinor) {
      return const Left<Failure, TicketFlexRevenueSplit>(
        Failure(type: FailureType.validation, code: 'revenue_split_overflow'),
      );
    }

    if (split.totalAllocatedMinor != split.originalTicketPriceMinor) {
      return const Left<Failure, TicketFlexRevenueSplit>(
        Failure(
          type: FailureType.validation,
          code: 'revenue_split_conservation_failed',
        ),
      );
    }

    return Right<Failure, TicketFlexRevenueSplit>(split);
  }
}
