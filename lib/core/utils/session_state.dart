import 'package:equatable/equatable.dart';

enum SessionStatus { initial, guest, authenticated }

class SessionState extends Equatable {
  const SessionState({
    required this.status,
    this.userId,
    this.isPersistent = false,
    this.showSessionExpiredNotice = false,
  });

  const SessionState.initial()
    : status = SessionStatus.initial,
      userId = null,
      isPersistent = false,
      showSessionExpiredNotice = false;

  const SessionState.guest({this.showSessionExpiredNotice = false})
    : status = SessionStatus.guest,
      userId = null,
      isPersistent = false;

  const SessionState.authenticated({
    required String this.userId,
    required this.isPersistent,
  }) : status = SessionStatus.authenticated,
       showSessionExpiredNotice = false;

  final SessionStatus status;
  final String? userId;
  final bool isPersistent;
  final bool showSessionExpiredNotice;

  bool get isAuthenticated => status == SessionStatus.authenticated;

  @override
  List<Object?> get props => <Object?>[
    status,
    userId,
    isPersistent,
    showSessionExpiredNotice,
  ];
}
