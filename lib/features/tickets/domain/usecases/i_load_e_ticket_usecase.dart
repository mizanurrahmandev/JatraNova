import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';

abstract class ILoadETicketUsecase {
  Future<Either<Failure, ETicketLoadResult>> call({
    required ETicketViewerArgs args,
    required String languageCode,
  });
}
