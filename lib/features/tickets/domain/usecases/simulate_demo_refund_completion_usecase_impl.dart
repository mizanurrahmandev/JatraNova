import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/authenticated_ticket_usecase_guard.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_simulate_demo_refund_completion_usecase.dart';

/// Triggers manual `Simulate Demo Refund Completion` for an authenticated owner
/// (`D2`), transitioning `refund_pending_demo` → `refund_completed_demo` and
/// recalculating aggregate `bookings.payment_status` in integer poisha.
@LazySingleton(as: ISimulateDemoRefundCompletionUsecase)
class SimulateDemoRefundCompletionUsecaseImpl
    implements ISimulateDemoRefundCompletionUsecase {
  SimulateDemoRefundCompletionUsecaseImpl(
    this._ticketsRepository,
    this._sessionBloc,
    this._clock,
  );

  final ITicketsRepository _ticketsRepository;
  final SessionBloc _sessionBloc;
  final IBookingClock _clock;

  @override
  Future<Either<Failure, DemoRefundCompletionResultEntity>> call({
    required String ticketNumber,
    required String languageCode,
  }) async {
    final guard = resolveAuthenticatedTicketCommand(
      sessionBloc: _sessionBloc,
      ticketNumber: ticketNumber,
    );
    return guard.fold(
      (Failure failure) async =>
          Left<Failure, DemoRefundCompletionResultEntity>(failure),
      (AuthenticatedTicketCommandContext ctx) {
        final normalizedLanguage = languageCode.trim().isEmpty
            ? 'en'
            : languageCode.trim().toLowerCase();

        return _ticketsRepository.completeAuthenticatedDemoRefund(
          authenticatedUserId: ctx.authenticatedUserId,
          ticketNumber: ctx.ticketNumber,
          languageCode: normalizedLanguage,
          nowUtcMs: _clock.nowUtcMs(),
        );
      },
    );
  }
}
