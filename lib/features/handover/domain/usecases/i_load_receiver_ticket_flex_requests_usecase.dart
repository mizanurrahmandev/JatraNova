import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Loads incoming/historical Ticket Flex requests addressed to the current
/// authenticated receiver (`D6`, `D8`).
abstract class ILoadReceiverTicketFlexRequestsUsecase {
  Future<Either<Failure, List<ReceiverTicketFlexRequestEntity>>> call({
    required String languageCode,
  });
}
