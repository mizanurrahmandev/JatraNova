import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';

/// Use case contract for loading a non-mutating cancellation eligibility and
/// demo refund preview for the active authenticated ticket owner (`D1`–`D4`).
abstract class ILoadCancellationPreviewUsecase {
  Future<Either<Failure, CancellationPreviewEntity>> call({
    required String ticketNumber,
  });
}
