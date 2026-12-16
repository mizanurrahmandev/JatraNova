import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/bloc_session_helpers.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_notifications_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_mark_all_notifications_read_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_mark_notification_read_usecase.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_state.dart';

/// Authenticated Notifications Inbox BLoC (`D8`).
///
/// Subscribes to [SessionBloc] so identity switches clear previous user
/// notifications immediately and reject stale asynchronous emissions.
@injectable
class NotificationsBloc extends Bloc<NotificationsEvent, NotificationsState> {
  NotificationsBloc(
    this._loadNotificationsUsecase,
    this._markNotificationReadUsecase,
    this._markAllNotificationsReadUsecase,
    this._sessionBloc,
  ) : super(const NotificationsState.initial()) {
    on<NotificationsStarted>(
      _onStarted,
      transformer: concurrentSessionBlocEvents,
    );
    on<NotificationsRefreshRequested>(
      _onRefreshRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<NotificationsRetryRequested>(
      _onRetryRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<NotificationsMarkReadRequested>(
      _onMarkReadRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<NotificationsMarkAllReadRequested>(
      _onMarkAllReadRequested,
      transformer: concurrentSessionBlocEvents,
    );
    on<NotificationsReset>(_onReset, transformer: concurrentSessionBlocEvents);
    on<NotificationsSessionChanged>(
      _onSessionChanged,
      transformer: concurrentSessionBlocEvents,
    );

    _lastSessionUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextUserId = normalizeAuthenticatedSessionUserId(next);
      if (nextUserId == _lastSessionUserId) {
        return;
      }
      _lastSessionUserId = nextUserId;
      add(NotificationsSessionChanged(next));
    });
  }

  final ILoadNotificationsUsecase _loadNotificationsUsecase;
  final IMarkNotificationReadUsecase _markNotificationReadUsecase;
  final IMarkAllNotificationsReadUsecase _markAllNotificationsReadUsecase;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  String? _lastSessionUserId;
  int _operationGeneration = 0;
  int _loadSequence = 0;
  String? _inFlightLoadKey;
  bool _isMarkingAllRead = false;
  final Set<String> _markingNotificationIds = <String>{};

  Future<void> _onStarted(
    NotificationsStarted event,
    Emitter<NotificationsState> emit,
  ) async {
    await _loadNotifications(
      emit: emit,
      languageCode: _normalizeLanguage(event.languageCode),
    );
  }

  Future<void> _onRefreshRequested(
    NotificationsRefreshRequested event,
    Emitter<NotificationsState> emit,
  ) async {
    await _loadNotifications(
      emit: emit,
      languageCode: _normalizeLanguage(
        event.languageCode ?? state.languageCode,
      ),
    );
  }

  Future<void> _onRetryRequested(
    NotificationsRetryRequested event,
    Emitter<NotificationsState> emit,
  ) async {
    await _loadNotifications(
      emit: emit,
      languageCode: _normalizeLanguage(
        event.languageCode ?? state.languageCode,
      ),
    );
  }

  Future<void> _loadNotifications({
    required Emitter<NotificationsState> emit,
    required String languageCode,
  }) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const NotificationsState.unauthenticated());
      return;
    }

    final dedupKey = 'notif|$expectedUserId|$languageCode';
    if (_inFlightLoadKey == dedupKey) {
      return;
    }

    final generation = _operationGeneration;
    final loadSeq = ++_loadSequence;
    _inFlightLoadKey = dedupKey;

    emit(
      state.copyWith(
        status: NotificationsStatus.loading,
        languageCode: languageCode,
        clearFailure: true,
      ),
    );

    final result = await _loadNotificationsUsecase(languageCode: languageCode);

    if (_isStale(generation, expectedUserId)) {
      return;
    }
    if (_inFlightLoadKey == dedupKey) {
      _inFlightLoadKey = null;
    }
    if (loadSeq != _loadSequence) {
      return;
    }

    result.fold(
      (Failure failure) => _emitFailure(emit, failure, languageCode),
      (List<NotificationEntity> items) {
        final immutableList = List<NotificationEntity>.unmodifiable(items);
        emit(
          state.copyWith(
            status: immutableList.isEmpty
                ? NotificationsStatus.empty
                : NotificationsStatus.loaded,
            notifications: immutableList,
            languageCode: languageCode,
            clearFailure: true,
          ),
        );
      },
    );
  }

  Future<void> _onMarkReadRequested(
    NotificationsMarkReadRequested event,
    Emitter<NotificationsState> emit,
  ) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const NotificationsState.unauthenticated());
      return;
    }

    final notificationId = event.notificationId.trim();
    if (notificationId.isEmpty) {
      emit(
        state.copyWith(
          status: NotificationsStatus.failure,
          failureType: FailureType.validation,
          failureCode: 'notification_id_required',
        ),
      );
      return;
    }

    if (_isMarkingAllRead || _markingNotificationIds.contains(notificationId)) {
      return;
    }

    final generation = _operationGeneration;
    _markingNotificationIds.add(notificationId);

    emit(
      state.copyWith(
        markingNotificationIds: Set<String>.unmodifiable(
          _markingNotificationIds,
        ),
        clearFailure: true,
      ),
    );

    final result = await _markNotificationReadUsecase(
      notificationId: notificationId,
    );

    if (_isStale(generation, expectedUserId)) {
      return;
    }
    _markingNotificationIds.remove(notificationId);

    result.fold(
      (Failure failure) => _emitFailure(emit, failure, state.languageCode),
      (Unit _) {
        final updated = List<NotificationEntity>.unmodifiable(
          state.notifications.map(
            (NotificationEntity item) =>
                item.id == notificationId ? item.copyWith(isRead: true) : item,
          ),
        );
        emit(
          state.copyWith(
            status: updated.isEmpty
                ? NotificationsStatus.empty
                : NotificationsStatus.loaded,
            notifications: updated,
            markingNotificationIds: Set<String>.unmodifiable(
              _markingNotificationIds,
            ),
            clearFailure: true,
          ),
        );
      },
    );
  }

  Future<void> _onMarkAllReadRequested(
    NotificationsMarkAllReadRequested event,
    Emitter<NotificationsState> emit,
  ) async {
    final expectedUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    if (expectedUserId == null) {
      _invalidateWorkflowState();
      emit(const NotificationsState.unauthenticated());
      return;
    }

    if (_isMarkingAllRead) {
      return;
    }

    final generation = _operationGeneration;
    _isMarkingAllRead = true;

    emit(
      state.copyWith(
        status: NotificationsStatus.markingAllRead,
        isMarkingAllRead: true,
        clearFailure: true,
      ),
    );

    final result = await _markAllNotificationsReadUsecase();

    if (_isStale(generation, expectedUserId)) {
      return;
    }
    _isMarkingAllRead = false;

    result.fold(
      (Failure failure) => _emitFailure(emit, failure, state.languageCode),
      (int _) {
        final updated = List<NotificationEntity>.unmodifiable(
          state.notifications.map(
            (NotificationEntity item) =>
                item.isRead ? item : item.copyWith(isRead: true),
          ),
        );
        emit(
          state.copyWith(
            status: updated.isEmpty
                ? NotificationsStatus.empty
                : NotificationsStatus.loaded,
            notifications: updated,
            isMarkingAllRead: false,
            clearFailure: true,
          ),
        );
      },
    );
  }

  Future<void> _onReset(
    NotificationsReset event,
    Emitter<NotificationsState> emit,
  ) async {
    _invalidateWorkflowState();
    emit(const NotificationsState.initial());
  }

  Future<void> _onSessionChanged(
    NotificationsSessionChanged event,
    Emitter<NotificationsState> emit,
  ) async {
    final liveAuthUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    final eventAuthUserId = normalizeAuthenticatedSessionUserId(event.session);

    _invalidateWorkflowState();

    if (liveAuthUserId == null || eventAuthUserId == null) {
      emit(const NotificationsState.unauthenticated());
      return;
    }

    emit(const NotificationsState.initial());
  }

  void _emitFailure(
    Emitter<NotificationsState> emit,
    Failure failure,
    String languageCode,
  ) {
    if (failure.type == FailureType.unauthorized) {
      _invalidateWorkflowState();
      emit(const NotificationsState.unauthenticated());
      return;
    }
    emit(
      state.copyWith(
        status: NotificationsStatus.failure,
        markingNotificationIds: Set<String>.unmodifiable(
          _markingNotificationIds,
        ),
        isMarkingAllRead: _isMarkingAllRead,
        languageCode: languageCode,
        failureType: failure.type,
        failureCode: failure.code,
      ),
    );
  }

  bool _isStale(int generation, String expectedUserId) =>
      generation != _operationGeneration ||
      isClosed ||
      normalizeAuthenticatedSessionUserId(_sessionBloc.state) != expectedUserId;

  String _normalizeLanguage(String raw) {
    final normalized = raw.trim().toLowerCase();
    return normalized == 'bn' ? 'bn' : 'en';
  }

  void _invalidateWorkflowState() {
    _operationGeneration++;
    _loadSequence++;
    _inFlightLoadKey = null;
    _isMarkingAllRead = false;
    _markingNotificationIds.clear();
  }

  @override
  Future<void> close() async {
    _invalidateWorkflowState();
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
    return super.close();
  }
}
