import 'package:equatable/equatable.dart';

/// Tabs displayed inside the Ticket Flex Hub (`RoutePath.exchange`).
enum TicketFlexHubTab { outgoing, incoming }

/// Typed route arguments for opening the Ticket Flex Hub (`RoutePath.exchange`).
///
/// Omits user IDs, replacement ticket secrets, and QR tokens.
class TicketFlexHubArgs extends Equatable {
  const TicketFlexHubArgs({
    this.initialTab = TicketFlexHubTab.outgoing,
    this.highlightRequestId,
  });

  final TicketFlexHubTab initialTab;
  final String? highlightRequestId;

  @override
  List<Object?> get props => <Object?>[initialTab, highlightRequestId];
}

/// Typed route arguments for submitting a Ticket Flex request for a specific
/// authenticated ticket (`RoutePath.ticketFlexCreate`).
class TicketFlexCreateArgs extends Equatable {
  const TicketFlexCreateArgs({required this.ticketNumber});

  final String ticketNumber;

  bool get isValid => ticketNumber.trim().isNotEmpty;

  @override
  List<Object?> get props => <Object?>[ticketNumber];
}

/// Typed route arguments for opening the receiver's Incoming Ticket Flex
/// Requests screen (`RoutePath.ticketFlexIncoming`).
class TicketFlexIncomingArgs extends Equatable {
  const TicketFlexIncomingArgs({this.highlightRequestId});

  final String? highlightRequestId;

  @override
  List<Object?> get props => <Object?>[highlightRequestId];
}
