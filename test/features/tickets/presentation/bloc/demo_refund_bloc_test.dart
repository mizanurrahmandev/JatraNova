import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_ticket_details_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_simulate_demo_refund_completion_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeLoadTicketDetailsUsecase implements ILoadTicketDetailsUsecase {
  _FakeLoadTicketDetailsUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, TicketDetailsLoadResult>> Function({
    required String? sessionUserId,
    required String ticketNumber,
    required String? guestMobile,
    required String languageCode,
  })
  handler;

  final List<({String? sessionUserId, String ticketNumber, String languageCode})>
  calls =
      <({String? sessionUserId, String ticketNumber, String languageCode})>[];

  @override
  Future<Either<Failure, TicketDetailsLoadResult>> call({
    required String ticketNumber,
    String? guestMobile,
    required String languageCode,
  }) {
    final session = _sessionBloc.state;
    final userId = session.isAuthenticated ? session.userId?.trim() : null;
    calls.add((
      sessionUserId: userId,
      ticketNumber: ticketNumber,
      languageCode: languageCode,
    ));
    return handler(
      sessionUserId: userId,
      ticketNumber: ticketNumber,
      guestMobile: guestMobile,
      languageCode: languageCode,
    );
  }
}

class _FakeSimulateDemoRefundCompletionUsecase
    implements ISimulateDemoRefundCompletionUsecase {
  _FakeSimulateDemoRefundCompletionUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, DemoRefundCompletionResultEntity>> Function({
    required String? sessionUserId,
    required String ticketNumber,
    required String languageCode,
  })
  handler;

  final List<({String? sessionUserId, String ticketNumber, String languageCode})>
  calls =
      <({String? sessionUserId, String ticketNumber, String languageCode})>[];

  @override
  Future<Either<Failure, DemoRefundCompletionResultEntity>> call({
    required String ticketNumber,
    required String languageCode,
  }) {
    final session = _sessionBloc.state;
    final userId = session.isAuthenticated ? session.userId?.trim() : null;
    calls.add((
      sessionUserId: userId,
      ticketNumber: ticketNumber,
      languageCode: languageCode,
    ));
    return handler(
      sessionUserId: userId,
      ticketNumber: ticketNumber,
      languageCode: languageCode,
    );
  }
}

TicketDetailsEntity _makeCancelledDetails({
  required String ticketNumber,
  TicketRefundStatus refundStatus = TicketRefundStatus.refundPendingDemo,
  BookingPaymentStatus paymentStatus = BookingPaymentStatus.paid,
  bool withCancellationSummary = true,
}) {
  final now = DateTime.utc(2026, 12, 20, 8, 0);
  return TicketDetailsEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'BKG-$ticketNumber',
    passengerGroupIndex: 1,
    ticketStatus: withCancellationSummary
        ? TicketStatus.cancelled
        : TicketStatus.issued,
    bookingStatus: withCancellationSummary
        ? BookingStatus.cancelled
        : BookingStatus.confirmed,
    bookingType: BookingType.direct,
    bookingPaymentStatus: paymentStatus,
    originalTicketPriceMinor: 100000,
    bookingTotalAmountMinor: 100000,
    issuedAt: now.subtract(const Duration(days: 1)),
    bookingCreatedAt: now.subtract(const Duration(days: 1)),
    holderName: 'Rahim',
    holderMobile: '01711000001',
    legs: <GuestTicketLegEntity>[
      GuestTicketLegEntity(
        legOrder: 1,
        busName: 'Demo Express',
        busType: 'ac_business',
        operatorName: 'JatraNova Demo Coach',
        originName: 'Dhaka',
        destinationName: 'Rajshahi',
        boardingPoint: 'Gabtoli',
        dropOffPoint: 'Shiroil',
        departureAt: now.add(const Duration(days: 2)),
        arrivalAt: now.add(const Duration(days: 2, hours: 6)),
        seatNumber: 'A1',
        boardingStatus: withCancellationSummary
            ? TicketLegBoardingStatus.cancelled
            : TicketLegBoardingStatus.pending,
      ),
    ],
    hasActiveQr: !withCancellationSummary,
    canOpenETicket: true,
    canExportPdf: true,
    cancellationSummary: withCancellationSummary
        ? TicketCancellationSummaryEntity(
            refundPercentage: 75,
            refundAmountMinor: 75000,
            refundStatus: refundStatus,
            cancelledAt: now,
            reason: 'Schedule change',
          )
        : null,
  );
}

DemoRefundCompletionResultEntity _makeCompletion({
  required String ticketNumber,
}) {
  final now = DateTime.utc(2026, 12, 20, 8, 0);
  return DemoRefundCompletionResultEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'BKG-$ticketNumber',
    refundPercentage: 75,
    refundAmountMinor: 75000,
    refundStatus: TicketRefundStatus.refundCompletedDemo,
    bookingPaymentStatus: BookingPaymentStatus.partiallyRefundedDemo,
    bookingCompletedRefundMinor: 75000,
    bookingOriginalPaidMinor: 100000,
    cancelledAt: now,
    completedAt: now.add(const Duration(minutes: 2)),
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
      isPersistent: true,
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

  group('DemoRefundBloc', () {
    test('initial state has null ticket and refund data', () async {
      final detailsUc = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async => Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(
            _makeCancelledDetails(ticketNumber: ticketNumber),
          ),
        ),
      );
      final completeUc = _FakeSimulateDemoRefundCompletionUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required languageCode,
        }) async => Right<Failure, DemoRefundCompletionResultEntity>(
          _makeCompletion(ticketNumber: ticketNumber),
        ),
      );
      final bloc = DemoRefundBloc(detailsUc, completeUc, sessionBloc);

      expect(bloc.state, const DemoRefundState.initial());
      await bloc.close();
    });

    test('loads pending refund status distinctly from completed', () async {
      final detailsUc = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async => Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(
            _makeCancelledDetails(
              ticketNumber: ticketNumber,
              refundStatus: TicketRefundStatus.refundPendingDemo,
            ),
          ),
        ),
      );
      final completeUc = _FakeSimulateDemoRefundCompletionUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required languageCode,
        }) async => Right<Failure, DemoRefundCompletionResultEntity>(
          _makeCompletion(ticketNumber: ticketNumber),
        ),
      );
      final bloc = DemoRefundBloc(detailsUc, completeUc, sessionBloc);
      final emitted = <DemoRefundState>[];
      final sub = bloc.stream.listen(emitted.add);

      bloc.add(
        const DemoRefundStarted(ticketNumber: 'TKT-R1', languageCode: 'en'),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        emitted.map((s) => s.status),
        [DemoRefundStatus.loading, DemoRefundStatus.loaded],
      );
      expect(bloc.state.isPendingDemo, isTrue);
      expect(bloc.state.isCompletedDemo, isFalse);
      expect(bloc.state.canSimulateCompletion, isTrue);
      expect(bloc.state.bookingPaymentStatus, BookingPaymentStatus.paid);

      await sub.cancel();
      await bloc.close();
    });

    test('failed status loading exposes safe retryable database failure or notFound', () async {
      var failDatabase = true;
      final detailsUc = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async {
          if (failDatabase) {
            return const Left<Failure, TicketDetailsLoadResult>(
              Failure(type: FailureType.database, code: 'database_error'),
            );
          }
          return Right<Failure, TicketDetailsLoadResult>(
            TicketDetailsLoadResult.found(
              _makeCancelledDetails(
                ticketNumber: ticketNumber,
                withCancellationSummary: false,
              ),
            ),
          );
        },
      );
      final completeUc = _FakeSimulateDemoRefundCompletionUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required languageCode,
        }) async => Right<Failure, DemoRefundCompletionResultEntity>(
          _makeCompletion(ticketNumber: ticketNumber),
        ),
      );
      final bloc = DemoRefundBloc(detailsUc, completeUc, sessionBloc);

      bloc.add(const DemoRefundStarted(ticketNumber: 'TKT-ERR'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, DemoRefundStatus.failure);
      expect(bloc.state.failureType, FailureType.database);
      expect(bloc.state.canRetry, isTrue);

      failDatabase = false;
      bloc.add(const DemoRefundRefreshRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, DemoRefundStatus.failure);
      expect(bloc.state.failureType, FailureType.notFound);
      expect(bloc.state.canRetry, isFalse);

      await bloc.close();
    });

    test('completes demo refund manually and repeated sequential completion returns conflict state', () async {
      var callCount = 0;
      final detailsUc = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async => Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(
            _makeCancelledDetails(ticketNumber: ticketNumber),
          ),
        ),
      );
      final completeUc = _FakeSimulateDemoRefundCompletionUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required languageCode,
        }) async {
          callCount++;
          if (callCount == 1) {
            return Right<Failure, DemoRefundCompletionResultEntity>(
              _makeCompletion(ticketNumber: ticketNumber),
            );
          }
          return const Left<Failure, DemoRefundCompletionResultEntity>(
            Failure(
              type: FailureType.conflict,
              code: 'refund_already_completed',
            ),
          );
        },
      );
      final bloc = DemoRefundBloc(detailsUc, completeUc, sessionBloc);
      bloc.add(const DemoRefundStarted(ticketNumber: 'TKT-R2'));
      await Future<void>.delayed(Duration.zero);

      bloc.add(const DemoRefundCompletionRequested(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, DemoRefundStatus.success);
      expect(bloc.state.isCompletedDemo, isTrue);
      expect(bloc.state.isPendingDemo, isFalse);
      expect(bloc.state.canSimulateCompletion, isFalse);
      expect(
        bloc.state.bookingPaymentStatus,
        BookingPaymentStatus.partiallyRefundedDemo,
      );

      // Repeated completion attempt surfaces authoritative conflict state cleanly.
      bloc.add(const DemoRefundCompletionRequested(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, DemoRefundStatus.failure);
      expect(bloc.state.failureType, FailureType.conflict);
      expect(bloc.state.failureCode, 'refund_already_completed');
      expect(bloc.state.canRetry, isFalse);

      await bloc.close();
    });

    test('duplicate completion submission while in flight is blocked', () async {
      final completer =
          Completer<Either<Failure, DemoRefundCompletionResultEntity>>();
      final detailsUc = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async => Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(
            _makeCancelledDetails(ticketNumber: ticketNumber),
          ),
        ),
      );
      final completeUc = _FakeSimulateDemoRefundCompletionUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required languageCode,
        }) => completer.future,
      );
      final bloc = DemoRefundBloc(detailsUc, completeUc, sessionBloc);
      bloc.add(const DemoRefundStarted(ticketNumber: 'TKT-DBL'));
      await Future<void>.delayed(Duration.zero);

      bloc.add(const DemoRefundCompletionRequested(languageCode: 'en'));
      bloc.add(const DemoRefundCompletionRequested(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      expect(completeUc.calls.length, 1);
      expect(bloc.state.isSubmitting, isTrue);

      completer.complete(
        Right<Failure, DemoRefundCompletionResultEntity>(
          _makeCompletion(ticketNumber: 'TKT-DBL'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, DemoRefundStatus.success);

      await bloc.close();
    });

    test('reset, logout, and account switch clear refund state and ignore late completion', () async {
      final slowCompletion =
          Completer<Either<Failure, DemoRefundCompletionResultEntity>>();
      final detailsUc = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async => Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(
            _makeCancelledDetails(ticketNumber: ticketNumber),
          ),
        ),
      );
      final completeUc = _FakeSimulateDemoRefundCompletionUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required languageCode,
        }) => slowCompletion.future,
      );
      final bloc = DemoRefundBloc(detailsUc, completeUc, sessionBloc);

      // Load and Reset:
      bloc.add(const DemoRefundStarted(ticketNumber: 'TKT-A1'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.cancellationSummary, isNotNull);

      bloc.add(const DemoRefundReset());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const DemoRefundState.initial());

      // Load, logout -> unauthenticated clears summary.
      bloc.add(const DemoRefundStarted(ticketNumber: 'TKT-A2'));
      await Future<void>.delayed(Duration.zero);
      emitSession(const SessionState.guest(showSessionExpiredNotice: true));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const DemoRefundState.unauthenticated());
      expect(bloc.state.cancellationSummary, isNull);

      // Switch back to User A, start completion, then switch to User B -> late result dropped.
      emitSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: true),
      );
      await Future<void>.delayed(Duration.zero);
      bloc.add(const DemoRefundStarted(ticketNumber: 'TKT-A3'));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const DemoRefundCompletionRequested(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      emitSession(
        const SessionState.authenticated(userId: 'user_b', isPersistent: true),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const DemoRefundState.initial());
      expect(bloc.state.cancellationSummary, isNull);

      slowCompletion.complete(
        Right<Failure, DemoRefundCompletionResultEntity>(
          _makeCompletion(ticketNumber: 'TKT-A3'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const DemoRefundState.initial());
      expect(bloc.state.completionResult, isNull);
      expect(bloc.state.cancellationSummary, isNull);

      await bloc.close();
    });
  });
}
