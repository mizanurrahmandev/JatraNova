import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Loads `pending` Ticket Flex requests for the local in-app Demo Operator
/// simulation screen under Settings (`D6`, `Q-06`).
abstract class ILoadDemoOperatorRequestsUsecase {
  Future<Either<Failure, List<DemoOperatorFlexRequestEntity>>> call({
    required String languageCode,
  });
}
