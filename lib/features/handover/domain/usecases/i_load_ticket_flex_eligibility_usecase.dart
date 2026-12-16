import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Loads non-mutating Ticket Flex eligibility and 30/50/20 split preview for
/// an authenticated ticket owner (`D5`, `D7B`).
abstract class ILoadTicketFlexEligibilityUsecase {
  Future<Either<Failure, TicketFlexEligibilityEntity>> call({
    required String ticketNumber,
    required String languageCode,
  });
}
