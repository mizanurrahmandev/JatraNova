import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';

/// Pure classification, filtering, and deterministic ordering rules for
/// authenticated My Tickets (`Phase 2.5 Step 2.1`).
///
/// Classification uses authoritative SQLite `tickets.status`,
/// `bookings.booking_status`, `ticket_legs.boarding_status`, and UTC epoch
/// milliseconds (`nowUtcMs`) without inventing unapproved statuses.
abstract final class MyTicketClassifier {
  /// Classifies a single ticket into [MyTicketCategory].
  ///
  /// Rules:
  /// - `revokedExchanged`, `cancelled`, `expired`, and `invalidated` always
  ///   map to [MyTicketCategory.history] (never upcoming or completed).
  /// - `used` and `partiallyUsed` map to [MyTicketCategory.completed].
  /// - `issued` is [MyTicketCategory.upcoming] only when the booking is active
  ///   (`confirmed` or `partiallyCancelled`), at least one leg is present and
  ///   not in a terminal non-boarded state, not all legs are already completed,
  ///   and the final leg's scheduled arrival (`arrivalAtUtcMs`) has not passed
  ///   `nowUtcMs`.
  /// - An `issued` ticket whose legs are all `boarded` (or `boarded` + `missed`
  ///   with zero `pending`) maps to [MyTicketCategory.completed].
  /// - Past-arrival unvalidated `issued` tickets or `issued` tickets under
  ///   non-confirmed/cancelled bookings map to [MyTicketCategory.history].
  static MyTicketCategory classify({
    required TicketStatus ticketStatus,
    required BookingStatus bookingStatus,
    required List<GuestTicketLegEntity> legs,
    required int nowUtcMs,
  }) {
    switch (ticketStatus) {
      case TicketStatus.revokedExchanged:
      case TicketStatus.cancelled:
      case TicketStatus.expired:
      case TicketStatus.invalidated:
        return MyTicketCategory.history;

      case TicketStatus.used:
      case TicketStatus.partiallyUsed:
        return MyTicketCategory.completed;

      case TicketStatus.issued:
        if (!isBookingStatusActive(bookingStatus) || legs.isEmpty) {
          return MyTicketCategory.history;
        }

        final hasPendingLeg = legs.any(
          (GuestTicketLegEntity leg) =>
              leg.boardingStatus == TicketLegBoardingStatus.pending,
        );
        final hasBoardedLeg = legs.any(
          (GuestTicketLegEntity leg) =>
              leg.boardingStatus == TicketLegBoardingStatus.boarded,
        );
        final allLegsBoardedOrMissed = legs.every(
          (GuestTicketLegEntity leg) =>
              leg.boardingStatus == TicketLegBoardingStatus.boarded ||
              leg.boardingStatus == TicketLegBoardingStatus.missed,
        );

        if (!hasPendingLeg) {
          return (hasBoardedLeg && allLegsBoardedOrMissed)
              ? MyTicketCategory.completed
              : MyTicketCategory.history;
        }

        final lastArrivalUtcMs =
            legs.last.arrivalAt.toUtc().millisecondsSinceEpoch;
        if (lastArrivalUtcMs < nowUtcMs) {
          return MyTicketCategory.history;
        }
        return MyTicketCategory.upcoming;
    }
  }

  /// Whether [bookingStatus] represents an active booking state under which
  /// non-cancelled individual passenger tickets may carry active boarding QRs.
  static bool isBookingStatusActive(BookingStatus bookingStatus) =>
      bookingStatus == BookingStatus.confirmed ||
      bookingStatus == BookingStatus.partiallyCancelled;

  /// Whether an individual ticket's authoritative statuses allow an active
  /// boarding QR code (before checking `ticket_qr_tokens`).
  ///
  /// Both `BookingStatus.confirmed` and `BookingStatus.partiallyCancelled`
  /// qualify only when the individual [ticketStatus] itself remains
  /// [TicketStatus.issued] (not cancelled, invalidated, expired, used, or
  /// Ticket Flex revoked) and its legs are not all cancelled/invalidated.
  static bool isTicketStatusEligibleForActiveQr({
    required TicketStatus ticketStatus,
    required BookingStatus bookingStatus,
    List<GuestTicketLegEntity> legs = const <GuestTicketLegEntity>[],
  }) {
    if (ticketStatus != TicketStatus.issued) {
      return false;
    }
    if (!isBookingStatusActive(bookingStatus)) {
      return false;
    }
    if (legs.isNotEmpty) {
      final hasNonCancelledLeg = legs.any(
        (GuestTicketLegEntity leg) =>
            leg.boardingStatus != TicketLegBoardingStatus.cancelled &&
            leg.boardingStatus != TicketLegBoardingStatus.invalidated,
      );
      if (!hasNonCancelledLeg) {
        return false;
      }
    }
    return true;
  }

  /// Shared single-source-of-truth QR eligibility check for My Tickets,
  /// Guest Lookup, and the E-Ticket Viewer (`Phase 2.5 Step 2.2`).
  static bool isEligibleForActiveQr({
    required TicketStatus ticketStatus,
    required BookingStatus bookingStatus,
    required bool hasActiveQrTokenRow,
    List<GuestTicketLegEntity> legs = const <GuestTicketLegEntity>[],
  }) =>
      hasActiveQrTokenRow &&
      isTicketStatusEligibleForActiveQr(
        ticketStatus: ticketStatus,
        bookingStatus: bookingStatus,
        legs: legs,
      );

  /// Whether [category] satisfies [filter]:
  /// - [MyTicketsFilter.upcoming]: only upcoming active journeys.
  /// - [MyTicketsFilter.completed]: only authoritatively completed journeys.
  /// - [MyTicketsFilter.history]: all non-upcoming historical records
  ///   (including completed, cancelled, expired, invalidated, Ticket Flex
  ///   revoked, and past-scheduled unboarded records).
  static bool matchesFilter({
    required MyTicketCategory category,
    required MyTicketsFilter filter,
  }) {
    switch (filter) {
      case MyTicketsFilter.upcoming:
        return category == MyTicketCategory.upcoming;
      case MyTicketsFilter.completed:
        return category == MyTicketCategory.completed;
      case MyTicketsFilter.history:
        return category != MyTicketCategory.upcoming;
    }
  }

  /// Returns a deterministically ordered copy of [tickets] for [filter]:
  /// - [MyTicketsFilter.upcoming]: soonest departure first, then `issuedAt`
  ///   descending, then `ticketNumber` ascending.
  /// - [MyTicketsFilter.completed] & [MyTicketsFilter.history]: most recent
  ///   `issuedAt` / departure first, then `ticketNumber` ascending.
  static List<MyTicketSummaryEntity> sortTickets({
    required List<MyTicketSummaryEntity> tickets,
    required MyTicketsFilter filter,
  }) {
    final sorted = List<MyTicketSummaryEntity>.from(tickets);
    sorted.sort((MyTicketSummaryEntity a, MyTicketSummaryEntity b) {
      if (filter == MyTicketsFilter.upcoming) {
        final aDep = a.firstDepartureAtUtcMs ?? a.issuedAtUtcMs;
        final bDep = b.firstDepartureAtUtcMs ?? b.issuedAtUtcMs;
        final depCmp = aDep.compareTo(bDep);
        if (depCmp != 0) return depCmp;
        final issuedCmp = b.issuedAtUtcMs.compareTo(a.issuedAtUtcMs);
        if (issuedCmp != 0) return issuedCmp;
        return a.ticketNumber.compareTo(b.ticketNumber);
      }

      final issuedCmp = b.issuedAtUtcMs.compareTo(a.issuedAtUtcMs);
      if (issuedCmp != 0) return issuedCmp;
      final aDep = a.firstDepartureAtUtcMs ?? 0;
      final bDep = b.firstDepartureAtUtcMs ?? 0;
      final depCmp = bDep.compareTo(aDep);
      if (depCmp != 0) return depCmp;
      return a.ticketNumber.compareTo(b.ticketNumber);
    });
    return List<MyTicketSummaryEntity>.unmodifiable(sorted);
  }
}
