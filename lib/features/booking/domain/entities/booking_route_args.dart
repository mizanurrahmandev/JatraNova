import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/seat_hold_input_validator.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';

/// Typed route arguments for Bus Details (`RoutePath.busDetails`).
class BusDetailsArgs extends Equatable {
  const BusDetailsArgs({required this.tripId, required this.criteria});

  final String tripId;
  final SearchCriteria criteria;

  @override
  List<Object?> get props => <Object?>[tripId, criteria];
}

/// Typed route arguments for Connection Details (`RoutePath.connectionDetails`).
class ConnectionDetailsArgs extends Equatable {
  const ConnectionDetailsArgs({
    required this.leg1TripId,
    required this.leg2TripId,
    required this.criteria,
  });

  final String leg1TripId;
  final String leg2TripId;
  final SearchCriteria criteria;

  @override
  List<Object?> get props => <Object?>[leg1TripId, leg2TripId, criteria];
}

/// Typed route arguments for Seat Selection (`RoutePath.seatSelection`).
class SeatSelectionArgs extends Equatable {
  const SeatSelectionArgs({
    required this.isConnecting,
    required this.leg1TripId,
    this.leg2TripId,
    required this.requiredSeatCount,
    this.infantCount = 0,
    this.passengerBreakdown,
  });

  final bool isConnecting;
  final String leg1TripId;
  final String? leg2TripId;
  final int requiredSeatCount;
  final int infantCount;

  /// Full Search passenger breakdown preserving `adults`, `children`, and
  /// `infants` counts (`adults + children == requiredSeatCount`). Optional for
  /// legacy direct callers/tests; UI entry points always pass this explicitly.
  final PassengerBreakdown? passengerBreakdown;

  bool get hasConsistentPassengerBreakdown {
    final bd = passengerBreakdown;
    if (bd == null) {
      return true;
    }
    return bd.isValid &&
        bd.seatCount == requiredSeatCount &&
        bd.infants == infantCount;
  }

  @override
  List<Object?> get props => <Object?>[
    isConnecting,
    leg1TripId,
    leg2TripId,
    requiredSeatCount,
    infantCount,
    passengerBreakdown,
  ];
}

/// Typed route arguments for Passenger Information (`RoutePath.passengerInfo`).
///
/// Carries journey identity, preserved [PassengerBreakdown], authoritative
/// selected `trip_seats.id` references, and optional draft recovery flag without
/// duplicating SQLite inventory or hold-ownership records.
class PassengerInfoArgs extends Equatable {
  const PassengerInfoArgs({
    required this.isConnecting,
    required this.leg1TripId,
    this.leg2TripId,
    required this.passengerBreakdown,
    this.leg1SelectedSeatIds = const <String>[],
    this.leg2SelectedSeatIds = const <String>[],
    this.restoreFromDraft = false,
  });

  final bool isConnecting;
  final String leg1TripId;
  final String? leg2TripId;
  final PassengerBreakdown passengerBreakdown;
  final List<String> leg1SelectedSeatIds;
  final List<String> leg2SelectedSeatIds;
  final bool restoreFromDraft;

  BookingJourneyType get journeyType =>
      isConnecting ? BookingJourneyType.connecting : BookingJourneyType.direct;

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

  Either<Failure, Unit> validate() {
    final trimmedLeg1 = leg1TripId.trim();
    if (trimmedLeg1.isEmpty) {
      return const Left<Failure, Unit>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_passenger_info_args',
        ),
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
            code: 'invalid_passenger_info_args',
          ),
        );
      }
    } else {
      if ((trimmedLeg2 != null && trimmedLeg2.isNotEmpty) ||
          leg2SelectedSeatIds.isNotEmpty) {
        return const Left<Failure, Unit>(
          Failure(
            type: FailureType.validation,
            code: 'invalid_passenger_info_args',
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

    final allowEmptyForDraftRestore =
        restoreFromDraft &&
        leg1SelectedSeatIds.isEmpty &&
        leg2SelectedSeatIds.isEmpty;
    if (allowEmptyForDraftRestore) {
      return const Right<Failure, Unit>(unit);
    }

    final leg1SeatsValid = SeatHoldInputValidator.normalizeAndValidateSeatIds(
      leg1SelectedSeatIds,
    );
    if (leg1SeatsValid.isLeft() ||
        leg1SelectedSeatIds.length != passengerBreakdown.seatCount) {
      return const Left<Failure, Unit>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_passenger_info_seat_selection',
        ),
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
            code: 'invalid_passenger_info_seat_selection',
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
    restoreFromDraft,
  ];
}

/// Typed route arguments for Booking Review (`RoutePath.bookingReview`).
///
/// Carries the validated journey identity, [PassengerBreakdown], authoritative
/// selected `trip_seats.id` lists, and captured [BookingDraftPassengerEntity]
/// checkout snapshots from `PassengerInformationPage`.
class BookingReviewArgs extends Equatable {
  const BookingReviewArgs({
    required this.isConnecting,
    required this.leg1TripId,
    this.leg2TripId,
    required this.passengerBreakdown,
    required this.leg1SelectedSeatIds,
    this.leg2SelectedSeatIds = const <String>[],
    required this.passengers,
    this.isAuthenticatedCheckout = false,
  });

  final bool isConnecting;
  final String leg1TripId;
  final String? leg2TripId;
  final PassengerBreakdown passengerBreakdown;
  final List<String> leg1SelectedSeatIds;
  final List<String> leg2SelectedSeatIds;
  final List<BookingDraftPassengerEntity> passengers;
  final bool isAuthenticatedCheckout;

  BookingJourneyType get journeyType =>
      isConnecting ? BookingJourneyType.connecting : BookingJourneyType.direct;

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

  PassengerInfoArgs toPassengerInfoArgs({bool restoreFromDraft = true}) =>
      PassengerInfoArgs(
        isConnecting: isConnecting,
        leg1TripId: leg1TripId.trim(),
        leg2TripId: isConnecting ? leg2TripId?.trim() : null,
        passengerBreakdown: passengerBreakdown,
        leg1SelectedSeatIds: leg1SelectedSeatIds,
        leg2SelectedSeatIds: leg2SelectedSeatIds,
        restoreFromDraft: restoreFromDraft,
      );

  Either<Failure, Unit> validate() {
    final trimmedLeg1 = leg1TripId.trim();
    if (trimmedLeg1.isEmpty) {
      return const Left<Failure, Unit>(
        Failure(
          type: FailureType.validation,
          code: 'booking_review_invalid_args',
        ),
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
            code: 'booking_review_invalid_args',
          ),
        );
      }
    } else {
      if ((trimmedLeg2 != null && trimmedLeg2.isNotEmpty) ||
          leg2SelectedSeatIds.isNotEmpty) {
        return const Left<Failure, Unit>(
          Failure(
            type: FailureType.validation,
            code: 'booking_review_invalid_args',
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
        Failure(
          type: FailureType.validation,
          code: 'booking_review_invalid_args',
        ),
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
            code: 'booking_review_invalid_args',
          ),
        );
      }
    }

    if (passengers.length != passengerBreakdown.seatCount) {
      return const Left<Failure, Unit>(
        Failure(
          type: FailureType.validation,
          code: 'booking_review_invalid_args',
        ),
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
            code: 'booking_review_invalid_args',
          ),
        );
      }
      if (passenger.fullName.trim().isEmpty ||
          passenger.mobile.trim().isEmpty) {
        return const Left<Failure, Unit>(
          Failure(
            type: FailureType.validation,
            code: 'passenger_info_required',
          ),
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
    isAuthenticatedCheckout,
  ];
}
