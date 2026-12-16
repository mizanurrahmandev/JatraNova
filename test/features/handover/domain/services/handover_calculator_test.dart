import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';

void main() {
  group('HandoverCalculator.calculateSplit', () {
    test('handles zero original ticket price cleanly', () {
      final result = HandoverCalculator.calculateSplit(
        originalTicketPriceMinor: 0,
      );

      expect(result.isRight(), isTrue);
      final split = result.getOrElse(() => throw StateError('Expected Right'));
      expect(
        split,
        const TicketFlexRevenueSplit(
          originalTicketPriceMinor: 0,
          operatorShareMinor: 0,
          exchangerShareMinor: 0,
          platformShareMinor: 0,
        ),
      );
      expect(split.satisfiesConservationInvariant, isTrue);
    });

    test('calculates normal exact poisha prices accurately (30/50/20)', () {
      final res1000 = HandoverCalculator.calculateSplit(
        originalTicketPriceMinor: 100000, // ৳1,000
      );
      final split1000 = res1000.getOrElse(() => throw StateError('Expected Right'));
      expect(split1000.operatorShareMinor, 30000);
      expect(split1000.exchangerShareMinor, 50000);
      expect(split1000.platformShareMinor, 20000);
      expect(split1000.totalAllocatedMinor, 100000);

      final res850 = HandoverCalculator.calculateSplit(
        originalTicketPriceMinor: 85000, // ৳850
      );
      final split850 = res850.getOrElse(() => throw StateError('Expected Right'));
      expect(split850.operatorShareMinor, 25500);
      expect(split850.exchangerShareMinor, 42500);
      expect(split850.platformShareMinor, 17000);
      expect(split850.satisfiesConservationInvariant, isTrue);
    });

    test('applies floor rounding for operator and platform and gives remainder to exchanger', () {
      final samples = <int>[1, 2, 3, 7, 11, 99, 101, 333, 1234, 99999];
      for (final price in samples) {
        final split = HandoverCalculator.calculateSplit(
          originalTicketPriceMinor: price,
        ).getOrElse(() => throw StateError('Expected Right for $price'));

        expect(split.operatorShareMinor, (price * 30) ~/ 100);
        expect(split.platformShareMinor, (price * 20) ~/ 100);
        expect(
          split.exchangerShareMinor,
          price - split.operatorShareMinor - split.platformShareMinor,
        );
        expect(split.satisfiesConservationInvariant, isTrue);
      }

      final split7 = HandoverCalculator.calculateSplit(
        originalTicketPriceMinor: 7,
      ).getOrElse(() => throw StateError('Expected Right'));
      expect(split7.operatorShareMinor, 2); // 2.1 -> floor 2
      expect(split7.platformShareMinor, 1); // 1.4 -> floor 1
      expect(split7.exchangerShareMinor, 4); // remainder

      final split99 = HandoverCalculator.calculateSplit(
        originalTicketPriceMinor: 99,
      ).getOrElse(() => throw StateError('Expected Right'));
      expect(split99.operatorShareMinor, 29); // 29.7 -> floor 29
      expect(split99.platformShareMinor, 19); // 19.8 -> floor 19
      expect(split99.exchangerShareMinor, 51); // remainder
    });

    test('supports largest safe 64-bit input without overflow and preserves invariant', () {
      const maxPrice = HandoverCalculator.maxSupportedOriginalPriceMinor;
      final result = HandoverCalculator.calculateSplit(
        originalTicketPriceMinor: maxPrice,
      );

      expect(result.isRight(), isTrue);
      final split = result.getOrElse(() => throw StateError('Expected Right'));
      expect(split.satisfiesConservationInvariant, isTrue);
      expect(split.totalAllocatedMinor, maxPrice);
    });

    test('rejects negative prices safely', () {
      for (final invalidPrice in const <int>[-1, -100, -999999]) {
        final result = HandoverCalculator.calculateSplit(
          originalTicketPriceMinor: invalidPrice,
        );
        expect(
          result.fold((Failure f) => (f.type, f.code), (_) => null),
          (FailureType.validation, 'invalid_ticket_price'),
        );
      }
    });

    test('rejects overflow inputs safely', () {
      const overflowPrice = HandoverCalculator.maxSupportedOriginalPriceMinor + 1;
      final result = HandoverCalculator.calculateSplit(
        originalTicketPriceMinor: overflowPrice,
      );
      expect(
        result.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'revenue_split_overflow'),
      );
    });
  });

  group('HandoverCalculator.validateSplit', () {
    test('rejects negative shares or conservation mismatches', () {
      final negative = HandoverCalculator.validateSplit(
        const TicketFlexRevenueSplit(
          originalTicketPriceMinor: 1000,
          operatorShareMinor: -1,
          exchangerShareMinor: 801,
          platformShareMinor: 200,
        ),
      );
      expect(
        negative.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'invalid_revenue_split'),
      );

      final mismatched = HandoverCalculator.validateSplit(
        const TicketFlexRevenueSplit(
          originalTicketPriceMinor: 1000,
          operatorShareMinor: 300,
          exchangerShareMinor: 499,
          platformShareMinor: 200,
        ),
      );
      expect(
        mismatched.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'revenue_split_conservation_failed'),
      );
    });
  });
}
