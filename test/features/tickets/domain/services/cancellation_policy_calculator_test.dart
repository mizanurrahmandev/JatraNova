import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/cancellation_policy_calculator.dart';

void main() {
  const validPolicyJson = '{"gte_24h":100,"gte_6h":75,"lt_6h":0}';
  const sixHoursMs = CancellationPolicyCalculator.sixHoursMs;
  const twentyFourHoursMs = CancellationPolicyCalculator.twentyFourHoursMs;

  final baseNowUtc = DateTime.utc(2026, 12, 20, 8, 0, 0);
  final baseNowUtcMs = baseNowUtc.millisecondsSinceEpoch;

  GuestTicketLegEntity makeLeg({
    required int legOrder,
    required DateTime departureAtUtc,
    DateTime? arrivalAtUtc,
  }) {
    final dep = departureAtUtc.toUtc();
    return GuestTicketLegEntity(
      legOrder: legOrder,
      busName: 'Demo Coach $legOrder',
      busType: 'ac_business',
      operatorName: 'JatraNova Demo Coach',
      originName: legOrder == 1 ? 'Dhaka' : 'Rangpur',
      destinationName: legOrder == 1 ? 'Rangpur' : 'Bogura',
      boardingPoint: 'Terminal $legOrder',
      dropOffPoint: 'Stand $legOrder',
      departureAt: dep,
      arrivalAt: (arrivalAtUtc ?? dep.add(const Duration(hours: 4))).toUtc(),
      seatNumber: 'A$legOrder',
      boardingStatus: TicketLegBoardingStatus.pending,
    );
  }

  group('CancellationPolicyCalculator — policy boundaries', () {
    test('exactly 24 hours before departure returns 100% and refundPendingDemo', () {
      final depUtcMs = baseNowUtcMs + twentyFourHoursMs;

      final result = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: depUtcMs,
        originalTicketPriceMinor: 120000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      final quote = result.getOrElse(() => throw StateError('Expected Right'));
      expect(quote.refundPercentage, 100);
      expect(quote.refundAmountMinor, 120000);
      expect(quote.initialRefundStatus, TicketRefundStatus.refundPendingDemo);
    });

    test('24 hours minus 1 ms before departure returns 75% and refundPendingDemo', () {
      final depUtcMs = baseNowUtcMs + twentyFourHoursMs - 1;

      final result = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: depUtcMs,
        originalTicketPriceMinor: 100000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      final quote = result.getOrElse(() => throw StateError('Expected Right'));
      expect(quote.refundPercentage, 75);
      expect(quote.refundAmountMinor, 75000);
      expect(quote.initialRefundStatus, TicketRefundStatus.refundPendingDemo);
    });

    test('exactly 6 hours before departure returns 75% and refundPendingDemo', () {
      final depUtcMs = baseNowUtcMs + sixHoursMs;

      final result = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: depUtcMs,
        originalTicketPriceMinor: 100000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      final quote = result.getOrElse(() => throw StateError('Expected Right'));
      expect(quote.refundPercentage, 75);
      expect(quote.refundAmountMinor, 75000);
      expect(quote.initialRefundStatus, TicketRefundStatus.refundPendingDemo);
    });

    test('6 hours minus 1 ms before departure returns 0% and noRefundApplicable', () {
      final depUtcMs = baseNowUtcMs + sixHoursMs - 1;

      final result = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: depUtcMs,
        originalTicketPriceMinor: 100000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      final quote = result.getOrElse(() => throw StateError('Expected Right'));
      expect(quote.refundPercentage, 0);
      expect(quote.refundAmountMinor, 0);
      expect(quote.initialRefundStatus, TicketRefundStatus.noRefundApplicable);
    });

    test('1 ms before departure remains eligible at 0%', () {
      final depUtcMs = baseNowUtcMs + 1;

      final result = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: depUtcMs,
        originalTicketPriceMinor: 100000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      final quote = result.getOrElse(() => throw StateError('Expected Right'));
      expect(quote.refundPercentage, 0);
      expect(quote.refundAmountMinor, 0);
      expect(quote.initialRefundStatus, TicketRefundStatus.noRefundApplicable);
    });

    test('delta == 0 ms is ineligible', () {
      final result = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: baseNowUtcMs,
        originalTicketPriceMinor: 100000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      expect(
        result.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'cancellation_departure_passed'),
      );
    });

    test('negative delta is ineligible', () {
      final result = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: baseNowUtcMs - 60000,
        originalTicketPriceMinor: 100000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      expect(
        result.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'cancellation_departure_passed'),
      );
    });
  });

  group('CancellationPolicyCalculator — Leg 1 cutoff for direct & connecting', () {
    test('direct ticket evaluates against Leg 1 departure', () {
      final directLegs = <GuestTicketLegEntity>[
        makeLeg(
          legOrder: 1,
          departureAtUtc: baseNowUtc.add(const Duration(hours: 10)),
        ),
      ];

      final result = CancellationPolicyCalculator.calculateForLegs(
        legs: directLegs,
        originalTicketPriceMinor: 100000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      final quote = result.getOrElse(() => throw StateError('Expected Right'));
      expect(quote.refundPercentage, 75);
      expect(quote.refundAmountMinor, 75000);
    });

    test('connecting ticket uses Leg 1 departure even when Leg 2 is >= 24h away', () {
      // Leg 1 is 10h away (75%), Leg 2 is 26h away (would be 100% if misused).
      final connectingLegs = <GuestTicketLegEntity>[
        makeLeg(
          legOrder: 2,
          departureAtUtc: baseNowUtc.add(const Duration(hours: 26)),
        ),
        makeLeg(
          legOrder: 1,
          departureAtUtc: baseNowUtc.add(const Duration(hours: 10)),
        ),
      ];

      final result = CancellationPolicyCalculator.calculateForLegs(
        legs: connectingLegs,
        originalTicketPriceMinor: 150000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      final quote = result.getOrElse(() => throw StateError('Expected Right'));
      expect(quote.refundPercentage, 75);
      expect(quote.refundAmountMinor, 112500);
    });

    test('connecting ticket is ineligible once Leg 1 departs even if Leg 2 is in the future', () {
      final connectingLegs = <GuestTicketLegEntity>[
        makeLeg(
          legOrder: 1,
          departureAtUtc: baseNowUtc.subtract(const Duration(minutes: 5)),
        ),
        makeLeg(
          legOrder: 2,
          departureAtUtc: baseNowUtc.add(const Duration(hours: 8)),
        ),
      ];

      final result = CancellationPolicyCalculator.calculateForLegs(
        legs: connectingLegs,
        originalTicketPriceMinor: 150000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      expect(
        result.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'cancellation_departure_passed'),
      );
    });

    test('empty legs fail safely as notEligible', () {
      final result = CancellationPolicyCalculator.calculateForLegs(
        legs: const <GuestTicketLegEntity>[],
        originalTicketPriceMinor: 100000,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      expect(
        result.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.notEligible, 'missing_journey_legs'),
      );
    });
  });

  group('CancellationPolicyCalculator — integer poisha rounding & validation', () {
    test('uses integer floor division for 75% in poisha without double drift', () {
      final depUtcMs = baseNowUtcMs + sixHoursMs;

      // 1001 * 75 ~/ 100 = 75075 ~/ 100 = 750 (exact integer floor)
      final result = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: depUtcMs,
        originalTicketPriceMinor: 1001,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      final quote = result.getOrElse(() => throw StateError('Expected Right'));
      expect(quote.refundAmountMinor, 750);
    });

    test('zero ticket price returns 0 without negative or overflow error', () {
      final result = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: baseNowUtcMs + twentyFourHoursMs,
        originalTicketPriceMinor: 0,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      final quote = result.getOrElse(() => throw StateError('Expected Right'));
      expect(quote.refundPercentage, 100);
      expect(quote.refundAmountMinor, 0);
    });

    test('negative ticket price fails safely with validation failure', () {
      final result = CancellationPolicyCalculator.calculate(
        leg1DepartureAtUtcMs: baseNowUtcMs + twentyFourHoursMs,
        originalTicketPriceMinor: -1,
        policyJson: validPolicyJson,
        nowUtcMs: baseNowUtcMs,
      );

      expect(
        result.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'invalid_ticket_price'),
      );
    });

    test('huge ticket price overflowing 75x multiplication fails safely', () {
      final result = CancellationPolicyCalculator.calculateRefundAmountMinor(
        originalTicketPriceMinor: 0x7FFFFFFFFFFFFFFF,
        refundPercentage: 75,
      );

      expect(
        result.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'refund_amount_overflow'),
      );
    });

    test('rejects null, blank, malformed, missing-key, unsupported, float, extra-key, and contradictory policies', () {
      const invalidPolicies = <String?>[
        null,
        '',
        '   ',
        'not-json',
        '[]',
        '{"gte_24h":100,"gte_6h":75}',
        '{"gte_24h":100,"gte_6h":75,"lt_6h":0,"extra":10}',
        '{"gte_24h":90,"gte_6h":70,"lt_6h":0}',
        '{"gte_24h":100,"gte_6h":50,"lt_6h":0}',
        '{"gte_24h":100,"gte_6h":75.0,"lt_6h":0}',
        '{"gte_24h":"100","gte_6h":75,"lt_6h":0}',
        '{"gte_24h":0,"gte_6h":75,"lt_6h":100}',
        '{"gte_24h":100,"gte_6h":75,"lt_6h":75}',
        '{"gte_24h":-1,"gte_6h":75,"lt_6h":0}',
      ];

      for (final policy in invalidPolicies) {
        final parsed = CancellationPolicyCalculator.parsePolicyJson(policy);
        expect(
          parsed.fold((Failure f) => (f.type, f.code), (_) => null),
          (FailureType.validation, 'invalid_cancellation_policy'),
          reason: 'Expected invalid policy rejection for: $policy',
        );
      }
    });
  });
}
