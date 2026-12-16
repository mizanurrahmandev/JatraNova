import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

/// Calculated integer-poisha refund breakdown for an eligible cancellation.
class CancellationRefundQuote extends Equatable {
  const CancellationRefundQuote({
    required this.refundPercentage,
    required this.refundAmountMinor,
    required this.initialRefundStatus,
    required this.policyConfig,
  });

  final int refundPercentage;
  final int refundAmountMinor;
  final TicketRefundStatus initialRefundStatus;
  final TicketCancellationPolicyConfig policyConfig;

  @override
  List<Object?> get props => <Object?>[
    refundPercentage,
    refundAmountMinor,
    initialRefundStatus,
    policyConfig,
  ];
}

/// Pure-Dart domain calculator for approved cancellation cutoff and refund tier
/// rules (`PD-B12`, `D2`, `D3`).
abstract final class CancellationPolicyCalculator {
  static const int sixHoursMs = 6 * 60 * 60 * 1000;
  static const int twentyFourHoursMs = 24 * 60 * 60 * 1000;

  static const int _maxSafeInt = 0x7FFFFFFFFFFFFFFF;

  /// Parses and validates `bus_operators.cancellation_policy_json`.
  ///
  /// Strictly enforces the approved `PD-B12` schema (`{"gte_24h":100,"gte_6h":75,"lt_6h":0}`)
  /// and rejects malformed JSON, missing keys, non-integer values,
  /// unsupported percentages, or contradictory tier relationships.
  static Either<Failure, TicketCancellationPolicyConfig> parsePolicyJson(
    String? policyJson,
  ) {
    if (policyJson == null || policyJson.trim().isEmpty) {
      return const Left<Failure, TicketCancellationPolicyConfig>(
        Failure(type: FailureType.validation, code: 'invalid_cancellation_policy'),
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(policyJson);
    } on FormatException {
      return const Left<Failure, TicketCancellationPolicyConfig>(
        Failure(type: FailureType.validation, code: 'invalid_cancellation_policy'),
      );
    }

    if (decoded is! Map<Object?, Object?>) {
      return const Left<Failure, TicketCancellationPolicyConfig>(
        Failure(type: FailureType.validation, code: 'invalid_cancellation_policy'),
      );
    }

    const expectedKeys = <String>{'gte_24h', 'gte_6h', 'lt_6h'};
    if (decoded.length != expectedKeys.length ||
        !decoded.keys.every(expectedKeys.contains)) {
      return const Left<Failure, TicketCancellationPolicyConfig>(
        Failure(type: FailureType.validation, code: 'invalid_cancellation_policy'),
      );
    }

    final gte24h = decoded['gte_24h'];
    final gte6h = decoded['gte_6h'];
    final lt6h = decoded['lt_6h'];
    if (gte24h is! int || gte6h is! int || lt6h is! int) {
      return const Left<Failure, TicketCancellationPolicyConfig>(
        Failure(type: FailureType.validation, code: 'invalid_cancellation_policy'),
      );
    }

    if (gte24h != 100 || gte6h != 75 || lt6h != 0) {
      return const Left<Failure, TicketCancellationPolicyConfig>(
        Failure(type: FailureType.validation, code: 'invalid_cancellation_policy'),
      );
    }

    return const Right<Failure, TicketCancellationPolicyConfig>(
      TicketCancellationPolicyConfig(
        fullRefundMinHours: 24,
        partialRefundMinHours: 6,
        fullRefundPercentage: 100,
        partialRefundPercentage: 75,
        lateCancelPercentage: 0,
      ),
    );
  }

  /// Resolves the authoritative Leg 1 departure time for both direct and
  /// connecting journeys (`D3`).
  static Either<Failure, DateTime> resolveAuthoritativeLeg1Departure(
    List<GuestTicketLegEntity> legs,
  ) {
    if (legs.isEmpty) {
      return const Left<Failure, DateTime>(
        Failure(type: FailureType.notEligible, code: 'missing_journey_legs'),
      );
    }

    GuestTicketLegEntity? leg1;
    for (final leg in legs) {
      if (leg.legOrder < 1) {
        return const Left<Failure, DateTime>(
          Failure(type: FailureType.validation, code: 'invalid_leg_order'),
        );
      }
      if (leg1 == null || leg.legOrder < leg1.legOrder) {
        leg1 = leg;
      }
    }

    if (leg1 == null || leg1.legOrder != 1) {
      return const Left<Failure, DateTime>(
        Failure(type: FailureType.notEligible, code: 'missing_leg_1'),
      );
    }

    return Right<Failure, DateTime>(leg1.departureAt);
  }

  /// Evaluates cancellation refund percentage, integer-poisha amount, and
  /// initial demo refund status for a direct or connecting ticket.
  static Either<Failure, CancellationRefundQuote> calculateForLegs({
    required List<GuestTicketLegEntity> legs,
    required int originalTicketPriceMinor,
    required String? policyJson,
    required int nowUtcMs,
  }) {
    final leg1Result = resolveAuthoritativeLeg1Departure(legs);
    return leg1Result.fold(
      Left<Failure, CancellationRefundQuote>.new,
      (DateTime leg1DepartureAt) => calculate(
        leg1DepartureAtUtcMs: leg1DepartureAt.toUtc().millisecondsSinceEpoch,
        originalTicketPriceMinor: originalTicketPriceMinor,
        policyJson: policyJson,
        nowUtcMs: nowUtcMs,
      ),
    );
  }

  /// Evaluates cancellation refund percentage, integer-poisha amount, and
  /// initial demo refund status from explicit Leg 1 departure timestamp.
  static Either<Failure, CancellationRefundQuote> calculate({
    required int leg1DepartureAtUtcMs,
    required int originalTicketPriceMinor,
    required String? policyJson,
    required int nowUtcMs,
  }) {
    if (originalTicketPriceMinor < 0) {
      return const Left<Failure, CancellationRefundQuote>(
        Failure(type: FailureType.validation, code: 'invalid_ticket_price'),
      );
    }

    final policyResult = parsePolicyJson(policyJson);
    return policyResult.fold(
      Left<Failure, CancellationRefundQuote>.new,
      (TicketCancellationPolicyConfig policy) {
        final deltaMs = leg1DepartureAtUtcMs - nowUtcMs;
        if (deltaMs <= 0) {
          return const Left<Failure, CancellationRefundQuote>(
            Failure(
              type: FailureType.notEligible,
              code: 'cancellation_departure_passed',
            ),
          );
        }

        final int refundPercentage;
        final TicketRefundStatus initialRefundStatus;
        if (deltaMs >= twentyFourHoursMs) {
          refundPercentage = policy.fullRefundPercentage;
          initialRefundStatus = TicketRefundStatus.refundPendingDemo;
        } else if (deltaMs >= sixHoursMs) {
          refundPercentage = policy.partialRefundPercentage;
          initialRefundStatus = TicketRefundStatus.refundPendingDemo;
        } else {
          refundPercentage = policy.lateCancelPercentage;
          initialRefundStatus = TicketRefundStatus.noRefundApplicable;
        }

        final amountResult = calculateRefundAmountMinor(
          originalTicketPriceMinor: originalTicketPriceMinor,
          refundPercentage: refundPercentage,
        );
        return amountResult.map(
          (int refundAmountMinor) => CancellationRefundQuote(
            refundPercentage: refundPercentage,
            refundAmountMinor: refundAmountMinor,
            initialRefundStatus: initialRefundStatus,
            policyConfig: policy,
          ),
        );
      },
    );
  }

  /// Computes `(originalTicketPriceMinor * refundPercentage) ~/ 100` safely
  /// using integer poisha only.
  static Either<Failure, int> calculateRefundAmountMinor({
    required int originalTicketPriceMinor,
    required int refundPercentage,
  }) {
    if (originalTicketPriceMinor < 0) {
      return const Left<Failure, int>(
        Failure(type: FailureType.validation, code: 'invalid_ticket_price'),
      );
    }
    if (refundPercentage != 0 &&
        refundPercentage != 75 &&
        refundPercentage != 100) {
      return const Left<Failure, int>(
        Failure(type: FailureType.validation, code: 'invalid_refund_percentage'),
      );
    }
    if (refundPercentage == 0 || originalTicketPriceMinor == 0) {
      return const Right<Failure, int>(0);
    }
    if (refundPercentage == 100) {
      return Right<Failure, int>(originalTicketPriceMinor);
    }
    if (originalTicketPriceMinor > _maxSafeInt ~/ refundPercentage) {
      return const Left<Failure, int>(
        Failure(type: FailureType.validation, code: 'refund_amount_overflow'),
      );
    }

    return Right<Failure, int>(
      (originalTicketPriceMinor * refundPercentage) ~/ 100,
    );
  }
}
