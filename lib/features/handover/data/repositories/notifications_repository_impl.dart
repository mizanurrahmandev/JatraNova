import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/data/datasources/handover_local_datasource.dart';
import 'package:jatra_nova/features/handover/data/datasources/notifications_local_datasource.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_notifications_repository.dart';
import 'package:sqflite/sqflite.dart';

/// SQLite-backed repository for the authenticated local Notifications Inbox (`D8`).
@LazySingleton(as: INotificationsRepository)
class NotificationsRepositoryImpl implements INotificationsRepository {
  NotificationsRepositoryImpl(this._localDataSource);

  final INotificationsLocalDataSource _localDataSource;

  @override
  Future<Either<Failure, List<NotificationEntity>>> loadNotifications({
    required String authenticatedUserId,
    required String languageCode,
  }) {
    return _guardAction<List<NotificationEntity>>(
      unknownErrorCode: 'notifications_load_failed',
      action: () => _localDataSource.loadNotifications(
        authenticatedUserId: authenticatedUserId,
        languageCode: languageCode,
      ),
    );
  }

  @override
  Future<Either<Failure, Unit>> markNotificationRead({
    required String authenticatedUserId,
    required String notificationId,
  }) {
    return _guardAction<Unit>(
      unknownErrorCode: 'notification_mark_read_failed',
      action: () async {
        await _localDataSource.markNotificationRead(
          authenticatedUserId: authenticatedUserId,
          notificationId: notificationId,
        );
        return unit;
      },
    );
  }

  @override
  Future<Either<Failure, int>> markAllNotificationsRead({
    required String authenticatedUserId,
  }) {
    return _guardAction<int>(
      unknownErrorCode: 'notifications_mark_all_read_failed',
      action: () => _localDataSource.markAllNotificationsRead(
        authenticatedUserId: authenticatedUserId,
      ),
    );
  }

  Future<Either<Failure, T>> _guardAction<T>({
    required String unknownErrorCode,
    required Future<T> Function() action,
  }) async {
    try {
      final result = await action();
      return Right<Failure, T>(result);
    } on HandoverLocalException catch (e) {
      return Left<Failure, T>(e.failure);
    } on DatabaseException {
      return Left<Failure, T>(
        const Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return Left<Failure, T>(
        Failure(type: FailureType.unknown, code: unknownErrorCode),
      );
    }
  }
}
