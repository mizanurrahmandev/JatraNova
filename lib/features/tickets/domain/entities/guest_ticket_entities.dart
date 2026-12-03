import 'package:equatable/equatable.dart';

/// Master E-Ticket status values from `tickets.status`.
enum TicketStatus {
  issued,
  used,
  partiallyUsed,
  expired,
  revokedExchanged,
  cancelled,
  invalidated,
}

/// Per-leg boarding status values from `ticket_legs.boarding_status`.
enum TicketLegBoardingStatus {
  pending,
  boarded,
  missed,
  cancelled,
  invalidated,
}

/// Booking type values from `bookings.booking_type`.
enum BookingType { direct, connecting }

/// Booking status values from `bookings.booking_status`.
enum BookingStatus {
  pendingPayment,
  paymentFailed,
  paymentCancelled,
  confirmed,
  cancelled,
  partiallyCancelled,
}

/// Outcome of a Guest Ticket Lookup by Ticket Number + Mobile Number.
enum GuestTicketLookupStatus { found, revokedExchanged, notFound }

/// Read-only leg details for a looked-up guest ticket.
///
/// Intentionally excludes internal SQLite UUIDs.
class GuestTicketLegEntity extends Equatable {
  const GuestTicketLegEntity({
    required this.legOrder,
    required this.busName,
    required this.busType,
    required this.operatorName,
    required this.originName,
    required this.destinationName,
    required this.boardingPoint,
    required this.dropOffPoint,
    required this.departureAt,
    required this.arrivalAt,
    required this.seatNumber,
    required this.boardingStatus,
    this.transferPoint,
    this.bufferMinutes,
    this.validatedAt,
    this.missedAt,
  });

  final int legOrder;
  final String busName;
  final String busType;
  final String operatorName;
  final String originName;
  final String destinationName;
  final String boardingPoint;
  final String dropOffPoint;
  final DateTime departureAt;
  final DateTime arrivalAt;
  final String seatNumber;
  final TicketLegBoardingStatus boardingStatus;
  final String? transferPoint;
  final int? bufferMinutes;
  final DateTime? validatedAt;
  final DateTime? missedAt;

  @override
  List<Object?> get props => <Object?>[
    legOrder,
    busName,
    busType,
    operatorName,
    originName,
    destinationName,
    boardingPoint,
    dropOffPoint,
    departureAt,
    arrivalAt,
    seatNumber,
    boardingStatus,
    transferPoint,
    bufferMinutes,
    validatedAt,
    missedAt,
  ];
}

/// Read-only guest ticket details returned when Ticket Number and Mobile
/// Number match a non-revoked ticket record.
///
/// Intentionally excludes internal database IDs, `owner_user_id`, and QR
/// token hashes.
class GuestTicketEntity extends Equatable {
  const GuestTicketEntity({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.bookingType,
    required this.bookingStatus,
    required this.ticketStatus,
    required this.holderName,
    required this.holderMobile,
    required this.originalTicketPriceMinor,
    required this.issuedAt,
    required this.hasActiveQrToken,
    required this.legs,
  });

  final String ticketNumber;
  final String bookingNumber;
  final BookingType bookingType;
  final BookingStatus bookingStatus;
  final TicketStatus ticketStatus;
  final String holderName;
  final String holderMobile;
  final int originalTicketPriceMinor;
  final DateTime issuedAt;
  final bool hasActiveQrToken;
  final List<GuestTicketLegEntity> legs;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    bookingNumber,
    bookingType,
    bookingStatus,
    ticketStatus,
    holderName,
    holderMobile,
    originalTicketPriceMinor,
    issuedAt,
    hasActiveQrToken,
    legs,
  ];
}

/// Typed result of a Guest Ticket Lookup.
///
/// Distinguishes [GuestTicketLookupStatus.found],
/// [GuestTicketLookupStatus.revokedExchanged] (with zero PII/QR), and
/// [GuestTicketLookupStatus.notFound].
class GuestTicketLookupResult extends Equatable {
  const GuestTicketLookupResult._({required this.status, this.ticket});

  const GuestTicketLookupResult.found(GuestTicketEntity ticket)
    : this._(status: GuestTicketLookupStatus.found, ticket: ticket);

  const GuestTicketLookupResult.revokedExchanged()
    : this._(status: GuestTicketLookupStatus.revokedExchanged);

  const GuestTicketLookupResult.notFound()
    : this._(status: GuestTicketLookupStatus.notFound);

  final GuestTicketLookupStatus status;
  final GuestTicketEntity? ticket;

  @override
  List<Object?> get props => <Object?>[status, ticket];
}
