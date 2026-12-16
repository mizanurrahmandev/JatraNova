import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/utils/session_state.dart';

/// Events for [NotificationsBloc].
sealed class NotificationsEvent extends Equatable {
  const NotificationsEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Loads authenticated notifications for the active session user.
final class NotificationsStarted extends NotificationsEvent {
  const NotificationsStarted({this.languageCode = 'en'});

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Refreshes notifications for the active session user.
final class NotificationsRefreshRequested extends NotificationsEvent {
  const NotificationsRefreshRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Retries loading notifications after a failure.
final class NotificationsRetryRequested extends NotificationsEvent {
  const NotificationsRetryRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Marks a single notification owned by the active session user as read.
final class NotificationsMarkReadRequested extends NotificationsEvent {
  const NotificationsMarkReadRequested({required this.notificationId});

  final String notificationId;

  @override
  List<Object?> get props => <Object?>[notificationId];
}

/// Marks all unread notifications owned by the active session user as read.
final class NotificationsMarkAllReadRequested extends NotificationsEvent {
  const NotificationsMarkAllReadRequested();
}

/// Clears notification inbox state back to initial.
final class NotificationsReset extends NotificationsEvent {
  const NotificationsReset();
}

/// Internal session-change notification dispatched when [SessionBloc] changes.
final class NotificationsSessionChanged extends NotificationsEvent {
  const NotificationsSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
