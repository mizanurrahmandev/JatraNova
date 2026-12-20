import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_ticket_flex_eligibility_usecase.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_check_tracking_eligibility_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_ticket_details_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_state.dart';

/// Concurrent event transformer so switching tickets, locale updates, and
/// session transitions dispatch immediately while generation checks reject stale
/// responses.
Stream<E> _concurrentTicketDetailsEvents<E>(
  Stream<E> events,
  EventMapper<E> mapper,
) {
  late final StreamController<E> controller;
  final innerSubscriptions = <StreamSubscription<E>>{};
  StreamSubscription<E>? inputSubscription;
  var isInputDone = false;

  void tryClose() {
    if (isInputDone && innerSubscriptions.isEmpty && !controller.isClosed) {
      controller.close();
    }
  }

  controller = StreamController<E>(
    sync: true,
    onListen: () {
      inputSubscription = events.listen(
        (E event) {
          late final StreamSubscription<E> innerSub;
          innerSub = mapper(event).listen(
            controller.add,
            onError: controller.addError,
            onDone: () {
              innerSubscriptions.remove(innerSub);
              tryClose();
            },
          );
          innerSubscriptions.add(innerSub);
        },
        onError: controller.addError,
        onDone: () {
          isInputDone = true;
          tryClose();
        },
      );
    },
    onCancel: () async {
      await inputSubscription?.cancel();
      final pending = innerSubscriptions.toList(growable: false);
      innerSubscriptions.clear();
      await Future.wait(pending.map((StreamSubscription<E> s) => s.cancel()));
    },
  );

  return controller.stream;
}

/// Presentation BLoC for Ticket Details (`Phase 2.5 Step 2.6`).
///
/// Delegates ownership, guest mobile verification, fare/payment retrieval, and
/// Ticket Flex privacy rules exclusively to [ILoadTicketDetailsUsecase].
/// Subscribes once to [SessionBloc] so identity changes immediately clear
/// prior ticket details and reject stale asynchronous responses.
@injectable
class TicketDetailsBloc extends Bloc<TicketDetailsEvent, TicketDetailsState> {
  TicketDetailsBloc(
    this._loadTicketDetailsUsecase,
    this._sessionBloc, {
    ILoadTicketFlexEligibilityUsecase? loadTicketFlexEligibilityUsecase,
    ICheckTrackingEligibilityUsecase? checkTrackingEligibilityUsecase,
  }) : _loadTicketFlexEligibilityUsecase = loadTicketFlexEligibilityUsecase,
       _checkTrackingEligibilityUsecase = checkTrackingEligibilityUsecase,
       super(const TicketDetailsState.initial()) {
    on<TicketDetailsStarted>(
      _onStarted,
      transformer: _concurrentTicketDetailsEvents,
    );
    on<TicketDetailsRefreshRequested>(
      _onRefreshRequested,
      transformer: _concurrentTicketDetailsEvents,
    );
    on<TicketDetailsRetryRequested>(
      _onRetryRequested,
      transformer: _concurrentTicketDetailsEvents,
    );
    on<TicketDetailsLocaleChanged>(
      _onLocaleChanged,
      transformer: _concurrentTicketDetailsEvents,
    );
    on<TicketDetailsSessionChanged>(
      _onSessionChanged,
      transformer: _concurrentTicketDetailsEvents,
    );

    _lastSessionUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextUserId = _normalizedAuthenticatedUserId(next);
      if (nextUserId == _lastSessionUserId) {
        return;
      }
      _lastSessionUserId = nextUserId;
      if (!isClosed) {
        add(TicketDetailsSessionChanged(next));
      }
    });
  }

  final ILoadTicketDetailsUsecase _loadTicketDetailsUsecase;
  final SessionBloc _sessionBloc;
  final ILoadTicketFlexEligibilityUsecase? _loadTicketFlexEligibilityUsecase;
  final ICheckTrackingEligibilityUsecase? _checkTrackingEligibilityUsecase;

  StreamSubscription<SessionState>? _sessionSubscription;
  int _loadGeneration = 0;
  String? _inFlightRequestKey;
  String? _lastSessionUserId;

  String? _activeTicketNumber;
  String? _activeGuestMobile;

  static String? _normalizedAuthenticatedUserId(SessionState session) {
    if (!session.isAuthenticated) {
      return null;
    }
    final trimmed = session.userId?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  static String _buildSessionScopeKey(String? authUserId, String? guestMobile) {
    if (authUserId != null) {
      return 'auth:$authUserId';
    }
    final trimmedMobile = guestMobile?.trim();
    if (trimmedMobile != null && trimmedMobile.isNotEmpty) {
      return 'guest:${trimmedMobile.hashCode}';
    }
    return 'unauthenticated';
  }

  static String _buildRequestKey({
    required String scopeKey,
    required String ticketNumber,
    required String languageCode,
  }) => '$scopeKey|$ticketNumber|$languageCode';

  Future<void> _onStarted(
    TicketDetailsStarted event,
    Emitter<TicketDetailsState> emit,
  ) async {
    final trimmedTicket = event.ticketNumber.trim();
    if (trimmedTicket.isEmpty) {
      _loadGeneration++;
      _inFlightRequestKey = null;
      _activeTicketNumber = null;
      _activeGuestMobile = null;
      emit(
        TicketDetailsState(
          status: TicketDetailsStatus.failure,
          ticketNumber: null,
          languageCode: event.languageCode,
          details: null,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    final authUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);
    final trimmedGuestMobile = event.guestMobile?.trim();
    final nextGuestMobile = authUserId == null
        ? (trimmedGuestMobile != null && trimmedGuestMobile.isNotEmpty
              ? trimmedGuestMobile
              : event.guestMobile)
        : null;

    await _load(
      emit: emit,
      ticketNumber: trimmedTicket,
      guestMobile: nextGuestMobile,
      languageCode: event.languageCode,
    );
  }

  Future<void> _onRefreshRequested(
    TicketDetailsRefreshRequested event,
    Emitter<TicketDetailsState> emit,
  ) async {
    final ticketNumber = _activeTicketNumber;
    final targetLanguage = event.languageCode ?? state.languageCode;
    if (ticketNumber == null || ticketNumber.trim().isEmpty) {
      if (_normalizedAuthenticatedUserId(_sessionBloc.state) == null &&
          _activeGuestMobile == null) {
        emit(TicketDetailsState.unauthenticated(languageCode: targetLanguage));
        return;
      }
      emit(
        TicketDetailsState(
          status: TicketDetailsStatus.failure,
          languageCode: targetLanguage,
          failureType: FailureType.validation,
          failureCode: 'ticket_number_required',
        ),
      );
      return;
    }

    await _load(
      emit: emit,
      ticketNumber: ticketNumber,
      guestMobile: _normalizedAuthenticatedUserId(_sessionBloc.state) == null
          ? _activeGuestMobile
          : null,
      languageCode: targetLanguage,
    );
  }

  Future<void> _onRetryRequested(
    TicketDetailsRetryRequested event,
    Emitter<TicketDetailsState> emit,
  ) async {
    await _onRefreshRequested(
      TicketDetailsRefreshRequested(languageCode: event.languageCode),
      emit,
    );
  }

  Future<void> _onLocaleChanged(
    TicketDetailsLocaleChanged event,
    Emitter<TicketDetailsState> emit,
  ) async {
    final ticketNumber = _activeTicketNumber;
    if (ticketNumber == null || ticketNumber.trim().isEmpty) {
      emit(
        TicketDetailsState(
          status: state.status,
          ticketNumber: state.ticketNumber,
          languageCode: event.languageCode,
          details: state.details,
          failureType: state.failureType,
          failureCode: state.failureCode,
        ),
      );
      return;
    }
    if (event.languageCode == state.languageCode &&
        state.status != TicketDetailsStatus.failure &&
        state.status != TicketDetailsStatus.initial) {
      return;
    }

    await _load(
      emit: emit,
      ticketNumber: ticketNumber,
      guestMobile: _normalizedAuthenticatedUserId(_sessionBloc.state) == null
          ? _activeGuestMobile
          : null,
      languageCode: event.languageCode,
    );
  }

  Future<void> _onSessionChanged(
    TicketDetailsSessionChanged event,
    Emitter<TicketDetailsState> emit,
  ) async {
    final liveAuthUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);
    final eventAuthUserId = _normalizedAuthenticatedUserId(event.session);

    // Immediately invalidate any in-flight request and purge all guest
    // verification inputs & loaded details on any identity transition.
    _loadGeneration++;
    _inFlightRequestKey = null;
    _activeGuestMobile = null;

    if (liveAuthUserId == null || eventAuthUserId == null) {
      // Retain _activeTicketNumber only if SessionStatus.initial was still
      // restoring before emitting authenticated; clear on actual logout/guest.
      if (event.session.status != SessionStatus.initial) {
        _activeTicketNumber = null;
      }
      emit(
        TicketDetailsState.unauthenticated(languageCode: state.languageCode),
      );
      return;
    }

    final currentTicket = _activeTicketNumber;
    if (currentTicket == null || currentTicket.trim().isEmpty) {
      emit(
        TicketDetailsState(
          status: TicketDetailsStatus.initial,
          ticketNumber: null,
          languageCode: state.languageCode,
          details: null,
        ),
      );
      return;
    }

    await _load(
      emit: emit,
      ticketNumber: currentTicket,
      guestMobile: null,
      languageCode: state.languageCode,
      forceReload: true,
    );
  }

  Future<void> _load({
    required Emitter<TicketDetailsState> emit,
    required String ticketNumber,
    required String? guestMobile,
    required String languageCode,
    bool forceReload = false,
  }) async {
    final expectedAuthUserId = _normalizedAuthenticatedUserId(
      _sessionBloc.state,
    );

    // Preserve active context cleanly (cleared automatically on logout/auth switch).
    _activeTicketNumber = ticketNumber;
    _activeGuestMobile = expectedAuthUserId == null ? guestMobile : null;

    // Unauthenticated access without guest verification input fails closed
    // without querying the repository.
    if (expectedAuthUserId == null && guestMobile == null) {
      _loadGeneration++;
      _inFlightRequestKey = null;
      emit(TicketDetailsState.unauthenticated(languageCode: languageCode));
      return;
    }

    final scopeKey = _buildSessionScopeKey(
      expectedAuthUserId,
      _activeGuestMobile,
    );
    final requestKey = _buildRequestKey(
      scopeKey: scopeKey,
      ticketNumber: ticketNumber,
      languageCode: languageCode,
    );
    if (!forceReload && state.isLoading && _inFlightRequestKey == requestKey) {
      return;
    }

    final generation = ++_loadGeneration;
    _inFlightRequestKey = requestKey;

    // Never display the previous ticket's details while loading.
    emit(
      TicketDetailsState(
        status: TicketDetailsStatus.loading,
        ticketNumber: ticketNumber,
        languageCode: languageCode,
        details: null,
      ),
    );

    final result = await _loadTicketDetailsUsecase(
      ticketNumber: ticketNumber,
      guestMobile: expectedAuthUserId == null ? _activeGuestMobile : null,
      languageCode: languageCode,
    );

    if (generation != _loadGeneration || isClosed) {
      return;
    }
    if (_normalizedAuthenticatedUserId(_sessionBloc.state) !=
        expectedAuthUserId) {
      return;
    }
    if (_inFlightRequestKey == requestKey) {
      _inFlightRequestKey = null;
    }

    await result.fold<Future<void>>(
      (Failure failure) async {
        if (failure.type == FailureType.unauthorized) {
          _activeGuestMobile = null;
          emit(TicketDetailsState.unauthenticated(languageCode: languageCode));
          return;
        }
        emit(
          TicketDetailsState(
            status: TicketDetailsStatus.failure,
            ticketNumber: ticketNumber,
            languageCode: languageCode,
            details: null,
            failureType: failure.type,
            failureCode: failure.code,
          ),
        );
      },
      (TicketDetailsLoadResult loadResult) async {
        switch (loadResult.status) {
          case TicketDetailsLoadStatus.found:
            final entity = loadResult.details;
            if (entity == null) {
              emit(
                TicketDetailsState(
                  status: TicketDetailsStatus.failure,
                  ticketNumber: ticketNumber,
                  languageCode: languageCode,
                  details: null,
                  failureType: FailureType.unknown,
                  failureCode: 'ticket_details_failed',
                ),
              );
              return;
            }
            TicketFlexEligibilityEntity? flexEligibility;
            final shouldCheckFlex =
                expectedAuthUserId != null &&
                _activeGuestMobile == null &&
                _loadTicketFlexEligibilityUsecase != null &&
                entity.ticketStatus == TicketStatus.issued &&
                !entity.isConnecting &&
                !entity.isTransferredReplacementTicket &&
                entity.cancellationSummary == null;
            if (shouldCheckFlex) {
              final flexResult = await _loadTicketFlexEligibilityUsecase(
                ticketNumber: entity.ticketNumber,
                languageCode: languageCode,
              );
              if (generation != _loadGeneration ||
                  isClosed ||
                  _normalizedAuthenticatedUserId(_sessionBloc.state) !=
                      expectedAuthUserId) {
                return;
              }
              var unauthorizedFlex = false;
              flexResult.fold((Failure f) {
                if (f.type == FailureType.unauthorized) {
                  unauthorizedFlex = true;
                }
              }, (TicketFlexEligibilityEntity elig) => flexEligibility = elig);
              if (unauthorizedFlex) {
                _activeGuestMobile = null;
                emit(
                  TicketDetailsState.unauthenticated(
                    languageCode: languageCode,
                  ),
                );
                return;
              }
            }
            var isTrackingEligible = false;
            if (_checkTrackingEligibilityUsecase != null) {
              final trackingEligResult = await _checkTrackingEligibilityUsecase(
                ticketNumber: entity.ticketNumber,
                guestMobile:
                    expectedAuthUserId == null ? _activeGuestMobile : null,
              );
              if (generation != _loadGeneration ||
                  isClosed ||
                  _normalizedAuthenticatedUserId(_sessionBloc.state) !=
                      expectedAuthUserId) {
                return;
              }
              var unauthorizedTracking = false;
              trackingEligResult.fold(
                (Failure f) {
                  if (f.type == FailureType.unauthorized) {
                    unauthorizedTracking = true;
                  }
                },
                (JourneyTrackingEligibilityResult elig) {
                  isTrackingEligible = elig.isEligible;
                },
              );
              if (unauthorizedTracking) {
                _activeGuestMobile = null;
                emit(
                  TicketDetailsState.unauthenticated(
                    languageCode: languageCode,
                  ),
                );
                return;
              }
            }
            emit(
              TicketDetailsState(
                status: TicketDetailsStatus.loaded,
                ticketNumber: entity.ticketNumber,
                languageCode: languageCode,
                details: entity,
                ticketFlexEligibility: flexEligibility,
                isTrackingEligible: isTrackingEligible,
              ),
            );
          case TicketDetailsLoadStatus.notFound:
            emit(
              TicketDetailsState(
                status: TicketDetailsStatus.notFound,
                ticketNumber: ticketNumber,
                languageCode: languageCode,
                details: null,
              ),
            );
          case TicketDetailsLoadStatus.revokedExchanged:
            emit(
              TicketDetailsState(
                status: TicketDetailsStatus.revokedExchanged,
                ticketNumber: ticketNumber,
                languageCode: languageCode,
                details: null,
              ),
            );
        }
      },
    );
  }

  @override
  Future<void> close() async {
    _loadGeneration++;
    _inFlightRequestKey = null;
    _activeTicketNumber = null;
    _activeGuestMobile = null;
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    return super.close();
  }
}
