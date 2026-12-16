import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/utils/session_state.dart';

/// Events for [TicketFlexReceiverBloc].
///
/// Receiver identity is resolved exclusively from [SessionBloc] via domain
/// usecases; events never accept user IDs.
sealed class TicketFlexReceiverEvent extends Equatable {
  const TicketFlexReceiverEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Loads incoming Ticket Flex requests for the authenticated receiver.
final class TicketFlexReceiverStarted extends TicketFlexReceiverEvent {
  const TicketFlexReceiverStarted({this.languageCode = 'en'});

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Refreshes incoming Ticket Flex requests for the authenticated receiver.
final class TicketFlexReceiverRefreshRequested extends TicketFlexReceiverEvent {
  const TicketFlexReceiverRefreshRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Retries loading incoming Ticket Flex requests after a failure.
final class TicketFlexReceiverRetryRequested extends TicketFlexReceiverEvent {
  const TicketFlexReceiverRetryRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Accepts an `approved` incoming Ticket Flex request and atomically issues a
/// receiver-exclusive replacement ticket (`D7B`).
final class TicketFlexReceiverAcceptSubmitted extends TicketFlexReceiverEvent {
  const TicketFlexReceiverAcceptSubmitted({
    required this.requestId,
    this.languageCode,
  });

  final String requestId;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[requestId, languageCode];
}

/// Declines an `approved` incoming Ticket Flex request.
final class TicketFlexReceiverDeclineSubmitted extends TicketFlexReceiverEvent {
  const TicketFlexReceiverDeclineSubmitted({
    required this.requestId,
    this.languageCode,
  });

  final String requestId;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[requestId, languageCode];
}

/// Clears receiver Ticket Flex state back to initial.
final class TicketFlexReceiverReset extends TicketFlexReceiverEvent {
  const TicketFlexReceiverReset();
}

/// Internal session-change notification dispatched when [SessionBloc] changes.
final class TicketFlexReceiverSessionChanged extends TicketFlexReceiverEvent {
  const TicketFlexReceiverSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
