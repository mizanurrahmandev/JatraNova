import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_check_tracking_eligibility_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_my_tickets_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_state.dart';

/// Concurrent event transformer so rapid filter switches and session transitions
/// dispatch immediately while [_loadGeneration] discards stale responses.
Stream<E> _concurrentMyTicketsEvents<E>(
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

/// Presentation state manager for authenticated My Tickets (`Phase 2.5 Step 2.3`).
///
/// Subscribes once to [SessionBloc] so identity changes clear previously
/// loaded ticket summaries immediately, fail closed when unauthenticated, and
/// reject stale asynchronous responses via [_loadGeneration] + active user
/// verification.
@injectable
class MyTicketsBloc extends Bloc<MyTicketsEvent, MyTicketsState> {
  MyTicketsBloc(
    this._loadMyTicketsUsecase,
    this._sessionBloc, {
    ICheckTrackingEligibilityUsecase? checkTrackingEligibilityUsecase,
  }) : _checkTrackingEligibilityUsecase = checkTrackingEligibilityUsecase,
       super(const MyTicketsState.initial()) {
    on<MyTicketsStarted>(_onStarted, transformer: _concurrentMyTicketsEvents);
    on<MyTicketsFilterChanged>(
      _onFilterChanged,
      transformer: _concurrentMyTicketsEvents,
    );
    on<MyTicketsRefreshRequested>(
      _onRefreshRequested,
      transformer: _concurrentMyTicketsEvents,
    );
    on<MyTicketsRetryRequested>(
      _onRetryRequested,
      transformer: _concurrentMyTicketsEvents,
    );
    on<MyTicketsLocaleRefreshed>(
      _onLocaleRefreshed,
      transformer: _concurrentMyTicketsEvents,
    );
    on<MyTicketsSessionChanged>(
      _onSessionChanged,
      transformer: _concurrentMyTicketsEvents,
    );

    _lastSessionUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextUserId = _normalizedAuthenticatedUserId(next);
      if (nextUserId == _lastSessionUserId) {
        return;
      }
      _lastSessionUserId = nextUserId;
      if (!isClosed) {
        add(MyTicketsSessionChanged(next));
      }
    });
  }

  final ILoadMyTicketsUsecase _loadMyTicketsUsecase;
  final SessionBloc _sessionBloc;
  final ICheckTrackingEligibilityUsecase? _checkTrackingEligibilityUsecase;

  StreamSubscription<SessionState>? _sessionSubscription;
  int _loadGeneration = 0;
  String? _inFlightRequestKey;
  String? _lastSessionUserId;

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

  static String _buildRequestKey({
    required String userId,
    required MyTicketsFilter filter,
    required String languageCode,
  }) => '$userId|${filter.name}|$languageCode';

  Future<void> _onStarted(
    MyTicketsStarted event,
    Emitter<MyTicketsState> emit,
  ) async {
    await _load(
      emit: emit,
      filter: state.selectedFilter,
      languageCode: event.languageCode,
    );
  }

  Future<void> _onFilterChanged(
    MyTicketsFilterChanged event,
    Emitter<MyTicketsState> emit,
  ) async {
    final targetLanguage = event.languageCode ?? state.languageCode;
    final currentUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);

    if (currentUserId == null) {
      _loadGeneration++;
      _inFlightRequestKey = null;
      emit(
        MyTicketsState.unauthenticated(
          selectedFilter: event.filter,
          languageCode: targetLanguage,
        ),
      );
      return;
    }

    final targetKey = _buildRequestKey(
      userId: currentUserId,
      filter: event.filter,
      languageCode: targetLanguage,
    );
    if (state.isLoading && _inFlightRequestKey == targetKey) {
      return;
    }
    if (event.filter == state.selectedFilter &&
        targetLanguage == state.languageCode &&
        (state.status == MyTicketsStatus.loaded ||
            state.status == MyTicketsStatus.empty)) {
      return;
    }

    await _load(
      emit: emit,
      filter: event.filter,
      languageCode: targetLanguage,
    );
  }

  Future<void> _onRefreshRequested(
    MyTicketsRefreshRequested event,
    Emitter<MyTicketsState> emit,
  ) async {
    await _load(
      emit: emit,
      filter: state.selectedFilter,
      languageCode: event.languageCode ?? state.languageCode,
    );
  }

  Future<void> _onRetryRequested(
    MyTicketsRetryRequested event,
    Emitter<MyTicketsState> emit,
  ) async {
    await _load(
      emit: emit,
      filter: state.selectedFilter,
      languageCode: event.languageCode ?? state.languageCode,
    );
  }

  Future<void> _onLocaleRefreshed(
    MyTicketsLocaleRefreshed event,
    Emitter<MyTicketsState> emit,
  ) async {
    if (event.languageCode == state.languageCode &&
        state.status != MyTicketsStatus.failure &&
        state.status != MyTicketsStatus.initial) {
      return;
    }
    await _load(
      emit: emit,
      filter: state.selectedFilter,
      languageCode: event.languageCode,
    );
  }

  Future<void> _onSessionChanged(
    MyTicketsSessionChanged event,
    Emitter<MyTicketsState> emit,
  ) async {
    final liveUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);
    final eventUserId = _normalizedAuthenticatedUserId(event.session);

    // Clear all previously loaded private summaries immediately on any
    // identity change (logout, expiration, guest->auth, or user A -> user B).
    _loadGeneration++;
    _inFlightRequestKey = null;

    if (liveUserId == null || eventUserId == null) {
      emit(
        MyTicketsState.unauthenticated(
          selectedFilter: MyTicketsFilter.upcoming,
          languageCode: state.languageCode,
        ),
      );
      return;
    }

    await _load(
      emit: emit,
      filter: MyTicketsFilter.upcoming,
      languageCode: state.languageCode,
      forceReload: true,
    );
  }

  Future<void> _load({
    required Emitter<MyTicketsState> emit,
    required MyTicketsFilter filter,
    required String languageCode,
    bool forceReload = false,
  }) async {
    final expectedUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);
    if (expectedUserId == null) {
      _loadGeneration++;
      _inFlightRequestKey = null;
      emit(
        MyTicketsState.unauthenticated(
          selectedFilter: filter,
          languageCode: languageCode,
        ),
      );
      return;
    }

    final requestKey = _buildRequestKey(
      userId: expectedUserId,
      filter: filter,
      languageCode: languageCode,
    );
    if (!forceReload && state.isLoading && _inFlightRequestKey == requestKey) {
      return;
    }

    final generation = ++_loadGeneration;
    _inFlightRequestKey = requestKey;

    emit(
      MyTicketsState(
        status: MyTicketsStatus.loading,
        selectedFilter: filter,
        languageCode: languageCode,
        tickets: const <MyTicketSummaryEntity>[],
        totalOwnedCount: 0,
      ),
    );

    final result = await _loadMyTicketsUsecase(
      filter: filter,
      languageCode: languageCode,
    );

    if (generation != _loadGeneration || isClosed) {
      return;
    }
    if (_normalizedAuthenticatedUserId(_sessionBloc.state) != expectedUserId) {
      return;
    }
    if (_inFlightRequestKey == requestKey) {
      _inFlightRequestKey = null;
    }

    await result.fold<Future<void>>(
      (Failure failure) async {
        if (failure.type == FailureType.unauthorized) {
          emit(
            MyTicketsState.unauthenticated(
              selectedFilter: filter,
              languageCode: languageCode,
            ),
          );
          return;
        }
        emit(
          MyTicketsState(
            status: MyTicketsStatus.failure,
            selectedFilter: filter,
            languageCode: languageCode,
            tickets: const <MyTicketSummaryEntity>[],
            totalOwnedCount: 0,
            failureType: failure.type,
            failureCode: failure.code,
          ),
        );
      },
      (MyTicketsLoadResult loadResult) async {
        final safeTickets = List<MyTicketSummaryEntity>.unmodifiable(
          loadResult.tickets,
        );
        final trackableTickets = <String>{};
        if (safeTickets.isNotEmpty &&
            _checkTrackingEligibilityUsecase != null) {
          final eligibilityResults = await Future.wait(
            safeTickets.map(
              (MyTicketSummaryEntity ticket) => _checkTrackingEligibilityUsecase(
                ticketNumber: ticket.ticketNumber,
              ),
            ),
          );
          if (generation != _loadGeneration || isClosed) {
            return;
          }
          if (_normalizedAuthenticatedUserId(_sessionBloc.state) !=
              expectedUserId) {
            return;
          }
          var unauthorized = false;
          for (var i = 0; i < safeTickets.length; i++) {
            eligibilityResults[i].fold(
              (Failure f) {
                if (f.type == FailureType.unauthorized) {
                  unauthorized = true;
                }
              },
              (JourneyTrackingEligibilityResult elig) {
                if (elig.isEligible) {
                  trackableTickets.add(safeTickets[i].ticketNumber);
                }
              },
            );
          }
          if (unauthorized) {
            emit(
              MyTicketsState.unauthenticated(
                selectedFilter: filter,
                languageCode: languageCode,
              ),
            );
            return;
          }
        }
        emit(
          MyTicketsState(
            status: safeTickets.isEmpty
                ? MyTicketsStatus.empty
                : MyTicketsStatus.loaded,
            selectedFilter: loadResult.filter,
            languageCode: languageCode,
            tickets: safeTickets,
            trackableTicketNumbers: Set<String>.unmodifiable(trackableTickets),
            totalOwnedCount: loadResult.totalOwnedCount,
          ),
        );
      },
    );
  }

  @override
  Future<void> close() async {
    _loadGeneration++;
    _inFlightRequestKey = null;
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    return super.close();
  }
}
