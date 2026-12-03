import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';

/// App-wide session BLoC handling Guest vs signed-in session pointers.
///
/// When `rememberMe` is true, `session_user_id` is persisted via
/// [IPreferencesService] and validated against SQLite via
/// [IGetUserByIdUsecase] on restoration. When false, the session stays in
/// memory for the current app run only and restarts as Guest.
@lazySingleton
class SessionBloc extends Bloc<SessionEvent, SessionState> {
  SessionBloc(this._preferencesService, this._getUserByIdUsecase)
    : super(const SessionState.initial()) {
    on<SessionRestored>(_onRestored);
    on<SessionStarted>(_onStarted);
    on<SessionCleared>(_onCleared);
    on<SessionExpiredNoticeDismissed>(_onExpiredNoticeDismissed);
  }

  final IPreferencesService _preferencesService;
  final IGetUserByIdUsecase _getUserByIdUsecase;
  bool _isRestoring = false;

  Future<void> _onRestored(
    SessionRestored event,
    Emitter<SessionState> emit,
  ) async {
    if (state.status != SessionStatus.initial || _isRestoring) {
      return;
    }

    _isRestoring = true;
    try {
      final rememberMe = _preferencesService.rememberMe;
      final storedUserId = _preferencesService.sessionUserId;

      if (!rememberMe || storedUserId == null || storedUserId.isEmpty) {
        if (storedUserId != null || rememberMe) {
          await _preferencesService.clearSession();
        }
        if (state.status == SessionStatus.initial) {
          emit(const SessionState.guest());
        }
        return;
      }

      final result = await _getUserByIdUsecase(storedUserId);
      if (state.status != SessionStatus.initial) {
        return;
      }

      await result.fold(
        (_) async {
          await _preferencesService.clearSession();
          emit(const SessionState.guest(showSessionExpiredNotice: true));
        },
        (user) async {
          emit(SessionState.authenticated(userId: user.id, isPersistent: true));
        },
      );
    } finally {
      _isRestoring = false;
    }
  }

  Future<void> _onStarted(
    SessionStarted event,
    Emitter<SessionState> emit,
  ) async {
    if (event.rememberMe) {
      await _preferencesService.savePersistentSession(userId: event.userId);
    } else {
      await _preferencesService.clearSession();
    }

    emit(
      SessionState.authenticated(
        userId: event.userId,
        isPersistent: event.rememberMe,
      ),
    );
  }

  Future<void> _onCleared(
    SessionCleared event,
    Emitter<SessionState> emit,
  ) async {
    await _preferencesService.clearSession();
    emit(const SessionState.guest());
  }

  void _onExpiredNoticeDismissed(
    SessionExpiredNoticeDismissed event,
    Emitter<SessionState> emit,
  ) {
    if (!state.showSessionExpiredNotice) {
      return;
    }
    if (state.isAuthenticated && state.userId != null) {
      emit(
        SessionState.authenticated(
          userId: state.userId!,
          isPersistent: state.isPersistent,
        ),
      );
    } else {
      emit(const SessionState.guest(showSessionExpiredNotice: false));
    }
  }
}
