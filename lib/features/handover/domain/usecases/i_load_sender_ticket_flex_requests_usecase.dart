import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Loads sender-owned outgoing/historical Ticket Flex requests for the
/// current authenticated session (`D7A`).
abstract class ILoadSenderTicketFlexRequestsUsecase {
  Future<Either<Failure, List<SenderTicketFlexRequestEntity>>> call({
    required String languageCode,
  });
}
