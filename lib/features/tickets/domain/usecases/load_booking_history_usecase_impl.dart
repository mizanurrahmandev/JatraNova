import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_booking_history_usecase.dart';

@LazySingleton(as: ILoadBookingHistoryUsecase)
class LoadBookingHistoryUsecaseImpl implements ILoadBookingHistoryUsecase {
  LoadBookingHistoryUsecaseImpl(this._ticketsRepository, this._sessionBloc)
    : _nowUtcMsProvider = _defaultNowUtcMs;

  @visibleForTesting
  LoadBookingHistoryUsecaseImpl.withClock(
    this._ticketsRepository,
    this._sessionBloc,
    this._nowUtcMsProvider,
  );

  final ITicketsRepository _ticketsRepository;
  final SessionBloc _sessionBloc;
  final int Function() _nowUtcMsProvider;

  static int _defaultNowUtcMs() => DateTime.now().toUtc().millisecondsSinceEpoch;

  @override
  Future<Either<Failure, BookingHistoryLoadResult>> call({
    required BookingHistoryFilter filter,
    required String languageCode,
  }) async {
    final session = _sessionBloc.state;
    final trimmedUserId = session.userId?.trim();
    if (!session.isAuthenticated ||
        trimmedUserId == null ||
        trimmedUserId.isEmpty) {
      return const Left<Failure, BookingHistoryLoadResult>(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    return _ticketsRepository.loadAuthenticatedBookingHistory(
      authenticatedUserId: trimmedUserId,
      filter: filter,
      languageCode: languageCode,
      nowUtcMs: _nowUtcMsProvider(),
    );
  }
}
