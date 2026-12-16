import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';

/// Concurrent event transformer so session transitions, resets, and rapid user
/// actions dispatch immediately while monotonic generation guards reject stale
/// asynchronous responses.
Stream<E> concurrentSessionBlocEvents<E>(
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

/// Normalizes authenticated user identity from [SessionState], returning `null`
/// for initial, guest, unauthenticated, expired, or blank-ID sessions.
String? normalizeAuthenticatedSessionUserId(SessionState session) {
  if (!session.isAuthenticated) {
    return null;
  }
  final trimmed = session.userId?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}
