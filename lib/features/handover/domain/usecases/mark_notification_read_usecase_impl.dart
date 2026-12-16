import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_notifications_repository.dart';
import 'package:jatra_nova/features/handover/domain/usecases/handover_auth_guard.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_mark_notification_read_usecase.dart';

@LazySingleton(as: IMarkNotificationReadUsecase)
class MarkNotificationReadUsecaseImpl implements IMarkNotificationReadUsecase {
  MarkNotificationReadUsecaseImpl(
    this._notificationsRepository,
    this._sessionBloc,
  );

  final INotificationsRepository _notificationsRepository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, Unit>> call({required String notificationId}) async {
    final guard = resolveAuthenticatedTargetCommand(
      sessionBloc: _sessionBloc,
      targetId: notificationId,
      emptyTargetErrorCode: 'notification_id_required',
    );
    return guard.fold(
      (Failure failure) async => Left<Failure, Unit>(failure),
      (ctx) => _notificationsRepository.markNotificationRead(
        authenticatedUserId: ctx.authenticatedUserId,
        notificationId: ctx.targetId,
      ),
    );
  }
}
