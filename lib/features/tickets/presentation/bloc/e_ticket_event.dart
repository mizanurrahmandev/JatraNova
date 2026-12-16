import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';

abstract class ETicketEvent extends Equatable {
  const ETicketEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

class ETicketStarted extends ETicketEvent {
  const ETicketStarted(
    this.args, {
    this.languageCode = AppConstants.defaultLanguageCode,
  });

  final ETicketViewerArgs args;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[args, languageCode];
}

class ETicketLocaleRefreshed extends ETicketEvent {
  const ETicketLocaleRefreshed(this.languageCode);

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

class ETicketDownloadPdfRequested extends ETicketEvent {
  const ETicketDownloadPdfRequested();
}

class ETicketShareRequested extends ETicketEvent {
  const ETicketShareRequested();
}

class ETicketNoticeAcknowledged extends ETicketEvent {
  const ETicketNoticeAcknowledged();
}

class ETicketSessionChanged extends ETicketEvent {
  const ETicketSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
