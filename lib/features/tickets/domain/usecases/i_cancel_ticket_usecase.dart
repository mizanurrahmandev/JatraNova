import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';

/// Use case contract for cancelling one authenticated passenger's Master
/// E-Ticket (`D1`–`D4`, `D7B`).
abstract class ICancelTicketUsecase {
  Future<Either<Failure, CancelTicketResultEntity>> call({
    required String ticketNumber,
    String? reason,
    required String languageCode,
  });
}
