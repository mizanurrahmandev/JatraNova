import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/authenticated_ticket_usecase_guard.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_cancel_ticket_usecase.dart';

/// Cancels one authenticated passenger's Master E-Ticket (`D1`–`D4`, `D7B`).
///
/// Resolves owner identity strictly from [SessionBloc] and current UTC epoch
/// milliseconds strictly from [IBookingClock], delegating all authoritative
/// eligibility, policy, and atomic SQLite checks to [ITicketsRepository].
@LazySingleton(as: ICancelTicketUsecase)
class CancelTicketUsecaseImpl implements ICancelTicketUsecase {
  CancelTicketUsecaseImpl(
    this._ticketsRepository,
    this._sessionBloc,
    this._clock,
  );

  final ITicketsRepository _ticketsRepository;
  final SessionBloc _sessionBloc;
  final IBookingClock _clock;

  @override
  Future<Either<Failure, CancelTicketResultEntity>> call({
    required String ticketNumber,
    String? reason,
    required String languageCode,
  }) async {
    final guard = resolveAuthenticatedTicketCommand(
      sessionBloc: _sessionBloc,
      ticketNumber: ticketNumber,
    );
    return guard.fold(
      (Failure failure) async => Left<Failure, CancelTicketResultEntity>(failure),
      (AuthenticatedTicketCommandContext ctx) {
        final trimmedReason = reason?.trim();
        final normalizedReason =
            (trimmedReason == null || trimmedReason.isEmpty)
            ? null
            : trimmedReason;
        final normalizedLanguage = languageCode.trim().isEmpty
            ? 'en'
            : languageCode.trim().toLowerCase();

        return _ticketsRepository.cancelAuthenticatedTicket(
          authenticatedUserId: ctx.authenticatedUserId,
          ticketNumber: ctx.ticketNumber,
          reason: normalizedReason,
          languageCode: normalizedLanguage,
          nowUtcMs: _clock.nowUtcMs(),
        );
      },
    );
  }
}
