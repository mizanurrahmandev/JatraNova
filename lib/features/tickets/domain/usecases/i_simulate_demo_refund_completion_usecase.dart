import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';

/// Use case contract for triggering the manual `Simulate Demo Refund
/// Completion` transition on a pending cancellation refund (`D2`).
abstract class ISimulateDemoRefundCompletionUsecase {
  Future<Either<Failure, DemoRefundCompletionResultEntity>> call({
    required String ticketNumber,
    required String languageCode,
  });
}
