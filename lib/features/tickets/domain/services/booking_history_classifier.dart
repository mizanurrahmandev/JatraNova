import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/my_ticket_classifier.dart';

/// Pure classification, filtering, and deterministic sorting rules for
/// authenticated Booking History (`Phase 2.5 Step 2.8`).
abstract final class BookingHistoryClassifier {
  /// Classifies one authoritative booking record into [BookingHistoryCategory].
  ///
  /// Rules:
  /// 1. [BookingStatus.cancelled] always classifies as
  ///    [BookingHistoryCategory.cancelled].
  /// 2. [BookingStatus.pendingPayment], [BookingStatus.paymentFailed], and
  ///    [BookingStatus.paymentCancelled] fail safely to
  ///    [BookingHistoryCategory.otherHistory] when no active/completed owned
  ///    tickets exist.
  /// 3. Owned tickets are classified via [MyTicketClassifier.classify]:
  ///    - If any owned ticket is [MyTicketCategory.upcoming] (including a valid
  ///      remaining ticket under `partiallyCancelled` or a connecting ticket
  ///      where only one leg is cancelled while another remains pending in the
  ///      future), the booking classifies as [BookingHistoryCategory.upcoming].
  ///    - Else if any owned ticket is [MyTicketCategory.completed], it
  ///      classifies as [BookingHistoryCategory.completed].
  /// 4. If all owned tickets were revoked via Ticket Flex (`revokedExchanged`),
  ///    or persisted Ticket Flex history completed a sender transfer out with no
  ///    active/completed tickets remaining, it classifies as
  ///    [BookingHistoryCategory.ticketFlex]. Pending/approved/rejected/declined
  ///    Ticket Flex requests alone NEVER mark an exchange as completed.
  /// 5. [BookingStatus.partiallyCancelled] only classifies as
  ///    [BookingHistoryCategory.cancelled] when no upcoming or completed owned
  ///    tickets remain and an owned ticket or stored cancellation record exists.
  /// 6. All other expired, invalidated, past unboarded, or ambiguous states
  ///    fail closed into [BookingHistoryCategory.otherHistory].
  static BookingHistoryCategory classify({
    required BookingStatus bookingStatus,
    required List<MyTicketSummaryEntity> ownedTickets,
    required List<BookingHistoryLegEntity> bookingLegs,
    BookingHistoryTicketFlexSummaryEntity? ticketFlexSummary,
    required bool hasStoredCancellations,
    required int nowUtcMs,
  }) {
    if (bookingStatus == BookingStatus.cancelled) {
      return BookingHistoryCategory.cancelled;
    }

    if (bookingStatus == BookingStatus.pendingPayment ||
        bookingStatus == BookingStatus.paymentFailed ||
        bookingStatus == BookingStatus.paymentCancelled) {
      return BookingHistoryCategory.otherHistory;
    }

    if (bookingLegs.isEmpty) {
      return BookingHistoryCategory.otherHistory;
    }

    final categories = ownedTickets
        .map(
          (MyTicketSummaryEntity t) => MyTicketClassifier.classify(
            ticketStatus: t.ticketStatus,
            bookingStatus: bookingStatus,
            legs: t.legs,
            nowUtcMs: nowUtcMs,
          ),
        )
        .toList(growable: false);

    if (categories.contains(MyTicketCategory.upcoming)) {
      return BookingHistoryCategory.upcoming;
    }

    if (categories.contains(MyTicketCategory.completed)) {
      return BookingHistoryCategory.completed;
    }

    final hasOnlyRevokedOwnedTickets =
        ownedTickets.isNotEmpty &&
        ownedTickets.every(
          (MyTicketSummaryEntity t) =>
              t.ticketStatus == TicketStatus.revokedExchanged,
        );
    final isAuthoritativeCompletedSenderTransfer =
        ticketFlexSummary != null &&
        ticketFlexSummary.isSenderSide &&
        (ticketFlexSummary.hasCompletedHistory ||
            ticketFlexSummary.status == TicketFlexStatus.completed);

    if (hasOnlyRevokedOwnedTickets ||
        (ownedTickets.isEmpty && isAuthoritativeCompletedSenderTransfer)) {
      return BookingHistoryCategory.ticketFlex;
    }

    final allOwnedCancelled =
        ownedTickets.isNotEmpty &&
        ownedTickets.every(
          (MyTicketSummaryEntity t) => t.ticketStatus == TicketStatus.cancelled,
        );
    if (allOwnedCancelled ||
        (bookingStatus == BookingStatus.partiallyCancelled &&
            hasStoredCancellations)) {
      return BookingHistoryCategory.cancelled;
    }

    return BookingHistoryCategory.otherHistory;
  }

  /// Whether [entry] matches [filter].
  ///
  /// - [BookingHistoryFilter.all]: predictable inclusive filter matching all
  ///   owned entries.
  /// - [BookingHistoryFilter.ticketFlex]: matches bookings whose primary
  ///   category is [BookingHistoryCategory.ticketFlex] OR which have persisted
  ///   non-PII Ticket Flex activity (`pending`/`approved`/`completed`/etc.) so
  ///   active upcoming or completed transferred bookings remain discoverable.
  static bool matchesFilter({
    required BookingHistoryEntryEntity entry,
    required BookingHistoryFilter filter,
  }) {
    return switch (filter) {
      BookingHistoryFilter.all => true,
      BookingHistoryFilter.upcoming =>
        entry.category == BookingHistoryCategory.upcoming,
      BookingHistoryFilter.completed =>
        entry.category == BookingHistoryCategory.completed,
      BookingHistoryFilter.cancelled =>
        entry.category == BookingHistoryCategory.cancelled,
      BookingHistoryFilter.ticketFlex =>
        entry.category == BookingHistoryCategory.ticketFlex ||
            entry.hasTicketFlexActivity,
    };
  }

  /// Deterministic sorting with stable secondary keys:
  /// - [BookingHistoryFilter.upcoming]: soonest `departureAt` ascending, then
  ///   `createdAt` descending, then `bookingNumber` ascending.
  /// - All other filters: most recent `createdAt` descending, then
  ///   `departureAt` descending, then `bookingNumber` ascending.
  static List<BookingHistoryEntryEntity> sortEntries({
    required List<BookingHistoryEntryEntity> entries,
    required BookingHistoryFilter filter,
  }) {
    final sorted = List<BookingHistoryEntryEntity>.from(entries);
    sorted.sort((BookingHistoryEntryEntity a, BookingHistoryEntryEntity b) {
      if (filter == BookingHistoryFilter.upcoming) {
        final aDep = a.departureAtUtcMs ?? a.createdAtUtcMs;
        final bDep = b.departureAtUtcMs ?? b.createdAtUtcMs;
        final depCmp = aDep.compareTo(bDep);
        if (depCmp != 0) return depCmp;
        final createdCmp = b.createdAtUtcMs.compareTo(a.createdAtUtcMs);
        if (createdCmp != 0) return createdCmp;
        return a.bookingNumber.compareTo(b.bookingNumber);
      }

      final createdCmp = b.createdAtUtcMs.compareTo(a.createdAtUtcMs);
      if (createdCmp != 0) return createdCmp;
      final aDep = a.departureAtUtcMs ?? 0;
      final bDep = b.departureAtUtcMs ?? 0;
      final depCmp = bDep.compareTo(aDep);
      if (depCmp != 0) return depCmp;
      return a.bookingNumber.compareTo(b.bookingNumber);
    });
    return List<BookingHistoryEntryEntity>.unmodifiable(sorted);
  }
}
