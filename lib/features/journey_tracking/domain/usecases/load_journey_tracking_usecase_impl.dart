import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/repositories/i_journey_tracking_repository.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_load_journey_tracking_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/journey_tracking_auth_guard.dart';

@LazySingleton(as: ILoadJourneyTrackingUsecase)
class LoadJourneyTrackingUsecaseImpl implements ILoadJourneyTrackingUsecase {
  LoadJourneyTrackingUsecaseImpl(
    this._repository,
    this._sessionBloc,
    this._clock,
  );

  final IJourneyTrackingRepository _repository;
  final SessionBloc _sessionBloc;
  final IBookingClock _clock;

  @override
  Future<Either<Failure, JourneyTrackingLoadResult>> call({
    required String ticketNumber,
    String? guestMobile,
    required String languageCode,
  }) async {
    final caller = resolveJourneyTrackingReadCaller(
      sessionBloc: _sessionBloc,
      ticketNumber: ticketNumber,
      guestMobile: guestMobile,
    );
    return caller.fold(
      (Failure failure) async =>
          Left<Failure, JourneyTrackingLoadResult>(failure),
      (JourneyTrackingReadCallerContext ctx) {
        final normalizedLang = normalizeJourneyTrackingLanguageCode(
          languageCode,
        );
        final nowUtcMs = _clock.nowUtcMs();
        if (ctx.isAuthenticated) {
          return _repository.loadAuthenticatedTracking(
            authenticatedUserId: ctx.authenticatedUserId!,
            ticketNumber: ctx.ticketNumber,
            languageCode: normalizedLang,
            nowUtcMs: nowUtcMs,
          );
        }
        return _repository.loadGuestTracking(
          ticketNumber: ctx.ticketNumber,
          normalizedGuestMobile: ctx.guestNormalizedMobile!,
          languageCode: normalizedLang,
          nowUtcMs: nowUtcMs,
        );
      },
    );
  }
}
