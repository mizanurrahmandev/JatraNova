import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

void main() {
  group('PassengerBreakdown', () {
    test('defaults to 1 adult, 0 children, 0 infants and is valid', () {
      const breakdown = PassengerBreakdown();
      expect(breakdown.adults, 1);
      expect(breakdown.children, 0);
      expect(breakdown.infants, 0);
      expect(breakdown.seatCount, 1);
      expect(breakdown.totalCount, 1);
      expect(breakdown.isValid, isTrue);
    });

    test('children consume seats and infants do not consume seats', () {
      const breakdown = PassengerBreakdown(adults: 2, children: 2, infants: 2);
      expect(breakdown.seatCount, 4);
      expect(breakdown.totalCount, 6);
      expect(breakdown.isValid, isTrue);
    });

    test(
      'rejects 0 adults, >4 seat-occupying passengers, or infants > adults',
      () {
        expect(
          const PassengerBreakdown(adults: 0, children: 1).isValid,
          isFalse,
        );
        expect(
          const PassengerBreakdown(adults: 3, children: 2).isValid,
          isFalse,
        );
        expect(
          const PassengerBreakdown(adults: 1, children: 0, infants: 2).isValid,
          isFalse,
        );
      },
    );
  });
}
