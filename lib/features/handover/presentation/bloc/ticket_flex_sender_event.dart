import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/utils/session_state.dart';

/// Events for [TicketFlexSenderBloc].
sealed class TicketFlexSenderEvent extends Equatable {
  const TicketFlexSenderEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Initializes sender Ticket Flex state: loads outgoing requests and, when
/// [ticketNumber] is provided, checks eligibility for that ticket.
final class TicketFlexSenderStarted extends TicketFlexSenderEvent {
  const TicketFlexSenderStarted({this.ticketNumber, this.languageCode = 'en'});

  final String? ticketNumber;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[ticketNumber, languageCode];
}

/// Loads Ticket Flex eligibility for [ticketNumber].
final class TicketFlexSenderEligibilityRequested extends TicketFlexSenderEvent {
  const TicketFlexSenderEligibilityRequested({
    required this.ticketNumber,
    this.languageCode = 'en',
  });

  final String ticketNumber;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[ticketNumber, languageCode];
}

/// Loads all outgoing Ticket Flex requests and history for the authenticated
/// sender.
final class TicketFlexSenderRequestsRequested extends TicketFlexSenderEvent {
  const TicketFlexSenderRequestsRequested({this.languageCode = 'en'});

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Submits a new Ticket Flex request from the authenticated sender.
final class TicketFlexSenderCreateSubmitted extends TicketFlexSenderEvent {
  const TicketFlexSenderCreateSubmitted({
    required this.ticketNumber,
    required this.receiverFullName,
    required this.receiverMobile,
    this.optionalMessage,
    this.languageCode = 'en',
  });

  final String ticketNumber;
  final String receiverFullName;
  final String receiverMobile;
  final String? optionalMessage;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    receiverFullName,
    receiverMobile,
    optionalMessage,
    languageCode,
  ];
}

/// Cancels an active (`pending` or `approved`) sender Ticket Flex request.
final class TicketFlexSenderCancelSubmitted extends TicketFlexSenderEvent {
  const TicketFlexSenderCancelSubmitted({
    required this.requestId,
    this.languageCode,
  });

  final String requestId;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[requestId, languageCode];
}

/// Refreshes sender Ticket Flex requests and any active ticket eligibility.
final class TicketFlexSenderRefreshRequested extends TicketFlexSenderEvent {
  const TicketFlexSenderRefreshRequested({
    this.ticketNumber,
    this.languageCode,
  });

  final String? ticketNumber;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[ticketNumber, languageCode];
}

/// Clears all sender Ticket Flex state back to initial.
final class TicketFlexSenderReset extends TicketFlexSenderEvent {
  const TicketFlexSenderReset();
}

/// Internal session-change notification dispatched when [SessionBloc] changes.
final class TicketFlexSenderSessionChanged extends TicketFlexSenderEvent {
  const TicketFlexSenderSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
