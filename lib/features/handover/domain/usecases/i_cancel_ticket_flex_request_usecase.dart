import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Cancels an active (`pending` or `approved`) Ticket Flex request owned by
/// the authenticated sender (`D4`).
abstract class ICancelTicketFlexRequestUsecase {
  Future<Either<Failure, SenderTicketFlexRequestEntity>> call({
    required String requestId,
    required String languageCode,
  });
}
