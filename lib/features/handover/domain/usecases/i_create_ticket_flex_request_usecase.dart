import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Submits a `pending` Ticket Flex transfer request for an eligible direct
/// ticket owned by the authenticated session user (`D5`, `D6`, `D7B`).
abstract class ICreateTicketFlexRequestUsecase {
  Future<Either<Failure, SenderTicketFlexRequestEntity>> call({
    required String ticketNumber,
    required String receiverFullName,
    required String receiverMobile,
    String? optionalMessage,
    required String languageCode,
  });
}
