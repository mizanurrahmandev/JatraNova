import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

enum TicketsLookupStatus {
  initial,
  loading,
  validationError,
  found,
  notFound,
  revokedExchanged,
  failure,
}

enum TicketNumberValidationError { required }

enum TicketMobileValidationError { required, invalid }

class TicketsState extends Equatable {
  const TicketsState._({
    required this.status,
    this.ticketNumberError,
    this.mobileError,
    this.ticket,
    this.isTrackingEligible = false,
  });

  const TicketsState.initial() : this._(status: TicketsLookupStatus.initial);

  const TicketsState.loading() : this._(status: TicketsLookupStatus.loading);

  const TicketsState.validationError({
    TicketNumberValidationError? ticketNumberError,
    TicketMobileValidationError? mobileError,
  }) : this._(
         status: TicketsLookupStatus.validationError,
         ticketNumberError: ticketNumberError,
         mobileError: mobileError,
       );

  const TicketsState.found(
    GuestTicketEntity ticket, {
    bool isTrackingEligible = false,
  }) : this._(
         status: TicketsLookupStatus.found,
         ticket: ticket,
         isTrackingEligible: isTrackingEligible,
       );

  const TicketsState.notFound() : this._(status: TicketsLookupStatus.notFound);

  const TicketsState.revokedExchanged()
    : this._(status: TicketsLookupStatus.revokedExchanged);

  const TicketsState.failure() : this._(status: TicketsLookupStatus.failure);

  final TicketsLookupStatus status;
  final TicketNumberValidationError? ticketNumberError;
  final TicketMobileValidationError? mobileError;
  final GuestTicketEntity? ticket;
  final bool isTrackingEligible;

  bool get isLoading => status == TicketsLookupStatus.loading;

  @override
  List<Object?> get props => <Object?>[
    status,
    ticketNumberError,
    mobileError,
    ticket,
    isTrackingEligible,
  ];
}
