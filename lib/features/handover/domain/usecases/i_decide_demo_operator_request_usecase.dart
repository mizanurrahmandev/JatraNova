import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Simulates manual Demo Operator approval or rejection of a `pending`
/// Ticket Flex request (`D6`, `Q-06`).
abstract class IDecideDemoOperatorRequestUsecase {
  Future<Either<Failure, DemoOperatorFlexDecisionEntity>> call({
    required String requestId,
    required DemoOperatorFlexDecision decision,
    required String languageCode,
  });
}
