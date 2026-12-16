import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_decide_demo_operator_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_demo_operator_requests_usecase.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_bloc.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeLoadDemoOperatorRequestsUsecase
    implements ILoadDemoOperatorRequestsUsecase {
  _FakeLoadDemoOperatorRequestsUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, List<DemoOperatorFlexRequestEntity>>> Function({
    required String? sessionUserId,
    required String languageCode,
  })
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, List<DemoOperatorFlexRequestEntity>>> call({
    required String languageCode,
  }) {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(sessionUserId: userId, languageCode: languageCode);
  }
}

class _FakeDecideDemoOperatorRequestUsecase
    implements IDecideDemoOperatorRequestUsecase {
  _FakeDecideDemoOperatorRequestUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, DemoOperatorFlexDecisionEntity>> Function({
    required String? sessionUserId,
    required String requestId,
    required DemoOperatorFlexDecision decision,
    required String languageCode,
  })
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, DemoOperatorFlexDecisionEntity>> call({
    required String requestId,
    required DemoOperatorFlexDecision decision,
    required String languageCode,
  }) {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(
      sessionUserId: userId,
      requestId: requestId,
      decision: decision,
      languageCode: languageCode,
    );
  }
}

DemoOperatorFlexRequestEntity _pendingOpRequest({
  String requestId = 'req-op-1',
}) {
  return DemoOperatorFlexRequestEntity(
    requestId: requestId,
    originalTicketNumber: 'TKT-OP-1',
    senderDisplayName: 'Rahim Mia',
    receiverNameSnapshot: 'Karim Ahmed',
    receiverMobileSnapshot: '01722222222',
    operatorName: 'Green Line',
    busName: 'GL Coach',
    originName: 'Dhaka',
    destinationName: 'Rajshahi',
    seatNumber: 'A1',
    departureAt: DateTime.utc(2026, 12, 20, 10),
    cutoffDeadlineAt: DateTime.utc(2026, 12, 20, 8),
    originalTicketPriceMinor: 100000,
    status: TicketFlexStatus.pending,
    createdAt: DateTime.utc(2026, 12, 16, 8),
    updatedAt: DateTime.utc(2026, 12, 16, 8),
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

  test('guest session fails closed with unauthenticated', () async {
    currentSession = const SessionState.guest();
    final loadReq = _FakeLoadDemoOperatorRequestsUsecase(
      sessionBloc,
      ({required sessionUserId, required languageCode}) async =>
          const Right<Failure, List<DemoOperatorFlexRequestEntity>>(
            <DemoOperatorFlexRequestEntity>[],
          ),
    );
    final decideReq = _FakeDecideDemoOperatorRequestUsecase(
      sessionBloc,
      ({
        required sessionUserId,
        required requestId,
        required decision,
        required languageCode,
      }) async => Right<Failure, DemoOperatorFlexDecisionEntity>(
        DemoOperatorFlexDecisionEntity(
          requestId: requestId,
          status: TicketFlexStatus.approved,
          updatedAt: DateTime.utc(2026, 12, 16, 9),
        ),
      ),
    );

    final bloc = DemoOperatorFlexBloc(loadReq, decideReq, sessionBloc);
    final states = <DemoOperatorFlexState>[];
    final sub = bloc.stream.listen(states.add);

    bloc.add(const DemoOperatorFlexStarted());
    await _pumpEventLoop();

    expect(states.last.status, DemoOperatorFlexStatus.unauthenticated);
    expect(loadReq.callCount, 0);

    await sub.cancel();
    await bloc.close();
  });

  test(
    'guards simultaneous conflicting decisions and refreshes pending list',
    () async {
      final decideCompleter =
          Completer<Either<Failure, DemoOperatorFlexDecisionEntity>>();
      var pendingItems = <DemoOperatorFlexRequestEntity>[_pendingOpRequest()];

      final loadReq = _FakeLoadDemoOperatorRequestsUsecase(
        sessionBloc,
        ({required sessionUserId, required languageCode}) async =>
            Right<Failure, List<DemoOperatorFlexRequestEntity>>(pendingItems),
      );
      final decideReq = _FakeDecideDemoOperatorRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required decision,
          required languageCode,
        }) => decideCompleter.future,
      );

      final bloc = DemoOperatorFlexBloc(loadReq, decideReq, sessionBloc);
      final states = <DemoOperatorFlexState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const DemoOperatorFlexStarted());
      await _pumpEventLoop();
      expect(states.last.status, DemoOperatorFlexStatus.loaded);

      bloc.add(
        const DemoOperatorFlexDecisionSubmitted(
          requestId: 'req-op-1',
          decision: DemoOperatorFlexDecision.approve,
        ),
      );
      await _pumpEventLoop();
      // Simultaneous reject or duplicate approve on same requestId must be ignored
      bloc.add(
        const DemoOperatorFlexDecisionSubmitted(
          requestId: 'req-op-1',
          decision: DemoOperatorFlexDecision.reject,
        ),
      );
      bloc.add(
        const DemoOperatorFlexDecisionSubmitted(
          requestId: 'req-op-1',
          decision: DemoOperatorFlexDecision.approve,
        ),
      );
      await _pumpEventLoop();

      expect(decideReq.callCount, 1);
      expect(states.last.status, DemoOperatorFlexStatus.submittingDecision);
      expect(states.last.isDecidingRequest('req-op-1'), isTrue);

      pendingItems = const <DemoOperatorFlexRequestEntity>[];
      final outcome = DemoOperatorFlexDecisionEntity(
        requestId: 'req-op-1',
        status: TicketFlexStatus.approved,
        updatedAt: DateTime.utc(2026, 12, 16, 9),
      );
      decideCompleter.complete(
        Right<Failure, DemoOperatorFlexDecisionEntity>(outcome),
      );
      await _pumpEventLoop();

      expect(states.last.status, DemoOperatorFlexStatus.decisionSucceeded);
      expect(states.last.lastDecision, outcome);
      expect(states.last.requests, isEmpty);
      expect(states.last.isDecidingRequest('req-op-1'), isFalse);

      await sub.cancel();
      await bloc.close();
    },
  );

  test(
    'session switch clears pending items, blocks stale futures, and cancels subscription on close',
    () async {
      final userACompleter =
          Completer<Either<Failure, List<DemoOperatorFlexRequestEntity>>>();
      final loadReq = _FakeLoadDemoOperatorRequestsUsecase(sessionBloc, ({
        required sessionUserId,
        required languageCode,
      }) {
        if (sessionUserId == 'user-a') {
          return userACompleter.future;
        }
        return Future<
          Either<Failure, List<DemoOperatorFlexRequestEntity>>
        >.value(
          const Right<Failure, List<DemoOperatorFlexRequestEntity>>(
            <DemoOperatorFlexRequestEntity>[],
          ),
        );
      });
      final decideReq = _FakeDecideDemoOperatorRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required decision,
          required languageCode,
        }) async => Right<Failure, DemoOperatorFlexDecisionEntity>(
          DemoOperatorFlexDecisionEntity(
            requestId: requestId,
            status: TicketFlexStatus.rejected,
            updatedAt: DateTime.utc(2026, 12, 16, 9),
          ),
        ),
      );

      final bloc = DemoOperatorFlexBloc(loadReq, decideReq, sessionBloc);
      final states = <DemoOperatorFlexState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const DemoOperatorFlexStarted());
      await _pumpEventLoop();

      currentSession = const SessionState.authenticated(
        userId: 'user-b',
        isPersistent: true,
      );
      sessionController.add(currentSession);
      await _pumpEventLoop();
      expect(states.last, const DemoOperatorFlexState.initial());

      userACompleter.complete(
        Right<Failure, List<DemoOperatorFlexRequestEntity>>(
          <DemoOperatorFlexRequestEntity>[_pendingOpRequest()],
        ),
      );
      await _pumpEventLoop();
      expect(states.last.requests, isEmpty);

      await sub.cancel();
      await bloc.close();
      expect(sessionController.hasListener, isFalse);
    },
  );

  test(
    'supports reject outcome, empty state, retry after failure, and reset',
    () async {
      var failLoad = true;
      var pending = <DemoOperatorFlexRequestEntity>[_pendingOpRequest()];

      final loadReq = _FakeLoadDemoOperatorRequestsUsecase(sessionBloc, ({
        required sessionUserId,
        required languageCode,
      }) async {
        if (failLoad) {
          return const Left<Failure, List<DemoOperatorFlexRequestEntity>>(
            Failure(type: FailureType.database, code: 'load_failed'),
          );
        }
        return Right<Failure, List<DemoOperatorFlexRequestEntity>>(pending);
      });
      final decideReq = _FakeDecideDemoOperatorRequestUsecase(sessionBloc, ({
        required sessionUserId,
        required requestId,
        required decision,
        required languageCode,
      }) async {
        pending = const <DemoOperatorFlexRequestEntity>[];
        return Right<Failure, DemoOperatorFlexDecisionEntity>(
          DemoOperatorFlexDecisionEntity(
            requestId: requestId,
            status: TicketFlexStatus.rejected,
            updatedAt: DateTime.utc(2026, 12, 16, 9),
          ),
        );
      });

      final bloc = DemoOperatorFlexBloc(loadReq, decideReq, sessionBloc);
      final states = <DemoOperatorFlexState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const DemoOperatorFlexStarted());
      await _pumpEventLoop();
      expect(states.last.status, DemoOperatorFlexStatus.failure);

      failLoad = false;
      bloc.add(const DemoOperatorFlexRetryRequested());
      await _pumpEventLoop();
      expect(states.last.status, DemoOperatorFlexStatus.loaded);

      bloc.add(
        const DemoOperatorFlexDecisionSubmitted(
          requestId: 'req-op-1',
          decision: DemoOperatorFlexDecision.reject,
        ),
      );
      await _pumpEventLoop();
      expect(states.last.status, DemoOperatorFlexStatus.decisionSucceeded);
      expect(states.last.lastDecision?.status, TicketFlexStatus.rejected);
      expect(states.last.requests, isEmpty);

      bloc.add(const DemoOperatorFlexRefreshRequested());
      await _pumpEventLoop();
      expect(states.last.status, DemoOperatorFlexStatus.empty);

      bloc.add(const DemoOperatorFlexReset());
      await _pumpEventLoop();
      expect(states.last, const DemoOperatorFlexState.initial());

      await sub.cancel();
      await bloc.close();
    },
  );
}
