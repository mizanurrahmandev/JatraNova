import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

/// Approved local demo payment methods (`Phase 2.4C Decision 3`).
enum DemoPaymentMethod {
  mobileBanking('mobile_banking'),
  card('card'),
  cashDemo('cash_demo');

  const DemoPaymentMethod(this.storageValue);

  final String storageValue;

  static DemoPaymentMethod? fromStorageValue(String raw) {
    for (final method in values) {
      if (method.storageValue == raw) {
        return method;
      }
    }
    return null;
  }
}

/// Approved Demo Simulation Outcome options (`Phase 2.4C Decision 3`).
enum DemoPaymentOutcome {
  success('success'),
  failed('failed'),
  cancelled('cancelled');

  const DemoPaymentOutcome(this.storageValue);

  final String storageValue;

  static DemoPaymentOutcome? fromStorageValue(String raw) {
    for (final outcome in values) {
      if (outcome.storageValue == raw) {
        return outcome;
      }
    }
    return null;
  }
}

/// Domain command for executing or replaying one Demo Payment attempt inside an
/// atomic SQLite transaction (`Phase 2.4C Decisions 3 & 4`).
class DemoPaymentAttemptRequest extends Equatable {
  const DemoPaymentAttemptRequest({
    required this.bookingId,
    required this.bookingNumber,
    required this.idempotencyKey,
    required this.isConnecting,
    required this.leg1TripId,
    this.leg2TripId,
    required this.leg1SelectedSeatIds,
    this.leg2SelectedSeatIds = const <String>[],
    required this.passengerBreakdown,
    required this.passengers,
    required this.expectedTotalAmountMinor,
    required this.method,
    required this.simulatedOutcome,
  });

  final String bookingId;
  final String bookingNumber;
  final String idempotencyKey;
  final bool isConnecting;
  final String leg1TripId;
  final String? leg2TripId;
  final List<String> leg1SelectedSeatIds;
  final List<String> leg2SelectedSeatIds;
  final PassengerBreakdown passengerBreakdown;
  final List<BookingDraftPassengerEntity> passengers;
  final int expectedTotalAmountMinor;
  final DemoPaymentMethod method;
  final DemoPaymentOutcome simulatedOutcome;

  int get seatCount => passengerBreakdown.seatCount;
  int get infantCount => passengerBreakdown.infants;

  @override
  List<Object?> get props => <Object?>[
    bookingId,
    bookingNumber,
    idempotencyKey,
    isConnecting,
    leg1TripId,
    leg2TripId,
    leg1SelectedSeatIds,
    leg2SelectedSeatIds,
    passengerBreakdown,
    passengers,
    expectedTotalAmountMinor,
    method,
    simulatedOutcome,
  ];
}

/// Committed Master E-Ticket metadata returned after an atomic `success`
/// booking confirmation commit.
class ConfirmedTicketSummary extends Equatable {
  const ConfirmedTicketSummary({
    required this.ticketId,
    required this.ticketNumber,
    required this.passengerGroupIndex,
    required this.holderName,
    required this.holderMobile,
    required this.originalTicketPriceMinor,
    required this.leg1SeatNumber,
    this.leg2SeatNumber,
  });

  final String ticketId;
  final String ticketNumber;
  final int passengerGroupIndex;
  final String holderName;
  final String holderMobile;
  final int originalTicketPriceMinor;
  final String leg1SeatNumber;
  final String? leg2SeatNumber;

  @override
  List<Object?> get props => <Object?>[
    ticketId,
    ticketNumber,
    passengerGroupIndex,
    holderName,
    holderMobile,
    originalTicketPriceMinor,
    leg1SeatNumber,
    leg2SeatNumber,
  ];
}

/// Domain result of a committed or replayed Demo Payment attempt.
class DemoPaymentResult extends Equatable {
  const DemoPaymentResult({
    required this.bookingId,
    required this.bookingNumber,
    required this.paymentId,
    required this.idempotencyKey,
    required this.method,
    required this.outcome,
    required this.bookingStatus,
    required this.paymentStatus,
    required this.totalAmountMinor,
    required this.isConnecting,
    required this.originCity,
    required this.destinationCity,
    required this.departureAt,
    required this.arrivalAt,
    this.hubStopName,
    required this.leg1BusName,
    this.leg2BusName,
    required this.createdAt,
    required this.completedAt,
    this.tickets = const <ConfirmedTicketSummary>[],
    this.isIdempotentReplay = false,
  });

  final String bookingId;
  final String bookingNumber;
  final String paymentId;
  final String idempotencyKey;
  final DemoPaymentMethod method;
  final DemoPaymentOutcome outcome;
  final String bookingStatus;
  final String paymentStatus;
  final int totalAmountMinor;
  final bool isConnecting;
  final String originCity;
  final String destinationCity;
  final DateTime departureAt;
  final DateTime arrivalAt;
  final String? hubStopName;
  final String leg1BusName;
  final String? leg2BusName;
  final DateTime createdAt;
  final DateTime completedAt;
  final List<ConfirmedTicketSummary> tickets;
  final bool isIdempotentReplay;

  bool get isConfirmed =>
      outcome == DemoPaymentOutcome.success &&
      bookingStatus == 'confirmed' &&
      paymentStatus == 'paid';

  @override
  List<Object?> get props => <Object?>[
    bookingId,
    bookingNumber,
    paymentId,
    idempotencyKey,
    method,
    outcome,
    bookingStatus,
    paymentStatus,
    totalAmountMinor,
    isConnecting,
    originCity,
    destinationCity,
    departureAt,
    arrivalAt,
    hubStopName,
    leg1BusName,
    leg2BusName,
    createdAt,
    completedAt,
    tickets,
    isIdempotentReplay,
  ];
}
