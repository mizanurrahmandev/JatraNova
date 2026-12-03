import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_lookup_guest_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_state.dart';

/// Manages Guest Ticket Lookup state using [ILookupGuestTicketUsecase].
///
/// Validation, trimming, and mobile normalization are delegated strictly to the
/// domain use case.
@injectable
class TicketsBloc extends Bloc<TicketsEvent, TicketsState> {
  TicketsBloc(this._lookupGuestTicketUsecase)
    : super(const TicketsState.initial()) {
    on<GuestTicketLookupSubmitted>(_onLookupSubmitted);
    on<GuestTicketLookupReset>(_onLookupReset);
  }

  final ILookupGuestTicketUsecase _lookupGuestTicketUsecase;

  Future<void> _onLookupSubmitted(
    GuestTicketLookupSubmitted event,
    Emitter<TicketsState> emit,
  ) async {
    if (state.isLoading) {
      return;
    }

    emit(const TicketsState.loading());

    final result = await _lookupGuestTicketUsecase(
      ticketNumber: event.ticketNumber,
      mobileNumber: event.mobileNumber,
      languageCode: event.languageCode,
    );

    result.fold(
      (Failure failure) {
        if (failure.type == FailureType.validation) {
          switch (failure.code) {
            case 'ticket_number_required':
              emit(
                const TicketsState.validationError(
                  ticketNumberError: TicketNumberValidationError.required,
                ),
              );
            case 'mobile_required':
              emit(
                const TicketsState.validationError(
                  mobileError: TicketMobileValidationError.required,
                ),
              );
            case 'mobile_invalid':
              emit(
                const TicketsState.validationError(
                  mobileError: TicketMobileValidationError.invalid,
                ),
              );
            default:
              emit(const TicketsState.failure());
          }
          return;
        }
        emit(const TicketsState.failure());
      },
      (GuestTicketLookupResult lookupResult) {
        switch (lookupResult.status) {
          case GuestTicketLookupStatus.found:
            final ticket = lookupResult.ticket;
            if (ticket == null) {
              emit(const TicketsState.failure());
              return;
            }
            emit(TicketsState.found(ticket));
          case GuestTicketLookupStatus.revokedExchanged:
            emit(const TicketsState.revokedExchanged());
          case GuestTicketLookupStatus.notFound:
            emit(const TicketsState.notFound());
        }
      },
    );
  }

  void _onLookupReset(
    GuestTicketLookupReset event,
    Emitter<TicketsState> emit,
  ) {
    emit(const TicketsState.initial());
  }
}
