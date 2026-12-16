import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';

/// Lifecycle states for the authenticated Notifications Inbox (`D8`).
enum NotificationsStatus {
  initial,
  unauthenticated,
  loading,
  loaded,
  empty,
  markingAllRead,
  failure,
}

/// Presentation state for [NotificationsBloc].
class NotificationsState extends Equatable {
  const NotificationsState({
    required this.status,
    this.notifications = const <NotificationEntity>[],
    this.markingNotificationIds = const <String>{},
    this.isMarkingAllRead = false,
    this.languageCode = 'en',
    this.failureType,
    this.failureCode,
  });

  const NotificationsState.initial()
    : this(status: NotificationsStatus.initial);

  const NotificationsState.unauthenticated()
    : this(status: NotificationsStatus.unauthenticated);

  final NotificationsStatus status;
  final List<NotificationEntity> notifications;
  final Set<String> markingNotificationIds;
  final bool isMarkingAllRead;
  final String languageCode;
  final FailureType? failureType;
  final String? failureCode;

  int get unreadCount =>
      notifications.where((NotificationEntity n) => !n.isRead).length;

  bool isMarking(String notificationId) =>
      markingNotificationIds.contains(notificationId);

  NotificationsState copyWith({
    NotificationsStatus? status,
    List<NotificationEntity>? notifications,
    Set<String>? markingNotificationIds,
    bool? isMarkingAllRead,
    String? languageCode,
    FailureType? failureType,
    bool clearFailure = false,
    String? failureCode,
  }) {
    return NotificationsState(
      status: status ?? this.status,
      notifications: notifications ?? this.notifications,
      markingNotificationIds:
          markingNotificationIds ?? this.markingNotificationIds,
      isMarkingAllRead: isMarkingAllRead ?? this.isMarkingAllRead,
      languageCode: languageCode ?? this.languageCode,
      failureType: clearFailure ? null : (failureType ?? this.failureType),
      failureCode: clearFailure ? null : (failureCode ?? this.failureCode),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    notifications,
    markingNotificationIds,
    isMarkingAllRead,
    languageCode,
    failureType,
    failureCode,
  ];
}
