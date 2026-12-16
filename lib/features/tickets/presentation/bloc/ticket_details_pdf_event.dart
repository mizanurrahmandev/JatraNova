import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/utils/session_state.dart';

abstract class TicketDetailsPdfEvent extends Equatable {
  const TicketDetailsPdfEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

class TicketDetailsPdfExportRequested extends TicketDetailsPdfEvent {
  const TicketDetailsPdfExportRequested({
    required this.ticketNumber,
    this.guestMobile,
    required this.languageCode,
    this.isShare = false,
  });

  final String ticketNumber;
  final String? guestMobile;
  final String languageCode;
  final bool isShare;

  @override
  String toString() =>
      'TicketDetailsPdfExportRequested(ticketNumber: $ticketNumber, languageCode: $languageCode, isShare: $isShare)';

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    guestMobile,
    languageCode,
    isShare,
  ];
}

class TicketDetailsPdfNoticeAcknowledged extends TicketDetailsPdfEvent {
  const TicketDetailsPdfNoticeAcknowledged();
}

class TicketDetailsPdfSessionChanged extends TicketDetailsPdfEvent {
  const TicketDetailsPdfSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session.isAuthenticated, session.userId];
}
