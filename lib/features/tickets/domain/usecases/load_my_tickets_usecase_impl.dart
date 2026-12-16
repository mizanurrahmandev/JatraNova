import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_my_tickets_usecase.dart';

@LazySingleton(as: ILoadMyTicketsUsecase)
class LoadMyTicketsUsecaseImpl implements ILoadMyTicketsUsecase {
  LoadMyTicketsUsecaseImpl(this._ticketsRepository, this._sessionBloc)
    : _nowUtcMsProvider = _defaultNowUtcMs;

  @visibleForTesting
  LoadMyTicketsUsecaseImpl.withClock(
    this._ticketsRepository,
    this._sessionBloc,
    this._nowUtcMsProvider,
  );

  final ITicketsRepository _ticketsRepository;
  final SessionBloc _sessionBloc;
  final int Function() _nowUtcMsProvider;

  static int _defaultNowUtcMs() => DateTime.now().toUtc().millisecondsSinceEpoch;

  @override
  Future<Either<Failure, MyTicketsLoadResult>> call({
    required MyTicketsFilter filter,
    required String languageCode,
  }) async {
    final session = _sessionBloc.state;
    final trimmedUserId = session.userId?.trim();
    if (!session.isAuthenticated ||
        trimmedUserId == null ||
        trimmedUserId.isEmpty) {
      return const Left<Failure, MyTicketsLoadResult>(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    return _ticketsRepository.loadAuthenticatedTickets(
      authenticatedUserId: trimmedUserId,
      filter: filter,
      languageCode: languageCode,
      nowUtcMs: _nowUtcMsProvider(),
    );
  }
}
