import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_handover_repository.dart';
import 'package:jatra_nova/features/handover/domain/usecases/handover_auth_guard.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_decline_ticket_flex_request_usecase.dart';

@LazySingleton(as: IDeclineTicketFlexRequestUsecase)
class DeclineTicketFlexRequestUsecaseImpl
    implements IDeclineTicketFlexRequestUsecase {
  DeclineTicketFlexRequestUsecaseImpl(
    this._handoverRepository,
    this._sessionBloc,
    this._clock,
  );

  final IHandoverRepository _handoverRepository;
  final SessionBloc _sessionBloc;
  final IBookingClock _clock;

  @override
  Future<Either<Failure, ReceiverDeclineTicketFlexResultEntity>> call({
    required String requestId,
    required String languageCode,
  }) async {
    final guard = resolveAuthenticatedTargetCommand(
      sessionBloc: _sessionBloc,
      targetId: requestId,
      emptyTargetErrorCode: 'request_id_required',
    );
    return guard.fold(
      (Failure failure) async =>
          Left<Failure, ReceiverDeclineTicketFlexResultEntity>(failure),
      (ctx) => _handoverRepository.declineApprovedTicketFlexRequest(
        authenticatedUserId: ctx.authenticatedUserId,
        requestId: ctx.targetId,
        languageCode: normalizeHandoverLanguageCode(languageCode),
        nowUtcMs: _clock.nowUtcMs(),
      ),
    );
  }
}
