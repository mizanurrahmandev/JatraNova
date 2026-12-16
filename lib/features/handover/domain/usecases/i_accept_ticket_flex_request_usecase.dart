import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Atomically accepts an `approved` Ticket Flex request for the authenticated
/// receiver (`D6`, `D7A`, `D7B`).
abstract class IAcceptTicketFlexRequestUsecase {
  Future<Either<Failure, ReceiverAcceptTicketFlexResultEntity>> call({
    required String requestId,
    required String languageCode,
  });
}
