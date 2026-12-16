import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_cancel_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_cancellation_preview_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeLoadCancellationPreviewUsecase
    implements ILoadCancellationPreviewUsecase {
  _FakeLoadCancellationPreviewUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, CancellationPreviewEntity>> Function({
    required String? sessionUserId,
    required String ticketNumber,
  })
  handler;

  final List<({String? sessionUserId, String ticketNumber})> calls =
      <({String? sessionUserId, String ticketNumber})>[];

  @override
  Future<Either<Failure, CancellationPreviewEntity>> call({
    required String ticketNumber,
  }) {
    final session = _sessionBloc.state;
    final userId = session.isAuthenticated ? session.userId?.trim() : null;
    calls.add((sessionUserId: userId, ticketNumber: ticketNumber));
    return handler(sessionUserId: userId, ticketNumber: ticketNumber);
  }
}

class _FakeCancelTicketUsecase implements ICancelTicketUsecase {
  _FakeCancelTicketUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, CancelTicketResultEntity>> Function({
    required String? sessionUserId,
    required String ticketNumber,
    required String? reason,
    required String languageCode,
  })
  handler;

  final List<
    ({
      String? sessionUserId,
      String ticketNumber,
      String? reason,
      String languageCode,
    })
  >
  calls =
      <
        ({
          String? sessionUserId,
          String ticketNumber,
          String? reason,
          String languageCode,
        })
      >[];

  @override
  Future<Either<Failure, CancelTicketResultEntity>> call({
    required String ticketNumber,
    String? reason,
    required String languageCode,
  }) {
    final session = _sessionBloc.state;
    final userId = session.isAuthenticated ? session.userId?.trim() : null;
    calls.add((
      sessionUserId: userId,
      ticketNumber: ticketNumber,
      reason: reason,
      languageCode: languageCode,
    ));
    return handler(
      sessionUserId: userId,
      ticketNumber: ticketNumber,
      reason: reason,
      languageCode: languageCode,
    );
  }
}

CancellationPreviewEntity _makePreview({
  required String ticketNumber,
  bool isEligible = true,
  CancellationIneligibilityReason? reason,
}) {
  final now = DateTime.utc(2026, 12, 20, 8, 0);
  return CancellationPreviewEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'BKG-$ticketNumber',
    bookingType: BookingType.direct,
    ticketStatus: TicketStatus.issued,
    bookingStatus: BookingStatus.confirmed,
    originalTicketPriceMinor: 100000,
    leg1DepartureAt: now.add(const Duration(hours: 30)),
    evaluatedAt: now,
    isEligible: isEligible,
    ineligibilityReason: reason,
    policyConfig: const TicketCancellationPolicyConfig(),
    affectedLegCount: 1,
    refundPercentage: isEligible ? 100 : null,
    estimatedRefundAmountMinor: isEligible ? 100000 : null,
    initialRefundStatus: isEligible
        ? TicketRefundStatus.refundPendingDemo
        : null,
  );
}

CancelTicketResultEntity _makeCancelResult({required String ticketNumber}) {
  return CancelTicketResultEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'BKG-$ticketNumber',
    ticketStatus: TicketStatus.cancelled,
    bookingStatus: BookingStatus.cancelled,
    bookingPaymentStatus: BookingPaymentStatus.paid,
    refundPercentage: 100,
    refundAmountMinor: 100000,
    refundStatus: TicketRefundStatus.refundPendingDemo,
    cancelledAt: DateTime.utc(2026, 12, 20, 8, 5),
    cancelledLegCount: 1,
    reason: 'Personal plan changed',
  );
}

void main() {
  late _MockSessionBloc sessionBloc;
  late StreamController<SessionState> sessionController;
  late SessionState currentSession;

  setUp(() {
    sessionBloc = _MockSessionBloc();
    sessionController = StreamController<SessionState>.broadcast();
    currentSession = const SessionState.authenticated(
      userId: 'user_a',
      isPersistent: false,
    );
    when(() => sessionBloc.state).thenAnswer((_) => currentSession);
    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);
  });

  tearDown(() async {
    await sessionController.close();
  });

  void emitSession(SessionState next) {
    currentSession = next;
    sessionController.add(next);
  }

  group('TicketCancellationBloc', () {
    test('initial state is initial with null preview and result', () async {
      final previewUc = _FakeLoadCancellationPreviewUsecase(
        sessionBloc,
        ({required sessionUserId, required ticketNumber}) async =>
            Right<Failure, CancellationPreviewEntity>(
              _makePreview(ticketNumber: ticketNumber),
            ),
      );
      final cancelUc = _FakeCancelTicketUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required reason,
          required languageCode,
        }) async => Right<Failure, CancelTicketResultEntity>(
          _makeCancelResult(ticketNumber: ticketNumber),
        ),
      );
      final bloc = TicketCancellationBloc(previewUc, cancelUc, sessionBloc);

      expect(bloc.state, const TicketCancellationState.initial());
      await bloc.close();
    });

    test('loads cancellation preview successfully for authenticated owner', () async {
      final previewUc = _FakeLoadCancellationPreviewUsecase(
        sessionBloc,
        ({required sessionUserId, required ticketNumber}) async =>
            Right<Failure, CancellationPreviewEntity>(
              _makePreview(ticketNumber: ticketNumber),
            ),
      );
      final cancelUc = _FakeCancelTicketUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required reason,
          required languageCode,
        }) async => Right<Failure, CancelTicketResultEntity>(
          _makeCancelResult(ticketNumber: ticketNumber),
        ),
      );
      final bloc = TicketCancellationBloc(previewUc, cancelUc, sessionBloc);
      final emitted = <TicketCancellationState>[];
      final sub = bloc.stream.listen(emitted.add);

      bloc.add(const TicketCancellationStarted(ticketNumber: ' TKT-101 '));
      await Future<void>.delayed(Duration.zero);

      expect(
        emitted.map((s) => s.status),
        [
          TicketCancellationStatus.loadingPreview,
          TicketCancellationStatus.previewLoaded,
        ],
      );
      expect(bloc.state.preview?.ticketNumber, 'TKT-101');
      expect(bloc.state.canSubmit, isTrue);
      expect(previewUc.calls.single.ticketNumber, 'TKT-101');

      await sub.cancel();
      await bloc.close();
    });

    test('emits retryable failure on preview database error', () async {
      final previewUc = _FakeLoadCancellationPreviewUsecase(
        sessionBloc,
        ({required sessionUserId, required ticketNumber}) async =>
            const Left<Failure, CancellationPreviewEntity>(
              Failure(type: FailureType.database, code: 'database_error'),
            ),
      );
      final cancelUc = _FakeCancelTicketUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required reason,
          required languageCode,
        }) async => Right<Failure, CancelTicketResultEntity>(
          _makeCancelResult(ticketNumber: ticketNumber),
        ),
      );
      final bloc = TicketCancellationBloc(previewUc, cancelUc, sessionBloc);

      bloc.add(const TicketCancellationStarted(ticketNumber: 'TKT-101'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, TicketCancellationStatus.failure);
      expect(bloc.state.failureType, FailureType.database);
      expect(bloc.state.canRetry, isTrue);
      await bloc.close();
    });

    test('cancellation submission succeeds and clears preview in final success state', () async {
      final previewUc = _FakeLoadCancellationPreviewUsecase(
        sessionBloc,
        ({required sessionUserId, required ticketNumber}) async =>
            Right<Failure, CancellationPreviewEntity>(
              _makePreview(ticketNumber: ticketNumber),
            ),
      );
      final cancelUc = _FakeCancelTicketUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required reason,
          required languageCode,
        }) async => Right<Failure, CancelTicketResultEntity>(
          _makeCancelResult(ticketNumber: ticketNumber),
        ),
      );
      final bloc = TicketCancellationBloc(previewUc, cancelUc, sessionBloc);
      bloc.add(const TicketCancellationStarted(ticketNumber: 'TKT-200'));
      await Future<void>.delayed(Duration.zero);

      final emitted = <TicketCancellationState>[];
      final sub = bloc.stream.listen(emitted.add);

      bloc.add(
        const TicketCancellationSubmitted(
          reason: 'Personal plan changed',
          languageCode: 'en',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        emitted.map((s) => s.status),
        [TicketCancellationStatus.submitting, TicketCancellationStatus.success],
      );
      expect(bloc.state.result?.ticketNumber, 'TKT-200');
      expect(bloc.state.preview, isNull);
      expect(bloc.state.canSubmit, isFalse);

      await sub.cancel();
      await bloc.close();
    });

    test('duplicate submission while in flight is ignored and preview does not bypass final usecase check', () async {
      final cancelCompleter =
          Completer<Either<Failure, CancelTicketResultEntity>>();
      final previewUc = _FakeLoadCancellationPreviewUsecase(
        sessionBloc,
        ({required sessionUserId, required ticketNumber}) async =>
            Right<Failure, CancellationPreviewEntity>(
              _makePreview(ticketNumber: ticketNumber),
            ),
      );
      final cancelUc = _FakeCancelTicketUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required reason,
          required languageCode,
        }) => cancelCompleter.future,
      );
      final bloc = TicketCancellationBloc(previewUc, cancelUc, sessionBloc);
      bloc.add(const TicketCancellationStarted(ticketNumber: 'TKT-300'));
      await Future<void>.delayed(Duration.zero);

      // Even with a previously loaded eligible preview, final authorization is
      // enforced by the cancellation usecase/repository.
      bloc.add(const TicketCancellationSubmitted(languageCode: 'en'));
      bloc.add(const TicketCancellationSubmitted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      expect(cancelUc.calls.length, 1);
      expect(bloc.state.isSubmitting, isTrue);

      cancelCompleter.complete(
        const Left<Failure, CancelTicketResultEntity>(
          Failure(type: FailureType.conflict, code: 'active_ticket_flex_exists'),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, TicketCancellationStatus.failure);
      expect(bloc.state.failureType, FailureType.conflict);
      expect(bloc.state.failureCode, 'active_ticket_flex_exists');
      expect(bloc.state.canRetry, isFalse);

      await bloc.close();
    });

    test('reset clears preview and success state, and ticket switch discards stale preview response', () async {
      final ticket1Completer =
          Completer<Either<Failure, CancellationPreviewEntity>>();
      final previewUc = _FakeLoadCancellationPreviewUsecase(
        sessionBloc,
        ({required sessionUserId, required ticketNumber}) {
          if (ticketNumber == 'TKT-1') {
            return ticket1Completer.future;
          }
          return Future<Either<Failure, CancellationPreviewEntity>>.value(
            Right<Failure, CancellationPreviewEntity>(
              _makePreview(ticketNumber: ticketNumber),
            ),
          );
        },
      );
      final cancelUc = _FakeCancelTicketUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required reason,
          required languageCode,
        }) async => Right<Failure, CancelTicketResultEntity>(
          _makeCancelResult(ticketNumber: ticketNumber),
        ),
      );
      final bloc = TicketCancellationBloc(previewUc, cancelUc, sessionBloc);

      bloc.add(const TicketCancellationStarted(ticketNumber: 'TKT-1'));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const TicketCancellationStarted(ticketNumber: 'TKT-2'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, TicketCancellationStatus.previewLoaded);
      expect(bloc.state.preview?.ticketNumber, 'TKT-2');

      // Late completion for TKT-1 must be ignored.
      ticket1Completer.complete(
        Right<Failure, CancellationPreviewEntity>(
          _makePreview(ticketNumber: 'TKT-1'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.preview?.ticketNumber, 'TKT-2');

      // Complete cancellation then Reset -> clears all preview/result data.
      bloc.add(const TicketCancellationSubmitted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketCancellationStatus.success);

      bloc.add(const TicketCancellationReset());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const TicketCancellationState.initial());

      await bloc.close();
    });

    test('logout, guest transition, and account switch clear all cancellation data and reject late responses', () async {
      final slowPreview = Completer<Either<Failure, CancellationPreviewEntity>>();
      final slowCancel = Completer<Either<Failure, CancelTicketResultEntity>>();

      final previewUc = _FakeLoadCancellationPreviewUsecase(
        sessionBloc,
        ({required sessionUserId, required ticketNumber}) {
          if (ticketNumber == 'TKT-A-SLOW') {
            return slowPreview.future;
          }
          return Future<Either<Failure, CancellationPreviewEntity>>.value(
            Right<Failure, CancellationPreviewEntity>(
              _makePreview(ticketNumber: ticketNumber),
            ),
          );
        },
      );
      final cancelUc = _FakeCancelTicketUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required reason,
          required languageCode,
        }) => slowCancel.future,
      );
      final bloc = TicketCancellationBloc(previewUc, cancelUc, sessionBloc);

      // 1. User A loads TKT-A1, then logs out -> unauthenticated clears preview.
      bloc.add(const TicketCancellationStarted(ticketNumber: 'TKT-A1'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.preview?.ticketNumber, 'TKT-A1');

      emitSession(const SessionState.guest(showSessionExpiredNotice: true));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const TicketCancellationState.unauthenticated());

      // 2. Guest cannot trigger preview load.
      emitSession(const SessionState.guest());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const TicketCancellationStarted(ticketNumber: 'TKT-GUEST'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const TicketCancellationState.unauthenticated());
      expect(previewUc.calls.where((c) => c.ticketNumber == 'TKT-GUEST'), isEmpty);

      // 3. Switch back to User A, start slow preview, then switch to Guest -> late response dropped.
      emitSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: true),
      );
      await Future<void>.delayed(Duration.zero);
      bloc.add(const TicketCancellationStarted(ticketNumber: 'TKT-A-SLOW'));
      await Future<void>.delayed(Duration.zero);

      emitSession(const SessionState.guest());
      await Future<void>.delayed(Duration.zero);
      slowPreview.complete(
        Right<Failure, CancellationPreviewEntity>(
          _makePreview(ticketNumber: 'TKT-A-SLOW'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const TicketCancellationState.unauthenticated());
      expect(bloc.state.preview, isNull);

      // 4. User A starts slow submission, then switches to User B -> User A's late success dropped.
      emitSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: true),
      );
      await Future<void>.delayed(Duration.zero);
      bloc.add(const TicketCancellationStarted(ticketNumber: 'TKT-A2'));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const TicketCancellationSubmitted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      emitSession(
        const SessionState.authenticated(userId: 'user_b', isPersistent: true),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const TicketCancellationState.initial());

      slowCancel.complete(
        Right<Failure, CancelTicketResultEntity>(
          _makeCancelResult(ticketNumber: 'TKT-A2'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const TicketCancellationState.initial());
      expect(bloc.state.result, isNull);
      expect(bloc.state.preview, isNull);

      await bloc.close();
    });
  });
}
