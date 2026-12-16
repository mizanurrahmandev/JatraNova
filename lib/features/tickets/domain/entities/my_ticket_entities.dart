import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

/// Filter tabs supported by the authenticated My Tickets listing.
enum MyTicketsFilter { upcoming, completed, history }

/// Canonical lifecycle classification for an owned ticket record.
enum MyTicketCategory { upcoming, completed, history }

/// Authoritative ticket summary for an authenticated passenger's My Tickets
/// listing (`Phase 2.5 Step 2.1`).
///
/// Reuses [GuestTicketLegEntity] so direct (1-leg) and connecting (2-leg)
/// journeys preserve independent leg schedules, seats, boarding statuses, and
/// transfer metadata without duplicating domain leg structures.
///
/// Intentionally excludes SQLite internal UUIDs, `owner_user_id`, raw QR
/// tokens, encrypted QR blobs, and `token_hash`.
class MyTicketSummaryEntity extends Equatable {
  const MyTicketSummaryEntity({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.passengerGroupIndex,
    required this.bookingType,
    required this.bookingStatus,
    required this.ticketStatus,
    required this.holderName,
    required this.holderMobile,
    this.holderEmail,
    required this.originalTicketPriceMinor,
    required this.issuedAt,
    required this.hasActiveQr,
    required this.category,
    required this.legs,
  });

  final String ticketNumber;
  final String bookingNumber;
  final int passengerGroupIndex;
  final BookingType bookingType;
  final BookingStatus bookingStatus;
  final TicketStatus ticketStatus;
  final String holderName;
  final String holderMobile;
  final String? holderEmail;
  final int originalTicketPriceMinor;
  final DateTime issuedAt;
  final bool hasActiveQr;
  final MyTicketCategory category;
  final List<GuestTicketLegEntity> legs;

  bool get isConnecting => bookingType == BookingType.connecting;

  /// Whether this ticket was revoked after a completed Ticket Flex transfer.
  bool get isRevokedFromTicketFlex =>
      ticketStatus == TicketStatus.revokedExchanged;

  int get issuedAtUtcMs => issuedAt.toUtc().millisecondsSinceEpoch;

  DateTime? get firstDepartureAt =>
      legs.isNotEmpty ? legs.first.departureAt : null;

  DateTime? get lastArrivalAt => legs.isNotEmpty ? legs.last.arrivalAt : null;

  int? get firstDepartureAtUtcMs =>
      firstDepartureAt?.toUtc().millisecondsSinceEpoch;

  int? get lastArrivalAtUtcMs => lastArrivalAt?.toUtc().millisecondsSinceEpoch;

  String get routeSummary => legs.isEmpty
      ? ''
      : '${legs.first.originName} → ${legs.last.destinationName}';

  String get seatNumbersSummary =>
      legs.map((GuestTicketLegEntity leg) => leg.seatNumber).join(', ');

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    bookingNumber,
    passengerGroupIndex,
    bookingType,
    bookingStatus,
    ticketStatus,
    holderName,
    holderMobile,
    holderEmail,
    originalTicketPriceMinor,
    issuedAt,
    hasActiveQr,
    category,
    legs,
  ];
}

/// Typed result for loading an authenticated passenger's My Tickets list.
class MyTicketsLoadResult extends Equatable {
  const MyTicketsLoadResult({
    required this.filter,
    required this.tickets,
    required this.totalOwnedCount,
  });

  final MyTicketsFilter filter;
  final List<MyTicketSummaryEntity> tickets;
  final int totalOwnedCount;

  bool get isEmpty => tickets.isEmpty;
  bool get hasAnyOwnedTickets => totalOwnedCount > 0;

  @override
  List<Object?> get props => <Object?>[filter, tickets, totalOwnedCount];
}
