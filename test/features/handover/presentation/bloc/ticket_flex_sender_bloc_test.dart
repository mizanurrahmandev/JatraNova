import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/domain/services/ticket_flex_eligibility_validator.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_cancel_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_create_ticket_flex_request_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_sender_ticket_flex_requests_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_ticket_flex_eligibility_usecase.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeLoadEligibilityUsecase implements ILoadTicketFlexEligibilityUsecase {
  _FakeLoadEligibilityUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, TicketFlexEligibilityEntity>> Function({
    required String? sessionUserId,
    required String ticketNumber,
    required String languageCode,
  })
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, TicketFlexEligibilityEntity>> call({
    required String ticketNumber,
    required String languageCode,
  }) {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(
      sessionUserId: userId,
      ticketNumber: ticketNumber,
      languageCode: languageCode,
    );
  }
}

class _FakeCreateRequestUsecase implements ICreateTicketFlexRequestUsecase {
  _FakeCreateRequestUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, SenderTicketFlexRequestEntity>> Function({
    required String? sessionUserId,
    required String ticketNumber,
    required String receiverFullName,
    required String receiverMobile,
    required String? optionalMessage,
    required String languageCode,
  })
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, SenderTicketFlexRequestEntity>> call({
    required String ticketNumber,
    required String receiverFullName,
    required String receiverMobile,
    String? optionalMessage,
    required String languageCode,
  }) {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(
      sessionUserId: userId,
      ticketNumber: ticketNumber,
      receiverFullName: receiverFullName,
      receiverMobile: receiverMobile,
      optionalMessage: optionalMessage,
      languageCode: languageCode,
    );
  }
}

class _FakeCancelRequestUsecase implements ICancelTicketFlexRequestUsecase {
  _FakeCancelRequestUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, SenderTicketFlexRequestEntity>> Function({
    required String? sessionUserId,
    required String requestId,
    required String languageCode,
  })
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, SenderTicketFlexRequestEntity>> call({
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

class _FakeLoadSenderRequestsUsecase
    implements ILoadSenderTicketFlexRequestsUsecase {
  _FakeLoadSenderRequestsUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, List<SenderTicketFlexRequestEntity>>> Function({
    required String? sessionUserId,
    required String languageCode,
  })
  handler;

  int callCount = 0;

  @override
  Future<Either<Failure, List<SenderTicketFlexRequestEntity>>> call({
    required String languageCode,
  }) {
    callCount++;
    final s = _sessionBloc.state;
    final userId = s.isAuthenticated ? s.userId?.trim() : null;
    return handler(sessionUserId: userId, languageCode: languageCode);
  }
}

TicketFlexEligibilityEntity _eligibility({
  String ticketNumber = 'TKT-S-1',
  bool isEligible = true,
  TicketFlexIneligibilityReason? reason,
  TicketFlexStatus? activeStatus,
}) {
  return TicketFlexEligibilityEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'BK-S-1',
    bookingType: BookingType.direct,
    ticketStatus: TicketStatus.issued,
    bookingStatus: BookingStatus.confirmed,
    isEligible: isEligible,
    originalTicketPriceMinor: 100000,
    operatorName: 'Green Line',
    busName: 'GL Coach',
    originName: 'Dhaka',
    destinationName: 'Rajshahi',
    seatNumber: 'A1',
    departureAt: DateTime.utc(2026, 12, 20, 10),
    exchangeCutoffMinutes: 120,
    cutoffDeadlineAt: DateTime.utc(2026, 12, 20, 8),
    revenueSplitPreview: isEligible
        ? const TicketFlexRevenueSplit(
            originalTicketPriceMinor: 100000,
            operatorShareMinor: 30000,
            exchangerShareMinor: 50000,
            platformShareMinor: 20000,
          )
        : null,
    ineligibilityReason: reason,
    activeRequestStatus: activeStatus,
  );
}

SenderTicketFlexRequestEntity _senderRequest({
  String requestId = 'req-1',
  String ticketNumber = 'TKT-S-1',
  TicketFlexStatus status = TicketFlexStatus.pending,
}) {
  return SenderTicketFlexRequestEntity(
    requestId: requestId,
    originalTicketNumber: ticketNumber,
    bookingNumber: 'BK-S-1',
    receiverNameSnapshot: 'Karim Ahmed',
    receiverMobileSnapshot: '01722222222',
    status: status,
    createdAt: DateTime.utc(2026, 12, 16, 9),
    updatedAt: DateTime.utc(2026, 12, 16, 9),
    operatorName: 'Green Line',
    busName: 'GL Coach',
    originName: 'Dhaka',
    destinationName: 'Rajshahi',
    seatNumber: 'A1',
    departureAt: DateTime.utc(2026, 12, 20, 10),
    originalTicketPriceMinor: 100000,
    completedSplit: status == TicketFlexStatus.completed
        ? const TicketFlexRevenueSplit(
            originalTicketPriceMinor: 100000,
            operatorShareMinor: 30000,
            exchangerShareMinor: 50000,
            platformShareMinor: 20000,
          )
        : null,
    completedAt: status == TicketFlexStatus.completed
        ? DateTime.utc(2026, 12, 16, 12)
        : null,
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

  test(
    'fails closed with unauthenticated for guest or blank session',
    () async {
      currentSession = const SessionState.guest();
      final loadElig = _FakeLoadEligibilityUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required languageCode,
        }) async => Right<Failure, TicketFlexEligibilityEntity>(_eligibility()),
      );
      final loadReqs = _FakeLoadSenderRequestsUsecase(
        sessionBloc,
        ({required sessionUserId, required languageCode}) async =>
            const Right<Failure, List<SenderTicketFlexRequestEntity>>(
              <SenderTicketFlexRequestEntity>[],
            ),
      );
      final createReq = _FakeCreateRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required receiverFullName,
          required receiverMobile,
          required optionalMessage,
          required languageCode,
        }) async =>
            Right<Failure, SenderTicketFlexRequestEntity>(_senderRequest()),
      );
      final cancelReq = _FakeCancelRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, SenderTicketFlexRequestEntity>(
          _senderRequest(status: TicketFlexStatus.cancelled),
        ),
      );

      final bloc = TicketFlexSenderBloc(
        loadElig,
        createReq,
        cancelReq,
        loadReqs,
        sessionBloc,
      );
      final states = <TicketFlexSenderState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const TicketFlexSenderStarted(ticketNumber: 'TKT-S-1'));
      await _pumpEventLoop();

      expect(states.last.status, TicketFlexSenderStatus.unauthenticated);
      expect(loadElig.callCount, 0);
      expect(loadReqs.callCount, 0);

      await sub.cancel();
      await bloc.close();
    },
  );

  test(
    'create submits once while busy and refreshes eligibility & outgoing list',
    () async {
      final createCompleter =
          Completer<Either<Failure, SenderTicketFlexRequestEntity>>();
      var listItems = <SenderTicketFlexRequestEntity>[];
      var elig = _eligibility();

      final loadElig = _FakeLoadEligibilityUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required languageCode,
        }) async => Right<Failure, TicketFlexEligibilityEntity>(elig),
      );
      final loadReqs = _FakeLoadSenderRequestsUsecase(
        sessionBloc,
        ({required sessionUserId, required languageCode}) async =>
            Right<Failure, List<SenderTicketFlexRequestEntity>>(listItems),
      );
      final createReq = _FakeCreateRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required receiverFullName,
          required receiverMobile,
          required optionalMessage,
          required languageCode,
        }) => createCompleter.future,
      );
      final cancelReq = _FakeCancelRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, SenderTicketFlexRequestEntity>(
          _senderRequest(status: TicketFlexStatus.cancelled),
        ),
      );

      final bloc = TicketFlexSenderBloc(
        loadElig,
        createReq,
        cancelReq,
        loadReqs,
        sessionBloc,
      );
      final states = <TicketFlexSenderState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const TicketFlexSenderStarted(ticketNumber: 'TKT-S-1'));
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexSenderStatus.loaded);

      bloc.add(
        const TicketFlexSenderCreateSubmitted(
          ticketNumber: 'TKT-S-1',
          receiverFullName: 'Karim Ahmed',
          receiverMobile: '01722222222',
        ),
      );
      await _pumpEventLoop();
      // Duplicate concurrent create must be ignored
      bloc.add(
        const TicketFlexSenderCreateSubmitted(
          ticketNumber: 'TKT-S-1',
          receiverFullName: 'Karim Ahmed',
          receiverMobile: '01722222222',
        ),
      );
      await _pumpEventLoop();

      expect(createReq.callCount, 1);
      expect(states.last.status, TicketFlexSenderStatus.submittingCreate);
      expect(states.last.isCreating, isTrue);

      final created = _senderRequest(status: TicketFlexStatus.pending);
      listItems = <SenderTicketFlexRequestEntity>[created];
      elig = _eligibility(
        isEligible: false,
        reason: TicketFlexIneligibilityReason.activeRequestAlreadyExists,
        activeStatus: TicketFlexStatus.pending,
      );
      createCompleter.complete(
        Right<Failure, SenderTicketFlexRequestEntity>(created),
      );
      await _pumpEventLoop();

      expect(states.last.status, TicketFlexSenderStatus.createSucceeded);
      expect(states.last.isCreating, isFalse);
      expect(states.last.lastUpdatedRequest, created);
      expect(states.last.requests, <SenderTicketFlexRequestEntity>[created]);
      expect(states.last.eligibility?.isEligible, isFalse);
      expect(
        states.last.eligibility?.activeRequestStatus,
        TicketFlexStatus.pending,
      );

      await sub.cancel();
      await bloc.close();
    },
  );

  test(
    'cancel guards duplicate requestId and refreshes authoritative state',
    () async {
      final cancelCompleter =
          Completer<Either<Failure, SenderTicketFlexRequestEntity>>();
      var listItems = <SenderTicketFlexRequestEntity>[
        _senderRequest(status: TicketFlexStatus.pending),
      ];

      final loadElig = _FakeLoadEligibilityUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required languageCode,
        }) async => Right<Failure, TicketFlexEligibilityEntity>(_eligibility()),
      );
      final loadReqs = _FakeLoadSenderRequestsUsecase(
        sessionBloc,
        ({required sessionUserId, required languageCode}) async =>
            Right<Failure, List<SenderTicketFlexRequestEntity>>(listItems),
      );
      final createReq = _FakeCreateRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required receiverFullName,
          required receiverMobile,
          required optionalMessage,
          required languageCode,
        }) async =>
            Right<Failure, SenderTicketFlexRequestEntity>(_senderRequest()),
      );
      final cancelReq = _FakeCancelRequestUsecase(
        sessionBloc,
        ({required sessionUserId, required requestId, required languageCode}) =>
            cancelCompleter.future,
      );

      final bloc = TicketFlexSenderBloc(
        loadElig,
        createReq,
        cancelReq,
        loadReqs,
        sessionBloc,
      );
      final states = <TicketFlexSenderState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const TicketFlexSenderStarted(ticketNumber: 'TKT-S-1'));
      await _pumpEventLoop();

      bloc.add(const TicketFlexSenderCancelSubmitted(requestId: 'req-1'));
      await _pumpEventLoop();
      bloc.add(const TicketFlexSenderCancelSubmitted(requestId: 'req-1'));
      await _pumpEventLoop();

      expect(cancelReq.callCount, 1);
      expect(states.last.status, TicketFlexSenderStatus.submittingCancel);
      expect(states.last.isCancelling('req-1'), isTrue);

      final cancelled = _senderRequest(status: TicketFlexStatus.cancelled);
      listItems = <SenderTicketFlexRequestEntity>[cancelled];
      cancelCompleter.complete(
        Right<Failure, SenderTicketFlexRequestEntity>(cancelled),
      );
      await _pumpEventLoop();

      expect(states.last.status, TicketFlexSenderStatus.cancelSucceeded);
      expect(states.last.isCancelling('req-1'), isFalse);
      expect(states.last.requests.first.status, TicketFlexStatus.cancelled);

      await sub.cancel();
      await bloc.close();
    },
  );

  test(
    'session transitions User A -> User B -> Guest discard stale User A futures and clear state',
    () async {
      final userAReqCompleter =
          Completer<Either<Failure, List<SenderTicketFlexRequestEntity>>>();

      final loadElig = _FakeLoadEligibilityUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required languageCode,
        }) async => Right<Failure, TicketFlexEligibilityEntity>(_eligibility()),
      );
      final loadReqs = _FakeLoadSenderRequestsUsecase(sessionBloc, ({
        required sessionUserId,
        required languageCode,
      }) {
        if (sessionUserId == 'user-a') {
          return userAReqCompleter.future;
        }
        return Future<
          Either<Failure, List<SenderTicketFlexRequestEntity>>
        >.value(
          const Right<Failure, List<SenderTicketFlexRequestEntity>>(
            <SenderTicketFlexRequestEntity>[],
          ),
        );
      });
      final createReq = _FakeCreateRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required receiverFullName,
          required receiverMobile,
          required optionalMessage,
          required languageCode,
        }) async =>
            Right<Failure, SenderTicketFlexRequestEntity>(_senderRequest()),
      );
      final cancelReq = _FakeCancelRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, SenderTicketFlexRequestEntity>(
          _senderRequest(status: TicketFlexStatus.cancelled),
        ),
      );

      final bloc = TicketFlexSenderBloc(
        loadElig,
        createReq,
        cancelReq,
        loadReqs,
        sessionBloc,
      );
      final states = <TicketFlexSenderState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(const TicketFlexSenderRequestsRequested());
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexSenderStatus.loading);

      // Switch User A -> User B before User A's future resolves
      currentSession = const SessionState.authenticated(
        userId: 'user-b',
        isPersistent: true,
      );
      sessionController.add(currentSession);
      await _pumpEventLoop();
      expect(states.last, const TicketFlexSenderState.initial());

      // Resolve stale User A response
      userAReqCompleter.complete(
        Right<Failure, List<SenderTicketFlexRequestEntity>>(
          <SenderTicketFlexRequestEntity>[_senderRequest()],
        ),
      );
      await _pumpEventLoop();

      // User A's stale response must NOT appear in state
      expect(states.last.requests, isEmpty);
      expect(states.last.status, TicketFlexSenderStatus.initial);

      // Load User B -> Empty, then logout / expire -> unauthenticated
      bloc.add(const TicketFlexSenderRequestsRequested());
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexSenderStatus.empty);

      currentSession = const SessionState.guest(showSessionExpiredNotice: true);
      sessionController.add(currentSession);
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexSenderStatus.unauthenticated);
      expect(states.last.requests, isEmpty);

      await sub.cancel();
      await bloc.close();
      expect(sessionController.hasListener, isFalse);
    },
  );

  test(
    'handles failure, unauthorized transition, and explicit reset cleanly',
    () async {
      var shouldReturnUnauthorized = false;
      final loadElig = _FakeLoadEligibilityUsecase(sessionBloc, ({
        required sessionUserId,
        required ticketNumber,
        required languageCode,
      }) async {
        if (shouldReturnUnauthorized) {
          return const Left<Failure, TicketFlexEligibilityEntity>(
            Failure(type: FailureType.unauthorized, code: 'unauthorized'),
          );
        }
        return const Left<Failure, TicketFlexEligibilityEntity>(
          Failure(type: FailureType.notFound, code: 'ticket_not_found'),
        );
      });
      final loadReqs = _FakeLoadSenderRequestsUsecase(
        sessionBloc,
        ({required sessionUserId, required languageCode}) async =>
            const Right<Failure, List<SenderTicketFlexRequestEntity>>(
              <SenderTicketFlexRequestEntity>[],
            ),
      );
      final createReq = _FakeCreateRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required receiverFullName,
          required receiverMobile,
          required optionalMessage,
          required languageCode,
        }) async =>
            Right<Failure, SenderTicketFlexRequestEntity>(_senderRequest()),
      );
      final cancelReq = _FakeCancelRequestUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required requestId,
          required languageCode,
        }) async => Right<Failure, SenderTicketFlexRequestEntity>(
          _senderRequest(status: TicketFlexStatus.cancelled),
        ),
      );

      final bloc = TicketFlexSenderBloc(
        loadElig,
        createReq,
        cancelReq,
        loadReqs,
        sessionBloc,
      );
      final states = <TicketFlexSenderState>[];
      final sub = bloc.stream.listen(states.add);

      bloc.add(
        const TicketFlexSenderEligibilityRequested(ticketNumber: 'TKT-MISS'),
      );
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexSenderStatus.failure);
      expect(states.last.failureType, FailureType.notFound);
      expect(states.last.failureCode, 'ticket_not_found');

      shouldReturnUnauthorized = true;
      bloc.add(
        const TicketFlexSenderEligibilityRequested(ticketNumber: 'TKT-MISS'),
      );
      await _pumpEventLoop();
      expect(states.last.status, TicketFlexSenderStatus.unauthenticated);

      bloc.add(const TicketFlexSenderReset());
      await _pumpEventLoop();
      expect(states.last, const TicketFlexSenderState.initial());

      await sub.cancel();
      await bloc.close();
    },
  );
}
