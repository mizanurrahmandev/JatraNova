import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/repositories/i_journey_tracking_repository.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_check_tracking_eligibility_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/journey_tracking_auth_guard.dart';

@LazySingleton(as: ICheckTrackingEligibilityUsecase)
class CheckTrackingEligibilityUsecaseImpl
    implements ICheckTrackingEligibilityUsecase {
  CheckTrackingEligibilityUsecaseImpl(this._repository, this._sessionBloc);

  final IJourneyTrackingRepository _repository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, JourneyTrackingEligibilityResult>> call({
    required String ticketNumber,
    String? guestMobile,
  }) async {
    final caller = resolveJourneyTrackingReadCaller(
      sessionBloc: _sessionBloc,
      ticketNumber: ticketNumber,
      guestMobile: guestMobile,
    );
    return caller.fold(
      (Failure failure) async =>
          Left<Failure, JourneyTrackingEligibilityResult>(failure),
      (JourneyTrackingReadCallerContext ctx) {
        if (ctx.isAuthenticated) {
          return _repository.checkAuthenticatedEligibility(
            authenticatedUserId: ctx.authenticatedUserId!,
            ticketNumber: ctx.ticketNumber,
          );
        }
        return _repository.checkGuestEligibility(
          ticketNumber: ctx.ticketNumber,
          normalizedGuestMobile: ctx.guestNormalizedMobile!,
        );
      },
    );
  }
}
