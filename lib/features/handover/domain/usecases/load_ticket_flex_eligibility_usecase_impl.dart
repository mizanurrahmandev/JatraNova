import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_handover_repository.dart';
import 'package:jatra_nova/features/handover/domain/usecases/handover_auth_guard.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_ticket_flex_eligibility_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/authenticated_ticket_usecase_guard.dart';

@LazySingleton(as: ILoadTicketFlexEligibilityUsecase)
class LoadTicketFlexEligibilityUsecaseImpl
    implements ILoadTicketFlexEligibilityUsecase {
  LoadTicketFlexEligibilityUsecaseImpl(
    this._handoverRepository,
    this._sessionBloc,
    this._clock,
  );

  final IHandoverRepository _handoverRepository;
  final SessionBloc _sessionBloc;
  final IBookingClock _clock;

  @override
  Future<Either<Failure, TicketFlexEligibilityEntity>> call({
    required String ticketNumber,
    required String languageCode,
  }) async {
    final guard = resolveAuthenticatedTicketCommand(
      sessionBloc: _sessionBloc,
      ticketNumber: ticketNumber,
    );
    return guard.fold(
      (Failure failure) async =>
          Left<Failure, TicketFlexEligibilityEntity>(failure),
      (AuthenticatedTicketCommandContext ctx) =>
          _handoverRepository.loadTicketFlexEligibility(
            authenticatedUserId: ctx.authenticatedUserId,
            ticketNumber: ctx.ticketNumber,
            languageCode: normalizeHandoverLanguageCode(languageCode),
            nowUtcMs: _clock.nowUtcMs(),
          ),
    );
  }
}
