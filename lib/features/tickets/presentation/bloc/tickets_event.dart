import 'package:equatable/equatable.dart';

abstract class TicketsEvent extends Equatable {
  const TicketsEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class GuestTicketLookupSubmitted extends TicketsEvent {
  const GuestTicketLookupSubmitted({
    required this.ticketNumber,
    required this.mobileNumber,
    required this.languageCode,
  });

  final String ticketNumber;
  final String mobileNumber;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[
    ticketNumber,
    mobileNumber,
    languageCode,
  ];
}

class GuestTicketLocaleRefreshed extends TicketsEvent {
  const GuestTicketLocaleRefreshed(this.languageCode);

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

class GuestTicketLookupReset extends TicketsEvent {
  const GuestTicketLookupReset();
}

/// Internal reset emitted when the app [SessionBloc] crosses an
/// authentication boundary so guest lookup state cannot linger across
/// login/logout/account switches while the shell remains mounted.
class GuestTicketSessionReset extends TicketsEvent {
  const GuestTicketSessionReset();
}
