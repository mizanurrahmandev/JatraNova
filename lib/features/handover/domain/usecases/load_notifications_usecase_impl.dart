import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_notifications_repository.dart';
import 'package:jatra_nova/features/handover/domain/usecases/handover_auth_guard.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_notifications_usecase.dart';

@LazySingleton(as: ILoadNotificationsUsecase)
class LoadNotificationsUsecaseImpl implements ILoadNotificationsUsecase {
  LoadNotificationsUsecaseImpl(this._notificationsRepository, this._sessionBloc);

  final INotificationsRepository _notificationsRepository;
  final SessionBloc _sessionBloc;

  @override
  Future<Either<Failure, List<NotificationEntity>>> call({
    required String languageCode,
  }) async {
    return resolveHandoverAuthenticatedUser(_sessionBloc).fold(
      (Failure failure) async => Left<Failure, List<NotificationEntity>>(failure),
      (String userId) => _notificationsRepository.loadNotifications(
        authenticatedUserId: userId,
        languageCode: normalizeHandoverLanguageCode(languageCode),
      ),
    );
  }
}
