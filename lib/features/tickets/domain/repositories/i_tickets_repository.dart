import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

/// Domain contract for local ticket operations.
abstract class ITicketsRepository {
  /// Looks up a single ticket matching both [ticketNumber] and [mobileNumber]
  /// on the same ticket record.
  Future<Either<Failure, GuestTicketLookupResult>> lookupGuestTicket({
    required String ticketNumber,
    required String mobileNumber,
    required String languageCode,
  });

  /// Loads an authoritative E-Ticket from SQLite with ownership checks and
  /// non-mutating QR token decryption (`IQrTokenService.recoverAndVerify`).
  Future<Either<Failure, ETicketLoadResult>> loadETicket({
    required String ticketNumber,
    String? authenticatedUserId,
    String? guestMobile,
    required String languageCode,
  });
}
