import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_notifications_repository.dart';
import 'package:jatra_nova/features/handover/domain/usecases/handover_auth_guard.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_mark_all_notifications_read_usecase.dart';

@LazySingleton(as: IMarkAllNotificationsReadUsecase)
class MarkAllNotificationsReadUsecaseImpl
    implements IMarkAllNotificationsReadUsecase {
  MarkAllNotificationsReadUsecaseImpl(
    this._notificationsRepository,
    this._sessionBloc,
  );

  final INotificationsRepository _notificationsRepository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, int>> call() async {
    return resolveHandoverAuthenticatedUser(_sessionBloc).fold(
      (Failure failure) async => Left<Failure, int>(failure),
      (String userId) => _notificationsRepository.markAllNotificationsRead(
        authenticatedUserId: userId,
      ),
    );
  }
}
