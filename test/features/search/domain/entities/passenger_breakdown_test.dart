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

    test('adult-only journey counts adults accurately without children or infants', () {
      const breakdown = PassengerBreakdown(adults: 2, children: 0, infants: 0);
      expect(breakdown.adults, 2);
      expect(breakdown.children, 0);
      expect(breakdown.infants, 0);
      expect(breakdown.seatCount, 2);
      expect(breakdown.totalCount, 2);
      expect(breakdown.isValid, isTrue);
    });

    test('children consume seats and infants do not consume seats', () {
      const breakdown = PassengerBreakdown(adults: 2, children: 2, infants: 2);
      expect(breakdown.adults, 2);
      expect(breakdown.children, 2);
      expect(breakdown.infants, 2);
      expect(breakdown.seatCount, 4);
      expect(breakdown.totalCount, 6);
      expect(breakdown.isValid, isTrue);
    });

    test('supports maximum four seat-occupying passengers regardless of adult/child split', () {
      const allAdults = PassengerBreakdown(adults: 4, children: 0, infants: 0);
      const mixedMax = PassengerBreakdown(adults: 1, children: 3, infants: 1);
      expect(allAdults.seatCount, PassengerSeatPolicy.maxSeatOccupyingPassengers);
      expect(allAdults.isValid, isTrue);
      expect(mixedMax.seatCount, PassengerSeatPolicy.maxSeatOccupyingPassengers);
      expect(mixedMax.totalCount, 5);
      expect(mixedMax.isValid, isTrue);
    });

    test(
      'rejects 0 adults, negative counts, >4 seat-occupying passengers, or infants > adults',
      () {
        expect(
          const PassengerBreakdown(adults: 0, children: 1).isValid,
          isFalse,
        );
        expect(
          const PassengerBreakdown(adults: -1, children: 0).isValid,
          isFalse,
        );
        expect(
          const PassengerBreakdown(adults: 1, children: -1).isValid,
          isFalse,
        );
        expect(
          const PassengerBreakdown(adults: 1, infants: -1).isValid,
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
