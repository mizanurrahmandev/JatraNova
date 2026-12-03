import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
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
}
