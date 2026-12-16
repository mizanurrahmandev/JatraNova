import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

/// Use case contract for loading full Ticket Details for the active session
/// owner or verified guest ticket credentials.
abstract class ILoadTicketDetailsUsecase {
  Future<Either<Failure, TicketDetailsLoadResult>> call({
    required String ticketNumber,
    String? guestMobile,
    required String languageCode,
  });
}
