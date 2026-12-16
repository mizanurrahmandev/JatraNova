import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_notifications_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_mark_all_notifications_read_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_mark_notification_read_usecase.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeLoadNotificationsUsecase implements ILoadNotificationsUsecase {
  _FakeLoadNotificationsUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, List<NotificationEntity>>> Function({
    required String? sessionUserId,
    required String languageCode,
  })
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, List<NotificationEntity>>> call({
    required String languageCode,
  }) {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(sessionUserId: userId, languageCode: languageCode);
  }
}

class _FakeMarkNotificationReadUsecase implements IMarkNotificationReadUsecase {
  _FakeMarkNotificationReadUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, Unit>> Function({
    required String? sessionUserId,
    required String notificationId,
  })
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, Unit>> call({required String notificationId}) {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(sessionUserId: userId, notificationId: notificationId);
  }
}

class _FakeMarkAllNotificationsReadUsecase
    implements IMarkAllNotificationsReadUsecase {
  _FakeMarkAllNotificationsReadUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, int>> Function({required String? sessionUserId})
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, int>> call() {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(sessionUserId: userId);
  }
}

NotificationEntity _notification({required String id, bool isRead = false}) {
  return NotificationEntity(
    id: id,
    title: 'Ticket Flex Approved',
    message: 'Your request is ready for review.',
    category: NotificationCategory.exchange,
    isRead: isRead,
    createdAt: DateTime.utc(2026, 12, 16, 10),
    relatedRecordType: 'ticket_exchange_request',
    relatedRecordId: 'req-1',
  );
}

Future<void> _pumpEventLoop() => Future<void>.delayed(Duration.zero);

void main() {
  late _MockSessionBloc sessionBloc;
  late StreamController<SessionState> sessionController;
  late SessionState currentSession;

  setUp(() {
    sessionBloc = _MockSessionBloc();
    sessionController = StreamController<SessionState>.broadcast();
    currentSession = const SessionState.authenticated(
      userId: 'user-a',
      isPersistent: true,
    );
    when(() => sessionBloc.state).thenAnswer((_) => currentSession);
    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);
  });

  tearDown(() async {
    await sessionController.close();
  });

  test('guest or unauthenticated access is blocked immediately', () async {
    currentSession = const SessionState.guest();
    final loadNotifs = _FakeLoadNotificationsUsecase(
      sessionBloc,
      ({required sessionUserId, required languageCode}) async =>
          const Right<Failure, List<NotificationEntity>>(
            <NotificationEntity>[],
          ),
    );
    final markOne = _FakeMarkNotificationReadUsecase(
      sessionBloc,
      ({required sessionUserId, required notificationId}) async =>
          const Right<Failure, Unit>(unit),
    );
    final markAll = _FakeMarkAllNotificationsReadUsecase(
      sessionBloc,
      ({required sessionUserId}) async => const Right<Failure, int>(0),
    );

    final bloc = NotificationsBloc(loadNotifs, markOne, markAll, sessionBloc);
    final states = <NotificationsState>[];
    final sub = bloc.stream.listen(states.add);

    bloc.add(const NotificationsStarted());
    await _pumpEventLoop();

    expect(states.last.status, NotificationsStatus.unauthenticated);
    expect(loadNotifs.callCount, 0);

    await sub.cancel();
    await bloc.close();
  });

  test(
    'loads notifications, marks one read, and deduplicates concurrent mark-read & mark-all-read',
    () async {
      final markOneCompleter = Completer<Either<Failure, Unit>>();
      final markAllCompleter = Completer<Either<Failure, int>>();
      final loadNotifs = _FakeLoadNotificationsUsecase(
        sessionBloc,
        ({required sessionUserId, required languageCode}) async =>
            Right<Failure, List<NotificationEntity>>(<NotificationEntity>[
              _notification(id: 'n-1', isRead: false),
              _notification(id: 'n-2', isRead: false),
            ]),
      );
      final markOne = _FakeMarkNotificationReadUsecase(
        sessionBloc,
        ({required sessionUserId, required notificationId}) =>
            markOneCompleter.future,
      );
      final markAll = _FakeMarkAllNotificationsReadUsecase(
        sessionBloc,
        ({required sessionUserId}) => markAllCompleter.future,
      );

      final bloc = NotificationsBloc(loadNotifs, markOne, markAll, sessionBloc);
      final states = <NotificationsState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const NotificationsStarted());
      await _pumpEventLoop();
      expect(states.last.status, NotificationsStatus.loaded);
      expect(states.last.unreadCount, 2);

      bloc.add(const NotificationsMarkReadRequested(notificationId: 'n-1'));
      await _pumpEventLoop();
      // Duplicate concurrent mark-read on same id must be ignored
      bloc.add(const NotificationsMarkReadRequested(notificationId: 'n-1'));
      await _pumpEventLoop();
      expect(markOne.callCount, 1);
      expect(states.last.isMarking('n-1'), isTrue);

      markOneCompleter.complete(const Right<Failure, Unit>(unit));
      await _pumpEventLoop();
      expect(states.last.unreadCount, 1);
      expect(states.last.isMarking('n-1'), isFalse);
      expect(
        states.last.notifications
            .firstWhere((NotificationEntity n) => n.id == 'n-1')
            .isRead,
        isTrue,
      );

      bloc.add(const NotificationsMarkAllReadRequested());
      await _pumpEventLoop();
      // Duplicate mark-all-read and mark-read during mark-all-read must be ignored
      bloc.add(const NotificationsMarkAllReadRequested());
      bloc.add(const NotificationsMarkReadRequested(notificationId: 'n-2'));
      await _pumpEventLoop();
      expect(markAll.callCount, 1);
      expect(markOne.callCount, 1);
      expect(states.last.status, NotificationsStatus.markingAllRead);
      expect(states.last.isMarkingAllRead, isTrue);

      markAllCompleter.complete(const Right<Failure, int>(1));
      await _pumpEventLoop();
      expect(states.last.status, NotificationsStatus.loaded);
      expect(states.last.isMarkingAllRead, isFalse);
      expect(states.last.unreadCount, 0);

      await sub.cancel();
      await bloc.close();
    },
  );

  test(
    'session transitions isolate User A from User B and clear notifications on logout/expiry',
    () async {
      final userACompleter =
          Completer<Either<Failure, List<NotificationEntity>>>();
      final loadNotifs = _FakeLoadNotificationsUsecase(sessionBloc, ({
        required sessionUserId,
        required languageCode,
      }) {
        if (sessionUserId == 'user-a') {
          return userACompleter.future;
        }
        return Future<Either<Failure, List<NotificationEntity>>>.value(
          const Right<Failure, List<NotificationEntity>>(
            <NotificationEntity>[],
          ),
        );
      });
      final markOne = _FakeMarkNotificationReadUsecase(
        sessionBloc,
        ({required sessionUserId, required notificationId}) async =>
            const Right<Failure, Unit>(unit),
      );
      final markAll = _FakeMarkAllNotificationsReadUsecase(
        sessionBloc,
        ({required sessionUserId}) async => const Right<Failure, int>(0),
      );

      final bloc = NotificationsBloc(loadNotifs, markOne, markAll, sessionBloc);
      final states = <NotificationsState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const NotificationsStarted());
      await _pumpEventLoop();

      // Switch User A -> User B before User A's load completes
      currentSession = const SessionState.authenticated(
        userId: 'user-b',
        isPersistent: true,
      );
      sessionController.add(currentSession);
      await _pumpEventLoop();
      expect(states.last, const NotificationsState.initial());

      // Complete stale User A load -> must be discarded
      userACompleter.complete(
        Right<Failure, List<NotificationEntity>>(<NotificationEntity>[
          _notification(id: 'n-user-a'),
        ]),
      );
      await _pumpEventLoop();
      expect(states.last.notifications, isEmpty);

      // Logout -> unauthenticated
      currentSession = const SessionState.guest();
      sessionController.add(currentSession);
      await _pumpEventLoop();
      expect(states.last.status, NotificationsStatus.unauthenticated);
      expect(states.last.notifications, isEmpty);

      await sub.cancel();
      await bloc.close();
      expect(sessionController.hasListener, isFalse);
    },
  );

  test(
    'supports failure, retry to empty, unauthorized fail-closed, and reset',
    () async {
      var mode = 'fail';
      final loadNotifs = _FakeLoadNotificationsUsecase(sessionBloc, ({
        required sessionUserId,
        required languageCode,
      }) async {
        if (mode == 'fail') {
          return const Left<Failure, List<NotificationEntity>>(
            Failure(type: FailureType.database, code: 'notif_load_failed'),
          );
        }
        if (mode == 'unauthorized') {
          return const Left<Failure, List<NotificationEntity>>(
            Failure(type: FailureType.unauthorized, code: 'unauthorized'),
          );
        }
        return const Right<Failure, List<NotificationEntity>>(
          <NotificationEntity>[],
        );
      });
      final markOne = _FakeMarkNotificationReadUsecase(
        sessionBloc,
        ({required sessionUserId, required notificationId}) async =>
            const Right<Failure, Unit>(unit),
      );
      final markAll = _FakeMarkAllNotificationsReadUsecase(
        sessionBloc,
        ({required sessionUserId}) async => const Right<Failure, int>(0),
      );

      final bloc = NotificationsBloc(loadNotifs, markOne, markAll, sessionBloc);
      final states = <NotificationsState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const NotificationsStarted());
      await _pumpEventLoop();
      expect(states.last.status, NotificationsStatus.failure);
      expect(states.last.failureCode, 'notif_load_failed');

      mode = 'empty';
      bloc.add(const NotificationsRetryRequested());
      await _pumpEventLoop();
      expect(states.last.status, NotificationsStatus.empty);

      mode = 'unauthorized';
      bloc.add(const NotificationsRefreshRequested());
      await _pumpEventLoop();
      expect(states.last.status, NotificationsStatus.unauthenticated);

      bloc.add(const NotificationsReset());
      await _pumpEventLoop();
      expect(states.last, const NotificationsState.initial());

      await sub.cancel();
      await bloc.close();
    },
  );
}
