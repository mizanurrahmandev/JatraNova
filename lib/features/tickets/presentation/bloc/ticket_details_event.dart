import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/utils/session_state.dart';

abstract class TicketDetailsEvent extends Equatable {
  const TicketDetailsEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Initializes loading of a single ticket's details by [ticketNumber].
///
/// Authenticated user identity is never accepted from UI events; it is
/// resolved strictly from [SessionBloc.state] by [ILoadTicketDetailsUsecase].
/// Guest access requires [guestMobile] verification.
class TicketDetailsStarted extends TicketDetailsEvent {
  const TicketDetailsStarted({
    required this.ticketNumber,
    this.guestMobile,
    this.languageCode = AppConstants.defaultLanguageCode,
  });

  final String ticketNumber;
  final String? guestMobile;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[ticketNumber, guestMobile, languageCode];

  @override
  String toString() =>
      'TicketDetailsStarted(ticketNumber: $ticketNumber, hasGuestMobile: ${guestMobile != null && guestMobile!.trim().isNotEmpty}, languageCode: $languageCode)';
}

/// Reloads the currently active ticket under the active session.
class TicketDetailsRefreshRequested extends TicketDetailsEvent {
  const TicketDetailsRefreshRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Retries loading after a failure using the active ticket context and session.
class TicketDetailsRetryRequested extends TicketDetailsEvent {
  const TicketDetailsRetryRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Refreshes localized journey metadata without losing the active ticket
/// context.
class TicketDetailsLocaleChanged extends TicketDetailsEvent {
  const TicketDetailsLocaleChanged(this.languageCode);

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Internal notification emitted when [SessionBloc] identity or
/// authentication status changes.
class TicketDetailsSessionChanged extends TicketDetailsEvent {
  const TicketDetailsSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
