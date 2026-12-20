import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_check_tracking_eligibility_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_lookup_guest_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_state.dart';

/// Manages Guest Ticket Lookup state using [ILookupGuestTicketUsecase].
///
/// Validation, trimming, and mobile normalization are delegated strictly to the
/// domain use case. Subscribes to [SessionBloc] so guest lookup state and
/// in-flight responses are cleared whenever authentication changes while the
/// shell `IndexedStack` remains mounted.
@injectable
class TicketsBloc extends Bloc<TicketsEvent, TicketsState> {
  TicketsBloc(
    this._lookupGuestTicketUsecase,
    this._sessionBloc, {
    ICheckTrackingEligibilityUsecase? checkTrackingEligibilityUsecase,
  }) : _checkTrackingEligibilityUsecase = checkTrackingEligibilityUsecase,
       super(const TicketsState.initial()) {
    on<GuestTicketLookupSubmitted>(_onLookupSubmitted);
    on<GuestTicketLocaleRefreshed>(_onLocaleRefreshed);
    on<GuestTicketLookupReset>(_onLookupReset);
    on<GuestTicketSessionReset>(_onSessionReset);

    _lastSessionIsAuth = _sessionBloc.state.isAuthenticated;
    _lastSessionUserId = _sessionBloc.state.userId?.trim();
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextIsAuth = next.isAuthenticated;
      final nextUserId = next.userId?.trim();
      if (nextIsAuth == _lastSessionIsAuth && nextUserId == _lastSessionUserId) {
        return;
      }
      final wasAuth = _lastSessionIsAuth;
      _lastSessionIsAuth = nextIsAuth;
      _lastSessionUserId = nextUserId;
      if ((wasAuth || nextIsAuth) && !isClosed) {
        add(const GuestTicketSessionReset());
      }
    });
  }

  final ILookupGuestTicketUsecase _lookupGuestTicketUsecase;
  final SessionBloc _sessionBloc;
  final ICheckTrackingEligibilityUsecase? _checkTrackingEligibilityUsecase;

  StreamSubscription<SessionState>? _sessionSubscription;
  int _lookupGeneration = 0;
  late bool _lastSessionIsAuth;
  String? _lastSessionUserId;

  String? _lastTicketNumber;
  String? _lastMobileNumber;
  String? _lastLanguageCode;

  Future<bool?> _resolveGuestTrackingEligibility({
    required String ticketNumber,
    required String guestMobile,
    required int generation,
  }) async {
    if (_checkTrackingEligibilityUsecase == null) {
      return false;
    }
    final result = await _checkTrackingEligibilityUsecase(
      ticketNumber: ticketNumber,
      guestMobile: guestMobile,
    );
    if (generation != _lookupGeneration ||
        isClosed ||
        _sessionBloc.state.isAuthenticated) {
      return null;
    }
    return result.fold(
      (_) => false,
      (JourneyTrackingEligibilityResult elig) => elig.isEligible,
    );
  }

  void _clearCachedLookup() {
    _lastTicketNumber = null;
    _lastMobileNumber = null;
    _lastLanguageCode = null;
  }

  Future<void> _onLookupSubmitted(
    GuestTicketLookupSubmitted event,
    Emitter<TicketsState> emit,
  ) async {
    if (_sessionBloc.state.isAuthenticated) {
      _lookupGeneration++;
      _clearCachedLookup();
      emit(const TicketsState.initial());
      return;
    }
    if (state.isLoading) {
      return;
    }

    final generation = ++_lookupGeneration;
    emit(const TicketsState.loading());

    final result = await _lookupGuestTicketUsecase(
      ticketNumber: event.ticketNumber,
      mobileNumber: event.mobileNumber,
      languageCode: event.languageCode,
    );

    if (generation != _lookupGeneration ||
        isClosed ||
        _sessionBloc.state.isAuthenticated) {
      return;
    }

    await result.fold<Future<void>>(
      (Failure failure) async {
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
      (GuestTicketLookupResult lookupResult) async {
        switch (lookupResult.status) {
          case GuestTicketLookupStatus.found:
            final ticket = lookupResult.ticket;
            if (ticket == null) {
              emit(const TicketsState.failure());
              return;
            }
            final isTrackingEligible =
                await _resolveGuestTrackingEligibility(
                  ticketNumber: ticket.ticketNumber,
                  guestMobile: event.mobileNumber,
                  generation: generation,
                );
            if (isTrackingEligible == null) {
              return;
            }
            _lastTicketNumber = event.ticketNumber;
            _lastMobileNumber = event.mobileNumber;
            _lastLanguageCode = event.languageCode;
            emit(
              TicketsState.found(
                ticket,
                isTrackingEligible: isTrackingEligible,
              ),
            );
          case GuestTicketLookupStatus.revokedExchanged:
            _clearCachedLookup();
            emit(const TicketsState.revokedExchanged());
          case GuestTicketLookupStatus.notFound:
            _clearCachedLookup();
            emit(const TicketsState.notFound());
        }
      },
    );
  }

  Future<void> _onLocaleRefreshed(
    GuestTicketLocaleRefreshed event,
    Emitter<TicketsState> emit,
  ) async {
    if (_sessionBloc.state.isAuthenticated) {
      _lookupGeneration++;
      _clearCachedLookup();
      emit(const TicketsState.initial());
      return;
    }
    if (state.isLoading ||
        state.status != TicketsLookupStatus.found ||
        state.ticket == null ||
        _lastTicketNumber == null ||
        _lastMobileNumber == null ||
        _lastLanguageCode == event.languageCode) {
      return;
    }

    final generation = ++_lookupGeneration;
    emit(const TicketsState.loading());

    final result = await _lookupGuestTicketUsecase(
      ticketNumber: _lastTicketNumber!,
      mobileNumber: _lastMobileNumber!,
      languageCode: event.languageCode,
    );

    if (generation != _lookupGeneration ||
        isClosed ||
        _sessionBloc.state.isAuthenticated) {
      return;
    }

    await result.fold<Future<void>>(
      (_) async => emit(const TicketsState.failure()),
      (GuestTicketLookupResult lookupResult) async {
        switch (lookupResult.status) {
          case GuestTicketLookupStatus.found:
            final ticket = lookupResult.ticket;
            if (ticket == null) {
              emit(const TicketsState.failure());
              return;
            }
            final isTrackingEligible =
                await _resolveGuestTrackingEligibility(
                  ticketNumber: ticket.ticketNumber,
                  guestMobile: _lastMobileNumber!,
                  generation: generation,
                );
            if (isTrackingEligible == null) {
              return;
            }
            _lastLanguageCode = event.languageCode;
            emit(
              TicketsState.found(
                ticket,
                isTrackingEligible: isTrackingEligible,
              ),
            );
          case GuestTicketLookupStatus.revokedExchanged:
            _clearCachedLookup();
            emit(const TicketsState.revokedExchanged());
          case GuestTicketLookupStatus.notFound:
            _clearCachedLookup();
            emit(const TicketsState.notFound());
        }
      },
    );
  }

  void _onLookupReset(
    GuestTicketLookupReset event,
    Emitter<TicketsState> emit,
  ) {
    _lookupGeneration++;
    _clearCachedLookup();
    emit(const TicketsState.initial());
  }

  void _onSessionReset(
    GuestTicketSessionReset event,
    Emitter<TicketsState> emit,
  ) {
    _lookupGeneration++;
    _clearCachedLookup();
    emit(const TicketsState.initial());
  }

  @override
  Future<void> close() async {
    _lookupGeneration++;
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    return super.close();
  }
}
