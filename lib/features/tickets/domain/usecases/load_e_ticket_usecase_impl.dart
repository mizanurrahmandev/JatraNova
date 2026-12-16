import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_e_ticket_usecase.dart';

@LazySingleton(as: ILoadETicketUsecase)
class LoadETicketUsecaseImpl implements ILoadETicketUsecase {
  LoadETicketUsecaseImpl(this._ticketsRepository, this._sessionBloc);

  final ITicketsRepository _ticketsRepository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, ETicketLoadResult>> call({
    required ETicketViewerArgs args,
    required String languageCode,
  }) async {
    if (!args.isValid) {
      return const Left<Failure, ETicketLoadResult>(
        Failure(type: FailureType.validation, code: 'ticket_number_required'),
      );
    }

    final session = _sessionBloc.state;
    final trimmedUserId = session.userId?.trim();
    final authenticatedUserId =
        (session.isAuthenticated &&
            trimmedUserId != null &&
            trimmedUserId.isNotEmpty)
        ? trimmedUserId
        : null;

    return _ticketsRepository.loadETicket(
      ticketNumber: args.ticketNumber,
      authenticatedUserId: authenticatedUserId,
      guestMobile: authenticatedUserId == null ? args.guestMobile : null,
      languageCode: languageCode,
    );
  }
}
