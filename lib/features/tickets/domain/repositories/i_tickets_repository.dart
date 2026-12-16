import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

/// Domain contract for local ticket operations.
abstract class ITicketsRepository {
  /// Looks up a single ticket matching both [ticketNumber] and [mobileNumber]
  /// on the same ticket record.
  Future<Either<Failure, GuestTicketLookupResult>> lookupGuestTicket({
    required String ticketNumber,
    required String mobileNumber,
    required String languageCode,
  });

  /// Loads all tickets owned by [authenticatedUserId] from SQLite, classifies
  /// each record against [nowUtcMs], and returns the deterministically ordered
  /// subset matching [filter].
  Future<Either<Failure, MyTicketsLoadResult>> loadAuthenticatedTickets({
    required String authenticatedUserId,
    required MyTicketsFilter filter,
    required String languageCode,
    int? nowUtcMs,
  });

  /// Loads full Ticket Details for a single ticket strictly owned by
  /// [authenticatedUserId] (`tickets.owner_user_id = ?`).
  ///
  /// Returns [TicketDetailsLoadResult.notFound] when the ticket does not exist
  /// or belongs to another owner, without revealing ticket existence.
  Future<Either<Failure, TicketDetailsLoadResult>> loadAuthenticatedTicketDetails({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
  });

  /// Loads full Ticket Details for a guest ticket matching both [ticketNumber]
  /// and canonical [mobileNumber] on the same ticket record.
  Future<Either<Failure, TicketDetailsLoadResult>> loadGuestTicketDetails({
    required String ticketNumber,
    required String mobileNumber,
    required String languageCode,
  });

  /// Loads authenticated Booking History records strictly owned by
  /// [authenticatedUserId] (`bookings.user_id = ?` or owning a ticket via
  /// completed Ticket Flex), excluding guest bookings and duplicate leg/ticket
  /// cards.
  Future<Either<Failure, BookingHistoryLoadResult>>
  loadAuthenticatedBookingHistory({
    required String authenticatedUserId,
    required BookingHistoryFilter filter,
    required String languageCode,
    int? nowUtcMs,
  });

  /// Loads an authoritative E-Ticket from SQLite with ownership checks and
  /// non-mutating QR token decryption (`IQrTokenService.recoverAndVerify`).
  Future<Either<Failure, ETicketLoadResult>> loadETicket({
    required String ticketNumber,
    String? authenticatedUserId,
    String? guestMobile,
    required String languageCode,
  });

  /// Evaluates authoritative cancellation eligibility, policy tiers, and
  /// estimated demo refund for a ticket owned by [authenticatedUserId].
  Future<Either<Failure, CancellationPreviewEntity>>
  loadAuthenticatedCancellationPreview({
    required String authenticatedUserId,
    required String ticketNumber,
    required int nowUtcMs,
  });

  /// Atomically cancels one passenger's Master E-Ticket owned by
  /// [authenticatedUserId], revokes its QR, releases its seat(s), records
  /// `ticket_cancellations`, updates booking statuses, and creates a
  /// local cancellation notification (`D1`–`D4`, `D7B`).
  Future<Either<Failure, CancelTicketResultEntity>> cancelAuthenticatedTicket({
    required String authenticatedUserId,
    required String ticketNumber,
    String? reason,
    required String languageCode,
    required int nowUtcMs,
  });

  /// Transitions an eligible `refund_pending_demo` cancellation owned by
  /// [authenticatedUserId] to `refund_completed_demo` and recalculates
  /// aggregate `bookings.payment_status` in integer poisha (`D2`).
  Future<Either<Failure, DemoRefundCompletionResultEntity>>
  completeAuthenticatedDemoRefund({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  });
}
