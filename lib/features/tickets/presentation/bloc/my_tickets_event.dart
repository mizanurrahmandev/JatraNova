import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';

abstract class MyTicketsEvent extends Equatable {
  const MyTicketsEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Initializes authenticated My Tickets loading using the active session
/// context (`Upcoming` by default).
class MyTicketsStarted extends MyTicketsEvent {
  const MyTicketsStarted({
    this.languageCode = AppConstants.defaultLanguageCode,
  });

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Switches the active My Tickets filter (`upcoming`, `completed`, `history`)
/// and reloads from SQLite when authenticated.
class MyTicketsFilterChanged extends MyTicketsEvent {
  const MyTicketsFilterChanged(this.filter, {this.languageCode});

  final MyTicketsFilter filter;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[filter, languageCode];
}

/// Explicitly reloads the currently selected filter when authenticated.
class MyTicketsRefreshRequested extends MyTicketsEvent {
  const MyTicketsRefreshRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Retries loading after a failure while preserving the selected filter.
class MyTicketsRetryRequested extends MyTicketsEvent {
  const MyTicketsRetryRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Reloads localized journey metadata for the active filter when locale
/// changes.
class MyTicketsLocaleRefreshed extends MyTicketsEvent {
  const MyTicketsLocaleRefreshed(this.languageCode);

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Internal notification emitted when [SessionBloc] identity or authentication
/// status changes.
class MyTicketsSessionChanged extends MyTicketsEvent {
  const MyTicketsSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
