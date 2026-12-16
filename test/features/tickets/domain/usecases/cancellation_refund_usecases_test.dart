import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/cancel_ticket_usecase_impl.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/load_cancellation_preview_usecase_impl.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/simulate_demo_refund_completion_usecase_impl.dart';
import 'package:mocktail/mocktail.dart';

class _MockTicketsRepository extends Mock implements ITicketsRepository {}

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeClock implements IBookingClock {
  _FakeClock(this.currentUtcMs);

  int currentUtcMs;

  @override
  int nowUtcMs() => currentUtcMs;
}

void main() {
  late _MockTicketsRepository repository;
  late _MockSessionBloc sessionBloc;
  late _FakeClock clock;
  late LoadCancellationPreviewUsecaseImpl loadPreviewUsecase;
  late CancelTicketUsecaseImpl cancelTicketUsecase;
  late SimulateDemoRefundCompletionUsecaseImpl simulateRefundUsecase;

  const fixedNowMs = 1766217600000;

  setUp(() {
    repository = _MockTicketsRepository();
    sessionBloc = _MockSessionBloc();
    clock = _FakeClock(fixedNowMs);
    loadPreviewUsecase = LoadCancellationPreviewUsecaseImpl(
      repository,
      sessionBloc,
      clock,
    );
    cancelTicketUsecase = CancelTicketUsecaseImpl(
      repository,
      sessionBloc,
      clock,
    );
    simulateRefundUsecase = SimulateDemoRefundCompletionUsecaseImpl(
      repository,
      sessionBloc,
      clock,
    );
  });

  group('Cancellation & Demo Refund Usecases — authentication and clock rules', () {
    test('rejects guest session for preview, cancel, and refund completion', () async {
      when(() => sessionBloc.state).thenReturn(const SessionState.guest());

      final previewRes = await loadPreviewUsecase(ticketNumber: 'TKT-100');
      final cancelRes = await cancelTicketUsecase(
        ticketNumber: 'TKT-100',
        reason: 'Changed plans',
        languageCode: 'en',
      );
      final refundRes = await simulateRefundUsecase(
        ticketNumber: 'TKT-100',
        languageCode: 'en',
      );

      expect(
        previewRes.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.unauthorized, 'auth_required'),
      );
      expect(
        cancelRes.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.unauthorized, 'auth_required'),
      );
      expect(
        refundRes.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.unauthorized, 'auth_required'),
      );
      verifyNoMoreInteractions(repository);
    });

    test('rejects empty or whitespace authenticated userId', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(userId: '   ', isPersistent: false),
      );

      final previewRes = await loadPreviewUsecase(ticketNumber: 'TKT-100');
      final cancelRes = await cancelTicketUsecase(
        ticketNumber: 'TKT-100',
        languageCode: 'en',
      );
      final refundRes = await simulateRefundUsecase(
        ticketNumber: 'TKT-100',
        languageCode: 'en',
      );

      for (final res in <Either<Failure, Object>>[
        previewRes,
        cancelRes,
        refundRes,
      ]) {
        expect(
          res.fold((Failure f) => (f.type, f.code), (_) => null),
          (FailureType.unauthorized, 'auth_required'),
        );
      }
      verifyNoMoreInteractions(repository);
    });

    test('rejects unauthenticated initial/unauthenticated statuses', () async {
      when(() => sessionBloc.state).thenReturn(const SessionState.initial());
      final initialRes = await cancelTicketUsecase(
        ticketNumber: 'TKT-100',
        languageCode: 'en',
      );
      expect(
        initialRes.fold((Failure f) => f.type, (_) => null),
        FailureType.unauthorized,
      );
      verifyNoMoreInteractions(repository);
    });

    test('rejects blank ticketNumber with validation failure when authenticated', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(userId: 'user_a', isPersistent: true),
      );

      final previewRes = await loadPreviewUsecase(ticketNumber: '   ');
      final cancelRes = await cancelTicketUsecase(
        ticketNumber: '',
        languageCode: 'en',
      );
      final refundRes = await simulateRefundUsecase(
        ticketNumber: ' \t ',
        languageCode: 'bn',
      );

      for (final res in <Either<Failure, Object>>[
        previewRes,
        cancelRes,
        refundRes,
      ]) {
        expect(
          res.fold((Failure f) => (f.type, f.code), (_) => null),
          (FailureType.validation, 'ticket_number_required'),
        );
      }
      verifyNoMoreInteractions(repository);
    });

    test('resolves userId internally, uses injected clock, and forwards trimmed inputs for preview', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: '  user_rahim  ',
          isPersistent: true,
        ),
      );
      final preview = CancellationPreviewEntity(
        ticketNumber: 'TKT-2026-01',
        bookingNumber: 'BKG-2026-01',
        bookingType: BookingType.direct,
        ticketStatus: TicketStatus.issued,
        bookingStatus: BookingStatus.confirmed,
        originalTicketPriceMinor: 100000,
        leg1DepartureAt: DateTime.fromMillisecondsSinceEpoch(
          fixedNowMs + 86400000,
          isUtc: true,
        ),
        evaluatedAt: DateTime.fromMillisecondsSinceEpoch(fixedNowMs, isUtc: true),
        isEligible: true,
        policyConfig: const TicketCancellationPolicyConfig(),
        affectedLegCount: 1,
        refundPercentage: 100,
        estimatedRefundAmountMinor: 100000,
        initialRefundStatus: TicketRefundStatus.refundPendingDemo,
      );
      when(
        () => repository.loadAuthenticatedCancellationPreview(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-2026-01',
          nowUtcMs: fixedNowMs,
        ),
      ).thenAnswer((_) async => Right<Failure, CancellationPreviewEntity>(preview));

      final result = await loadPreviewUsecase(ticketNumber: '  TKT-2026-01  ');

      expect(result, Right<Failure, CancellationPreviewEntity>(preview));
      verify(
        () => repository.loadAuthenticatedCancellationPreview(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-2026-01',
          nowUtcMs: fixedNowMs,
        ),
      ).called(1);
      verifyNoMoreInteractions(repository);
    });

    test('CancelTicketUsecaseImpl delegates to repository even after earlier preview and uses live clock tick', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: false,
        ),
      );
      clock.currentUtcMs = fixedNowMs + 3600000;

      // Simulate repository rejecting because eligibility/cutoff changed since preview.
      when(
        () => repository.cancelAuthenticatedTicket(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-2026-02',
          reason: 'Schedule conflict',
          languageCode: 'bn',
          nowUtcMs: fixedNowMs + 3600000,
        ),
      ).thenAnswer(
        (_) async => const Left<Failure, CancelTicketResultEntity>(
          Failure(type: FailureType.conflict, code: 'active_ticket_flex_exists'),
        ),
      );

      final result = await cancelTicketUsecase(
        ticketNumber: ' TKT-2026-02 ',
        reason: '  Schedule conflict  ',
        languageCode: ' BN ',
      );

      expect(
        result.fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.conflict, 'active_ticket_flex_exists'),
      );
      verify(
        () => repository.cancelAuthenticatedTicket(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-2026-02',
          reason: 'Schedule conflict',
          languageCode: 'bn',
          nowUtcMs: fixedNowMs + 3600000,
        ),
      ).called(1);
      verifyNoMoreInteractions(repository);
    });

    test('SimulateDemoRefundCompletionUsecaseImpl resolves userId and clock internally', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: 'user_rahim',
          isPersistent: true,
        ),
      );
      clock.currentUtcMs = fixedNowMs + 5000;

      final completion = DemoRefundCompletionResultEntity(
        ticketNumber: 'TKT-2026-03',
        bookingNumber: 'BKG-2026-03',
        refundPercentage: 75,
        refundAmountMinor: 75000,
        refundStatus: TicketRefundStatus.refundCompletedDemo,
        bookingPaymentStatus: BookingPaymentStatus.partiallyRefundedDemo,
        bookingCompletedRefundMinor: 75000,
        bookingOriginalPaidMinor: 100000,
        cancelledAt: DateTime.fromMillisecondsSinceEpoch(fixedNowMs, isUtc: true),
        completedAt: DateTime.fromMillisecondsSinceEpoch(
          fixedNowMs + 5000,
          isUtc: true,
        ),
      );

      when(
        () => repository.completeAuthenticatedDemoRefund(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-2026-03',
          languageCode: 'en',
          nowUtcMs: fixedNowMs + 5000,
        ),
      ).thenAnswer(
        (_) async => Right<Failure, DemoRefundCompletionResultEntity>(
          completion,
        ),
      );

      final result = await simulateRefundUsecase(
        ticketNumber: ' TKT-2026-03 ',
        languageCode: 'en',
      );

      expect(
        result,
        Right<Failure, DemoRefundCompletionResultEntity>(completion),
      );
      verify(
        () => repository.completeAuthenticatedDemoRefund(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-2026-03',
          languageCode: 'en',
          nowUtcMs: fixedNowMs + 5000,
        ),
      ).called(1);
      verifyNoMoreInteractions(repository);
    });
  });
}
