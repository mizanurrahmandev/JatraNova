import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_hold_owner_provider.dart';
import 'package:jatra_nova/features/booking/domain/services/i_guest_session_store.dart';

@LazySingleton(as: IBookingHoldOwnerProvider)
class BookingHoldOwnerProviderImpl implements IBookingHoldOwnerProvider {
  BookingHoldOwnerProviderImpl(
    this._sessionBloc,
    this._authRepository,
    this._guestSessionStore,
  ) {
    _wasAuthenticated = _sessionBloc.state.isAuthenticated;
    _sessionSubscription = _sessionBloc.stream.listen(_handleSessionChange);
  }

  final SessionBloc _sessionBloc;
  final IAuthRepository _authRepository;
  final IGuestSessionStore _guestSessionStore;

  late final StreamSubscription<SessionState> _sessionSubscription;
  bool _wasAuthenticated = false;
  bool _pendingGuestRotation = false;
  int _guestMutationEpoch = 0;
  Future<void>? _pendingClearFuture;

  void _handleSessionChange(SessionState nextState) {
    if (_wasAuthenticated && !nextState.isAuthenticated) {
      _markGuestResetPending();
    }
    _wasAuthenticated = nextState.isAuthenticated;
  }

  void _syncAuthTransitionGuard(SessionState current) {
    if (_wasAuthenticated && !current.isAuthenticated) {
      _markGuestResetPending();
    }
    _wasAuthenticated = current.isAuthenticated;
  }

  void _markGuestResetPending() {
    _pendingGuestRotation = true;
    final epoch = ++_guestMutationEpoch;
    _pendingClearFuture = _clearGuestStoreIfStillEpoch(epoch);
  }

  Future<void> _clearGuestStoreIfStillEpoch(int epoch) async {
    if (_guestMutationEpoch != epoch) {
      return;
    }
    await _guestSessionStore.clearGuestSessionId();
  }

  Future<Either<Failure, String>> _resolvePersistentGuestId() async {
    final pendingClear = _pendingClearFuture;
    final shouldRotate = _pendingGuestRotation;
    _guestMutationEpoch++;
    _pendingClearFuture = null;
    if (pendingClear != null) {
      await pendingClear;
    }

    final result = shouldRotate
        ? await _guestSessionStore.rotateGuestSessionId()
        : await _guestSessionStore.getOrCreateGuestSessionId();
    if (result.isRight()) {
      _pendingGuestRotation = false;
    }
    return result;
  }

  @override
  SeatHoldOwner? resolveOwnerForRead() {
    final session = _sessionBloc.state;
    _syncAuthTransitionGuard(session);

    if (session.isAuthenticated) {
      final userId = session.userId?.trim();
      if (userId == null || userId.isEmpty) {
        return null;
      }
      return SeatHoldOwner.authenticated(userId);
    }

    if (_pendingGuestRotation) {
      return null;
    }

    final existingGuestId = _guestSessionStore.getCurrentGuestSessionId();
    if (existingGuestId == null || existingGuestId.isEmpty) {
      return null;
    }
    return SeatHoldOwner.guest(existingGuestId);
  }

  @override
  Future<Either<Failure, SeatHoldOwner>> resolveOwnerForWrite() async {
    final session = _sessionBloc.state;
    _syncAuthTransitionGuard(session);

    if (session.isAuthenticated) {
      final userId = session.userId?.trim();
      if (userId == null || userId.isEmpty) {
        return const Left<Failure, SeatHoldOwner>(
          Failure(
            type: FailureType.unauthorized,
            code: 'authentication_required',
          ),
        );
      }

      final userResult = await _authRepository.getUserById(userId);
      return userResult.fold(
        (Failure failure) => Left<Failure, SeatHoldOwner>(
          failure.type == FailureType.notFound
              ? const Failure(
                  type: FailureType.unauthorized,
                  code: 'authentication_required',
                )
              : failure,
        ),
        (user) =>
            Right<Failure, SeatHoldOwner>(SeatHoldOwner.authenticated(user.id)),
      );
    }

    final guestIdResult = await _resolvePersistentGuestId();
    return guestIdResult.map(SeatHoldOwner.guest);
  }

  @override
  Future<Either<Failure, SeatHoldOwner>> resolveOrCreateGuestOwner() async {
    final session = _sessionBloc.state;
    _syncAuthTransitionGuard(session);

    if (session.isAuthenticated) {
      return const Left<Failure, SeatHoldOwner>(
        Failure(
          type: FailureType.validation,
          code: 'cannot_use_guest_owner_while_authenticated',
        ),
      );
    }

    final guestIdResult = await _resolvePersistentGuestId();
    return guestIdResult.map(SeatHoldOwner.guest);
  }

  @override
  void resetGuestSession() {
    _markGuestResetPending();
  }

  @override
  @disposeMethod
  void dispose() {
    _sessionSubscription.cancel();
  }
}
