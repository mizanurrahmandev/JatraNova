import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_booking_history_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_state.dart';

/// Concurrent event transformer so rapid filter switches and session changes
/// execute immediately while [_loadGeneration] discards stale responses.
Stream<E> _concurrentBookingHistoryEvents<E>(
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

/// Presentation state manager for authenticated Booking History
/// (`Phase 2.5 Step 2.9`).
///
/// Subscribes once to [SessionBloc], clears loaded records immediately on
/// identity changes, fails closed for guest/unauthenticated/blank sessions, and
/// rejects stale asynchronous responses via [_loadGeneration] and live session
/// verification.
@injectable
class BookingHistoryBloc
    extends Bloc<BookingHistoryEvent, BookingHistoryState> {
  BookingHistoryBloc(this._loadBookingHistoryUsecase, this._sessionBloc)
    : super(const BookingHistoryState.initial()) {
    on<BookingHistoryStarted>(
      _onStarted,
      transformer: _concurrentBookingHistoryEvents,
    );
    on<BookingHistoryFilterChanged>(
      _onFilterChanged,
      transformer: _concurrentBookingHistoryEvents,
    );
    on<BookingHistoryRefreshRequested>(
      _onRefreshRequested,
      transformer: _concurrentBookingHistoryEvents,
    );
    on<BookingHistoryRetryRequested>(
      _onRetryRequested,
      transformer: _concurrentBookingHistoryEvents,
    );
    on<BookingHistoryLocaleChanged>(
      _onLocaleChanged,
      transformer: _concurrentBookingHistoryEvents,
    );
    on<BookingHistorySessionChanged>(
      _onSessionChanged,
      transformer: _concurrentBookingHistoryEvents,
    );

    _lastSessionUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextUserId = _normalizedAuthenticatedUserId(next);
      if (nextUserId == _lastSessionUserId) {
        return;
      }
      _lastSessionUserId = nextUserId;
      if (!isClosed) {
        add(BookingHistorySessionChanged(next));
      }
    });
  }

  final ILoadBookingHistoryUsecase _loadBookingHistoryUsecase;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  int _loadGeneration = 0;
  String? _inFlightRequestKey;
  String? _lastSessionUserId;
  String? _activeDataUserId;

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
    required BookingHistoryFilter filter,
    required String languageCode,
  }) => '$userId|${filter.name}|$languageCode';

  Future<void> _onStarted(
    BookingHistoryStarted event,
    Emitter<BookingHistoryState> emit,
  ) async {
    final targetFilter = event.filter ?? state.selectedFilter;
    await _load(
      emit: emit,
      filter: targetFilter,
      languageCode: event.languageCode,
    );
  }

  Future<void> _onFilterChanged(
    BookingHistoryFilterChanged event,
    Emitter<BookingHistoryState> emit,
  ) async {
    final targetLanguage = event.languageCode ?? state.languageCode;
    final currentUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);

    if (currentUserId == null) {
      _loadGeneration++;
      _inFlightRequestKey = null;
      _activeDataUserId = null;
      emit(
        BookingHistoryState.unauthenticated(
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
        (state.status == BookingHistoryStatus.loaded ||
            state.status == BookingHistoryStatus.empty)) {
      return;
    }

    await _load(
      emit: emit,
      filter: event.filter,
      languageCode: targetLanguage,
    );
  }

  Future<void> _onRefreshRequested(
    BookingHistoryRefreshRequested event,
    Emitter<BookingHistoryState> emit,
  ) async {
    await _load(
      emit: emit,
      filter: state.selectedFilter,
      languageCode: event.languageCode ?? state.languageCode,
      forceReload: true,
    );
  }

  Future<void> _onRetryRequested(
    BookingHistoryRetryRequested event,
    Emitter<BookingHistoryState> emit,
  ) async {
    await _load(
      emit: emit,
      filter: state.selectedFilter,
      languageCode: event.languageCode ?? state.languageCode,
      forceReload: true,
    );
  }

  Future<void> _onLocaleChanged(
    BookingHistoryLocaleChanged event,
    Emitter<BookingHistoryState> emit,
  ) async {
    if (event.languageCode == state.languageCode &&
        state.status != BookingHistoryStatus.failure &&
        state.status != BookingHistoryStatus.initial) {
      return;
    }
    await _load(
      emit: emit,
      filter: state.selectedFilter,
      languageCode: event.languageCode,
    );
  }

  Future<void> _onSessionChanged(
    BookingHistorySessionChanged event,
    Emitter<BookingHistoryState> emit,
  ) async {
    final liveUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);
    final eventUserId = _normalizedAuthenticatedUserId(event.session);

    // Clear all previously loaded booking entries immediately on any identity
    // transition (logout, expiration, guest->auth, or user A -> user B).
    _loadGeneration++;
    _inFlightRequestKey = null;

    if (liveUserId == null || eventUserId == null || liveUserId != eventUserId) {
      _activeDataUserId = null;
      emit(
        BookingHistoryState.unauthenticated(
          selectedFilter: BookingHistoryFilter.all,
          languageCode: state.languageCode,
        ),
      );
      return;
    }

    final switchedAccounts =
        _activeDataUserId != null && _activeDataUserId != liveUserId;
    final nextFilter = switchedAccounts
        ? BookingHistoryFilter.all
        : state.selectedFilter;

    await _load(
      emit: emit,
      filter: nextFilter,
      languageCode: state.languageCode,
      forceReload: true,
    );
  }

  Future<void> _load({
    required Emitter<BookingHistoryState> emit,
    required BookingHistoryFilter filter,
    required String languageCode,
    bool forceReload = false,
  }) async {
    final expectedUserId = _normalizedAuthenticatedUserId(_sessionBloc.state);
    if (expectedUserId == null) {
      _loadGeneration++;
      _inFlightRequestKey = null;
      _activeDataUserId = null;
      emit(
        BookingHistoryState.unauthenticated(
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
    _activeDataUserId = expectedUserId;

    // Clear previously displayed entries immediately while loading.
    emit(
      BookingHistoryState(
        status: BookingHistoryStatus.loading,
        selectedFilter: filter,
        languageCode: languageCode,
        entries: const <BookingHistoryEntryEntity>[],
        totalBookingCount: 0,
      ),
    );

    final result = await _loadBookingHistoryUsecase(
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

    result.fold(
      (Failure failure) {
        if (failure.type == FailureType.unauthorized) {
          _activeDataUserId = null;
          emit(
            BookingHistoryState.unauthenticated(
              selectedFilter: filter,
              languageCode: languageCode,
            ),
          );
          return;
        }
        emit(
          BookingHistoryState(
            status: BookingHistoryStatus.failure,
            selectedFilter: filter,
            languageCode: languageCode,
            entries: const <BookingHistoryEntryEntity>[],
            totalBookingCount: 0,
            failureType: failure.type,
            failureCode: failure.code,
          ),
        );
      },
      (BookingHistoryLoadResult loadResult) {
        final safeEntries = List<BookingHistoryEntryEntity>.unmodifiable(
          loadResult.entries,
        );
        emit(
          BookingHistoryState(
            status: safeEntries.isEmpty
                ? BookingHistoryStatus.empty
                : BookingHistoryStatus.loaded,
            selectedFilter: loadResult.filter,
            languageCode: languageCode,
            entries: safeEntries,
            totalBookingCount: loadResult.totalBookingCount,
          ),
        );
      },
    );
  }

  @override
  Future<void> close() async {
    _loadGeneration++;
    _inFlightRequestKey = null;
    _activeDataUserId = null;
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    return super.close();
  }
}
