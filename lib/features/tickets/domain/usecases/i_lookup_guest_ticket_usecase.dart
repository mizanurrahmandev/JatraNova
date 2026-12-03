import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

/// Use case contract for Guest Ticket Lookup by Ticket Number + Mobile Number.
abstract class ILookupGuestTicketUsecase {
  Future<Either<Failure, GuestTicketLookupResult>> call({
    required String ticketNumber,
    required String mobileNumber,
    required String languageCode,
  });
}
