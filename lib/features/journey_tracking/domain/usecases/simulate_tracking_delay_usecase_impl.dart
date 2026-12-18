import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/repositories/i_journey_tracking_repository.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_simulate_tracking_delay_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/journey_tracking_auth_guard.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/authenticated_ticket_usecase_guard.dart';

@LazySingleton(as: ISimulateTrackingDelayUsecase)
class SimulateTrackingDelayUsecaseImpl
    implements ISimulateTrackingDelayUsecase {
  SimulateTrackingDelayUsecaseImpl(
    this._repository,
    this._sessionBloc,
    this._clock,
  );

  final IJourneyTrackingRepository _repository;
  final SessionBloc _sessionBloc;
  final IBookingClock _clock;

  @override
  Future<Either<Failure, JourneyTrackingEntity>> call({
    required String ticketNumber,
    required String languageCode,
    DemoTrackingStage? expectedStage,
    int? expectedTotalDelayMinutes,
  }) async {
    final guard = resolveAuthenticatedTicketCommand(
      sessionBloc: _sessionBloc,
      ticketNumber: ticketNumber,
    );
    return guard.fold(
      (Failure failure) async => Left<Failure, JourneyTrackingEntity>(failure),
      (AuthenticatedTicketCommandContext ctx) =>
          _repository.simulateTrackingDelay(
            authenticatedUserId: ctx.authenticatedUserId,
            ticketNumber: ctx.ticketNumber,
            languageCode: normalizeJourneyTrackingLanguageCode(languageCode),
            nowUtcMs: _clock.nowUtcMs(),
            expectedStage: expectedStage,
            expectedTotalDelayMinutes: expectedTotalDelayMinutes,
          ),
    );
  }
}
