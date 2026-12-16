import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/domain/validators/seat_hold_input_validator.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

/// Typed route arguments for Demo Payment (`RoutePath.demoPayment`).
///
/// Carries the validated Booking Review snapshot, authoritative integer-poisha
/// [expectedTotalAmountMinor], selected seat IDs, and checkout ownership context.
class DemoPaymentArgs extends Equatable {
  const DemoPaymentArgs({
    required this.isConnecting,
    required this.leg1TripId,
    this.leg2TripId,
    required this.passengerBreakdown,
    required this.leg1SelectedSeatIds,
    this.leg2SelectedSeatIds = const <String>[],
    required this.passengers,
    required this.expectedTotalAmountMinor,
    this.isAuthenticatedCheckout = false,
  });

  final bool isConnecting;
  final String leg1TripId;
  final String? leg2TripId;
  final PassengerBreakdown passengerBreakdown;
  final List<String> leg1SelectedSeatIds;
  final List<String> leg2SelectedSeatIds;
  final List<BookingDraftPassengerEntity> passengers;
  final int expectedTotalAmountMinor;
  final bool isAuthenticatedCheckout;

  int get requiredSeatCount => passengerBreakdown.seatCount;
  int get infantCount => passengerBreakdown.infants;

  SeatSelectionArgs toSeatSelectionArgs() => SeatSelectionArgs(
    isConnecting: isConnecting,
    leg1TripId: leg1TripId.trim(),
    leg2TripId: isConnecting ? leg2TripId?.trim() : null,
    requiredSeatCount: passengerBreakdown.seatCount,
    infantCount: passengerBreakdown.infants,
    passengerBreakdown: passengerBreakdown,
  );

  BookingReviewArgs toBookingReviewArgs() => BookingReviewArgs(
    isConnecting: isConnecting,
    leg1TripId: leg1TripId.trim(),
    leg2TripId: isConnecting ? leg2TripId?.trim() : null,
    passengerBreakdown: passengerBreakdown,
    leg1SelectedSeatIds: leg1SelectedSeatIds,
    leg2SelectedSeatIds: leg2SelectedSeatIds,
    passengers: passengers,
    isAuthenticatedCheckout: isAuthenticatedCheckout,
  );

  Either<Failure, Unit> validate() {
    if (expectedTotalAmountMinor < 0) {
      return const Left<Failure, Unit>(
        Failure(type: FailureType.validation, code: 'demo_payment_invalid_args'),
      );
    }

    final trimmedLeg1 = leg1TripId.trim();
    if (trimmedLeg1.isEmpty) {
      return const Left<Failure, Unit>(
        Failure(type: FailureType.validation, code: 'demo_payment_invalid_args'),
      );
    }

    final trimmedLeg2 = leg2TripId?.trim();
    if (isConnecting) {
      if (trimmedLeg2 == null ||
          trimmedLeg2.isEmpty ||
          trimmedLeg2 == trimmedLeg1) {
        return const Left<Failure, Unit>(
          Failure(
            type: FailureType.validation,
            code: 'demo_payment_invalid_args',
          ),
        );
      }
    } else {
      if ((trimmedLeg2 != null && trimmedLeg2.isNotEmpty) ||
          leg2SelectedSeatIds.isNotEmpty) {
        return const Left<Failure, Unit>(
          Failure(
            type: FailureType.validation,
            code: 'demo_payment_invalid_args',
          ),
        );
      }
    }

    if (!passengerBreakdown.isValid) {
      return const Left<Failure, Unit>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_passenger_breakdown',
        ),
      );
    }

    final leg1SeatsValid = SeatHoldInputValidator.normalizeAndValidateSeatIds(
      leg1SelectedSeatIds,
    );
    if (leg1SeatsValid.isLeft() ||
        leg1SelectedSeatIds.length != passengerBreakdown.seatCount) {
      return const Left<Failure, Unit>(
        Failure(type: FailureType.validation, code: 'demo_payment_invalid_args'),
      );
    }

    if (isConnecting) {
      final leg2SeatsValid = SeatHoldInputValidator.normalizeAndValidateSeatIds(
        leg2SelectedSeatIds,
      );
      if (leg2SeatsValid.isLeft() ||
          leg2SelectedSeatIds.length != passengerBreakdown.seatCount) {
        return const Left<Failure, Unit>(
          Failure(
            type: FailureType.validation,
            code: 'demo_payment_invalid_args',
          ),
        );
      }
    }

    if (passengers.length != passengerBreakdown.seatCount) {
      return const Left<Failure, Unit>(
        Failure(type: FailureType.validation, code: 'demo_payment_invalid_args'),
      );
    }

    final seenIndices = <int>{};
    for (final passenger in passengers) {
      final idx = passenger.passengerGroupIndex;
      if (idx < 1 ||
          idx > passengerBreakdown.seatCount ||
          !seenIndices.add(idx)) {
        return const Left<Failure, Unit>(
          Failure(
            type: FailureType.validation,
            code: 'demo_payment_invalid_args',
          ),
        );
      }
      if (passenger.fullName.trim().isEmpty ||
          passenger.mobile.trim().isEmpty) {
        return const Left<Failure, Unit>(
          Failure(type: FailureType.validation, code: 'passenger_info_required'),
        );
      }
      if (!isAuthenticatedCheckout &&
          passenger.savedPassengerId != null &&
          passenger.savedPassengerId!.trim().isNotEmpty) {
        return const Left<Failure, Unit>(
          Failure(
            type: FailureType.validation,
            code: 'guest_saved_passenger_not_allowed',
          ),
        );
      }
    }

    return const Right<Failure, Unit>(unit);
  }

  bool get isValid => validate().isRight();

  @override
  List<Object?> get props => <Object?>[
    isConnecting,
    leg1TripId,
    leg2TripId,
    passengerBreakdown,
    leg1SelectedSeatIds,
    leg2SelectedSeatIds,
    passengers,
    expectedTotalAmountMinor,
    isAuthenticatedCheckout,
  ];
}
