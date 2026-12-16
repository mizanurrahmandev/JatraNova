import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/authenticated_ticket_usecase_guard.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_cancellation_preview_usecase.dart';

/// Loads a non-mutating cancellation eligibility and policy preview from the
/// repository using the authenticated session owner and injected [IBookingClock].
@LazySingleton(as: ILoadCancellationPreviewUsecase)
class LoadCancellationPreviewUsecaseImpl
    implements ILoadCancellationPreviewUsecase {
  LoadCancellationPreviewUsecaseImpl(
    this._ticketsRepository,
    this._sessionBloc,
    this._clock,
  );

  final ITicketsRepository _ticketsRepository;
  final SessionBloc _sessionBloc;
  final IBookingClock _clock;

  @override
  Future<Either<Failure, CancellationPreviewEntity>> call({
    required String ticketNumber,
  }) async {
    final guard = resolveAuthenticatedTicketCommand(
      sessionBloc: _sessionBloc,
      ticketNumber: ticketNumber,
    );
    return guard.fold(
      (Failure failure) async =>
          Left<Failure, CancellationPreviewEntity>(failure),
      (AuthenticatedTicketCommandContext ctx) =>
          _ticketsRepository.loadAuthenticatedCancellationPreview(
            authenticatedUserId: ctx.authenticatedUserId,
            ticketNumber: ctx.ticketNumber,
            nowUtcMs: _clock.nowUtcMs(),
          ),
    );
  }
}
