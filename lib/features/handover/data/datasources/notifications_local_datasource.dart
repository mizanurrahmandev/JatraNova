import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/data/datasources/handover_local_datasource.dart';
import 'package:jatra_nova/features/handover/data/models/notification_model.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:sqflite/sqflite.dart';

abstract class INotificationsLocalDataSource {
  Future<List<NotificationEntity>> loadNotifications({
    required String authenticatedUserId,
    required String languageCode,
  });

  Future<void> markNotificationRead({
    required String authenticatedUserId,
    required String notificationId,
  });

  Future<int> markAllNotificationsRead({required String authenticatedUserId});
}

@LazySingleton(as: INotificationsLocalDataSource)
class NotificationsLocalDataSourceImpl implements INotificationsLocalDataSource {
  NotificationsLocalDataSourceImpl(this._database);

  final Database _database;

  @override
  Future<List<NotificationEntity>> loadNotifications({
    required String authenticatedUserId,
    required String languageCode,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    final rows = await _database.query(
      DbTables.notifications,
      columns: const <String>[
        NotificationsCols.id,
        NotificationsCols.titleEn,
        NotificationsCols.titleBn,
        NotificationsCols.messageEn,
        NotificationsCols.messageBn,
        NotificationsCols.category,
        NotificationsCols.isRead,
        NotificationsCols.relatedRecordType,
        NotificationsCols.relatedRecordId,
        NotificationsCols.createdAt,
      ],
      where: '${NotificationsCols.userId} = ?',
      whereArgs: <Object?>[trimmedUserId],
      orderBy: '${NotificationsCols.createdAt} DESC, ${NotificationsCols.id} DESC',
    );

    return rows
        .map(
          (Map<String, Object?> row) => NotificationDataMapper.fromMap(
            row,
            languageCode: languageCode,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> markNotificationRead({
    required String authenticatedUserId,
    required String notificationId,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    final trimmedId = notificationId.trim();
    if (trimmedUserId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }
    if (trimmedId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'notification_id_required'),
      );
    }

    await _database.transaction<void>((Transaction txn) async {
      final updated = await txn.update(
        DbTables.notifications,
        const <String, Object?>{NotificationsCols.isRead: 1},
        where: '${NotificationsCols.id} = ? AND ${NotificationsCols.userId} = ?',
        whereArgs: <Object?>[trimmedId, trimmedUserId],
      );
      if (updated != 1) {
        throw const HandoverLocalException(
          Failure(type: FailureType.notFound, code: 'notification_not_found'),
        );
      }
    });
  }

  @override
  Future<int> markAllNotificationsRead({
    required String authenticatedUserId,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    return _database.transaction<int>((Transaction txn) {
      return txn.update(
        DbTables.notifications,
        const <String, Object?>{NotificationsCols.isRead: 1},
        where:
            '${NotificationsCols.userId} = ? AND ${NotificationsCols.isRead} = ?',
        whereArgs: <Object?>[trimmedUserId, 0],
      );
    });
  }
}
