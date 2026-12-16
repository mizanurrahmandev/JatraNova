import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_accept_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_decline_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_receiver_ticket_flex_requests_usecase.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeLoadReceiverRequestsUsecase
    implements ILoadReceiverTicketFlexRequestsUsecase {
  _FakeLoadReceiverRequestsUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, List<ReceiverTicketFlexRequestEntity>>>
  Function({required String? sessionUserId, required String languageCode})
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, List<ReceiverTicketFlexRequestEntity>>> call({
    required String languageCode,
  }) {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(sessionUserId: userId, languageCode: languageCode);
  }
}

class _FakeAcceptRequestUsecase implements IAcceptTicketFlexRequestUsecase {
  _FakeAcceptRequestUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, ReceiverAcceptTicketFlexResultEntity>> Function({
    required String? sessionUserId,
    required String requestId,
    required String languageCode,
  })
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, ReceiverAcceptTicketFlexResultEntity>> call({
    required String requestId,
    required String languageCode,
  }) {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(
      sessionUserId: userId,
      requestId: requestId,
      languageCode: languageCode,
    );
  }
}

class _FakeDeclineRequestUsecase implements IDeclineTicketFlexRequestUsecase {
  _FakeDeclineRequestUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, ReceiverDeclineTicketFlexResultEntity>>
  Function({
    required String? sessionUserId,
    required String requestId,
    required String languageCode,
  })
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, ReceiverDeclineTicketFlexResultEntity>> call({
    required String requestId,
    required String languageCode,
  }) {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(
      sessionUserId: userId,
      requestId: requestId,
      languageCode: languageCode,
    );
  }
}

ReceiverTicketFlexRequestEntity _receiverRequest({
  String requestId = 'req-r-1',
  TicketFlexStatus status = TicketFlexStatus.approved,
  String? replacementTicketNumber,
}) {
  return ReceiverTicketFlexRequestEntity(
    requestId: requestId,
    senderDisplayName: 'Rahim Mia',
    status: status,
    createdAt: DateTime.utc(2026, 12, 16, 8),
    updatedAt: DateTime.utc(2026, 12, 16, 9),
    operatorName: 'Green Line',
    busName: 'GL Coach',
    originName: 'Dhaka',
    destinationName: 'Rajshahi',
    seatNumber: 'A1',
    departureAt: DateTime.utc(2026, 12, 20, 10),
    arrivalAt: DateTime.utc(2026, 12, 20, 16),
    originalTicketPriceMinor: 100000,
    revenueSplitPreview: const TicketFlexRevenueSplit(
      originalTicketPriceMinor: 100000,
      operatorShareMinor: 30000,
      exchangerShareMinor: 50000,
      platformShareMinor: 20000,
    ),
    replacementTicketNumber: replacementTicketNumber,
  );
}

ReceiverAcceptTicketFlexResultEntity _acceptResult({
  String requestId = 'req-r-1',
  String replacementTicketNumber = 'TKT-REP-1',
}) {
  return ReceiverAcceptTicketFlexResultEntity(
    requestId: requestId,
    replacementTicketNumber: replacementTicketNumber,
    bookingNumber: 'BK-1',
    operatorName: 'Green Line',
    busName: 'GL Coach',
    originName: 'Dhaka',
    destinationName: 'Rajshahi',
    seatNumber: 'A1',
    departureAt: DateTime.utc(2026, 12, 20, 10),
    arrivalAt: DateTime.utc(2026, 12, 20, 16),
    originalTicketPriceMinor: 100000,
    revenueSplit: const TicketFlexRevenueSplit(
      originalTicketPriceMinor: 100000,
      operatorShareMinor: 30000,
      exchangerShareMinor: 50000,
      platformShareMinor: 20000,
    ),
    completedAt: DateTime.utc(2026, 12, 16, 10),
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
      userId: 'user-b',
      isPersistent: true,
    );
    when(() => sessionBloc.state).thenAnswer((_) => currentSession);
    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);
  });

  tearDown(() async {
    await sessionController.close();
  });

  test(
    'guest session emits unauthenticated without invoking usecases',
    () async {
      currentSession = const SessionState.guest();
      final loadReq = _FakeLoadReceiverRequestsUsecase(
        sessionBloc,
        ({required sessionUserId, required languageCode}) async =>
            const Right<Failure, List<ReceiverTicketFlexRequestEntity>>(
              <ReceiverTicketFlexRequestEntity>[],
            ),
      );
      final acceptReq = _FakeAcceptRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, ReceiverAcceptTicketFlexResultEntity>(
          _acceptResult(),
        ),
      );
      final declineReq = _FakeDeclineRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, ReceiverDeclineTicketFlexResultEntity>(
          ReceiverDeclineTicketFlexResultEntity(
            requestId: requestId,
            status: TicketFlexStatus.rejected,
            updatedAt: DateTime.utc(2026, 12, 16, 10),
          ),
        ),
      );

      final bloc = TicketFlexReceiverBloc(
        loadReq,
        acceptReq,
        declineReq,
        sessionBloc,
      );
      final states = <TicketFlexReceiverState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const TicketFlexReceiverStarted());
      await _pumpEventLoop();

      expect(states.last.status, TicketFlexReceiverStatus.unauthenticated);
      expect(loadReq.callCount, 0);

      await sub.cancel();
      await bloc.close();
    },
  );

  test(
    'accept exposes receiver replacementTicketNumber and guards concurrent accept/decline',
    () async {
      final acceptCompleter =
          Completer<Either<Failure, ReceiverAcceptTicketFlexResultEntity>>();
      var listItems = <ReceiverTicketFlexRequestEntity>[_receiverRequest()];

      final loadReq = _FakeLoadReceiverRequestsUsecase(
        sessionBloc,
        ({required sessionUserId, required languageCode}) async =>
            Right<Failure, List<ReceiverTicketFlexRequestEntity>>(listItems),
      );
      final acceptReq = _FakeAcceptRequestUsecase(
        sessionBloc,
        ({required sessionUserId, required requestId, required languageCode}) =>
            acceptCompleter.future,
      );
      final declineReq = _FakeDeclineRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, ReceiverDeclineTicketFlexResultEntity>(
          ReceiverDeclineTicketFlexResultEntity(
            requestId: requestId,
            status: TicketFlexStatus.rejected,
            updatedAt: DateTime.utc(2026, 12, 16, 10),
          ),
        ),
      );

      final bloc = TicketFlexReceiverBloc(
        loadReq,
        acceptReq,
        declineReq,
        sessionBloc,
      );
      final states = <TicketFlexReceiverState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const TicketFlexReceiverStarted());
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexReceiverStatus.loaded);

      bloc.add(const TicketFlexReceiverAcceptSubmitted(requestId: 'req-r-1'));
      await _pumpEventLoop();
      // Concurrent duplicate accept or conflicting decline must be ignored
      bloc.add(const TicketFlexReceiverAcceptSubmitted(requestId: 'req-r-1'));
      bloc.add(const TicketFlexReceiverDeclineSubmitted(requestId: 'req-r-1'));
      await _pumpEventLoop();

      expect(acceptReq.callCount, 1);
      expect(declineReq.callCount, 0);
      expect(states.last.status, TicketFlexReceiverStatus.submittingAccept);
      expect(states.last.isMutatingRequest('req-r-1'), isTrue);

      listItems = <ReceiverTicketFlexRequestEntity>[
        _receiverRequest(
          status: TicketFlexStatus.completed,
          replacementTicketNumber: 'TKT-REP-1',
        ),
      ];
      acceptCompleter.complete(
        Right<Failure, ReceiverAcceptTicketFlexResultEntity>(_acceptResult()),
      );
      await _pumpEventLoop();

      expect(states.last.status, TicketFlexReceiverStatus.acceptSucceeded);
      expect(states.last.acceptResult?.replacementTicketNumber, 'TKT-REP-1');
      expect(states.last.requests.first.status, TicketFlexStatus.completed);
      expect(states.last.isMutatingRequest('req-r-1'), isFalse);

      await sub.cancel();
      await bloc.close();
    },
  );

  test('decline updates and refreshes incoming list cleanly', () async {
    var listItems = <ReceiverTicketFlexRequestEntity>[_receiverRequest()];
    final loadReq = _FakeLoadReceiverRequestsUsecase(
      sessionBloc,
      ({required sessionUserId, required languageCode}) async =>
          Right<Failure, List<ReceiverTicketFlexRequestEntity>>(listItems),
    );
    final acceptReq = _FakeAcceptRequestUsecase(
      sessionBloc,
      ({
        required sessionUserId,
        required requestId,
        required languageCode,
      }) async =>
          Right<Failure, ReceiverAcceptTicketFlexResultEntity>(_acceptResult()),
    );
    final declineReq = _FakeDeclineRequestUsecase(sessionBloc, ({
      required sessionUserId,
      required requestId,
      required languageCode,
    }) async {
      listItems = <ReceiverTicketFlexRequestEntity>[
        _receiverRequest(status: TicketFlexStatus.rejected),
      ];
      return Right<Failure, ReceiverDeclineTicketFlexResultEntity>(
        ReceiverDeclineTicketFlexResultEntity(
          requestId: requestId,
          status: TicketFlexStatus.rejected,
          updatedAt: DateTime.utc(2026, 12, 16, 10),
        ),
      );
    });

    final bloc = TicketFlexReceiverBloc(
      loadReq,
      acceptReq,
      declineReq,
      sessionBloc,
    );
    final states = <TicketFlexReceiverState>[];
    final sub = bloc.stream.listen(states.add);

    bloc.add(const TicketFlexReceiverStarted());
    await _pumpEventLoop();

    bloc.add(const TicketFlexReceiverDeclineSubmitted(requestId: 'req-r-1'));
    await _pumpEventLoop();

    expect(states.last.status, TicketFlexReceiverStatus.declineSucceeded);
    expect(states.last.declineResult?.status, TicketFlexStatus.rejected);
    expect(states.last.acceptResult, isNull);
    expect(states.last.requests.first.status, TicketFlexStatus.rejected);

    await sub.cancel();
    await bloc.close();
  });

  test(
    'session switch User B -> User A drops stale User B data and cancels subscription on close',
    () async {
      final userBCompleter =
          Completer<Either<Failure, List<ReceiverTicketFlexRequestEntity>>>();
      final loadReq = _FakeLoadReceiverRequestsUsecase(sessionBloc, ({
        required sessionUserId,
        required languageCode,
      }) {
        if (sessionUserId == 'user-b') {
          return userBCompleter.future;
        }
        return Future<
          Either<Failure, List<ReceiverTicketFlexRequestEntity>>
        >.value(
          const Right<Failure, List<ReceiverTicketFlexRequestEntity>>(
            <ReceiverTicketFlexRequestEntity>[],
          ),
        );
      });
      final acceptReq = _FakeAcceptRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, ReceiverAcceptTicketFlexResultEntity>(
          _acceptResult(),
        ),
      );
      final declineReq = _FakeDeclineRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, ReceiverDeclineTicketFlexResultEntity>(
          ReceiverDeclineTicketFlexResultEntity(
            requestId: requestId,
            status: TicketFlexStatus.rejected,
            updatedAt: DateTime.utc(2026, 12, 16, 10),
          ),
        ),
      );

      final bloc = TicketFlexReceiverBloc(
        loadReq,
        acceptReq,
        declineReq,
        sessionBloc,
      );
      final states = <TicketFlexReceiverState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const TicketFlexReceiverStarted());
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexReceiverStatus.loading);

      currentSession = const SessionState.authenticated(
        userId: 'user-a',
        isPersistent: true,
      );
      sessionController.add(currentSession);
      await _pumpEventLoop();
      expect(states.last, const TicketFlexReceiverState.initial());

      userBCompleter.complete(
        Right<Failure, List<ReceiverTicketFlexRequestEntity>>(
          <ReceiverTicketFlexRequestEntity>[_receiverRequest()],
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
    'supports empty, failure, retry recovery, and unauthorized fail-closed',
    () async {
      var mode = 'fail';
      final loadReq = _FakeLoadReceiverRequestsUsecase(sessionBloc, ({
        required sessionUserId,
        required languageCode,
      }) async {
        if (mode == 'fail') {
          return const Left<Failure, List<ReceiverTicketFlexRequestEntity>>(
            Failure(type: FailureType.database, code: 'db_error'),
          );
        }
        if (mode == 'unauthorized') {
          return const Left<Failure, List<ReceiverTicketFlexRequestEntity>>(
            Failure(type: FailureType.unauthorized, code: 'unauthorized'),
          );
        }
        return const Right<Failure, List<ReceiverTicketFlexRequestEntity>>(
          <ReceiverTicketFlexRequestEntity>[],
        );
      });
      final acceptReq = _FakeAcceptRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, ReceiverAcceptTicketFlexResultEntity>(
          _acceptResult(),
        ),
      );
      final declineReq = _FakeDeclineRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, ReceiverDeclineTicketFlexResultEntity>(
          ReceiverDeclineTicketFlexResultEntity(
            requestId: requestId,
            status: TicketFlexStatus.rejected,
            updatedAt: DateTime.utc(2026, 12, 16, 10),
          ),
        ),
      );

      final bloc = TicketFlexReceiverBloc(
        loadReq,
        acceptReq,
        declineReq,
        sessionBloc,
      );
      final states = <TicketFlexReceiverState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const TicketFlexReceiverStarted());
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexReceiverStatus.failure);
      expect(states.last.failureCode, 'db_error');

      mode = 'empty';
      bloc.add(const TicketFlexReceiverRetryRequested());
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexReceiverStatus.empty);

      mode = 'unauthorized';
      bloc.add(const TicketFlexReceiverRefreshRequested());
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexReceiverStatus.unauthenticated);

      await sub.cancel();
      await bloc.close();
    },
  );
}
