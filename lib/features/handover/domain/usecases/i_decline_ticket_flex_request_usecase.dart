import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Declines an `approved` Ticket Flex request addressed to the authenticated
/// receiver without revoking the sender's ticket (`D6`).
abstract class IDeclineTicketFlexRequestUsecase {
  Future<Either<Failure, ReceiverDeclineTicketFlexResultEntity>> call({
    required String requestId,
    required String languageCode,
  });
}
