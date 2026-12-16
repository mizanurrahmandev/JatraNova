import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';

/// Domain repository contract for the authenticated local Notifications Inbox
/// backed by SQLite `notifications` (`D8`).
///
/// Hosted under `lib/features/handover/domain/` rather than an unapproved new
/// `features/notifications/` module to keep feature boundaries aligned with
/// `AGENTS.md` until a dedicated notifications module is explicitly requested.
abstract class INotificationsRepository {
  /// Loads all notifications strictly scoped to [authenticatedUserId],
  /// ordered newest-first.
  Future<Either<Failure, List<NotificationEntity>>> loadNotifications({
    required String authenticatedUserId,
    required String languageCode,
  });

  /// Marks one notification belonging to [authenticatedUserId] as read.
  Future<Either<Failure, Unit>> markNotificationRead({
    required String authenticatedUserId,
    required String notificationId,
  });

  /// Marks all unread notifications belonging to [authenticatedUserId] as read,
  /// returning the count updated.
  Future<Either<Failure, int>> markAllNotificationsRead({
    required String authenticatedUserId,
  });
}
