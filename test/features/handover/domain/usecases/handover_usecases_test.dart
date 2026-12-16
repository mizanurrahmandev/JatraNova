import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_handover_repository.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_notifications_repository.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/domain/usecases/accept_ticket_flex_request_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/cancel_ticket_flex_request_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/create_ticket_flex_request_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/decide_demo_operator_request_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/decline_ticket_flex_request_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/load_demo_operator_requests_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/load_notifications_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/load_receiver_ticket_flex_requests_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/load_sender_ticket_flex_requests_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/load_ticket_flex_eligibility_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/mark_all_notifications_read_usecase_impl.dart';
import 'package:jatra_nova/features/handover/domain/usecases/mark_notification_read_usecase_impl.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:mocktail/mocktail.dart';

class _MockHandoverRepository extends Mock implements IHandoverRepository {}

class _MockNotificationsRepository extends Mock
    implements INotificationsRepository {}

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FixedClock implements IBookingClock {
  _FixedClock(this.fixedNowUtcMs);

  final int fixedNowUtcMs;

  @override
  int nowUtcMs() => fixedNowUtcMs;
}

void main() {
  late _MockHandoverRepository handoverRepo;
  late _MockNotificationsRepository notificationsRepo;
  late _MockSessionBloc sessionBloc;
  late _FixedClock clock;

  const fixedNowMs = 1766217600000;
  final fixedDate = DateTime.utc(2026, 12, 20, 8, 0);

  setUpAll(() {
    registerFallbackValue(DemoOperatorFlexDecision.approve);
  });

  setUp(() {
    handoverRepo = _MockHandoverRepository();
    notificationsRepo = _MockNotificationsRepository();
    sessionBloc = _MockSessionBloc();
    clock = _FixedClock(fixedNowMs);
  });

  group('SessionBloc authentication guard across all Ticket Flex & Notification usecases', () {
    final unauthorizedSessions = <SessionState>[
      const SessionState.initial(),
      const SessionState.guest(),
      const SessionState.guest(showSessionExpiredNotice: true),
      const SessionState.authenticated(userId: '   ', isPersistent: false),
    ];

    test('rejects unauthenticated, guest, expired, and blank sessions without touching repositories', () async {
      final loadElig = LoadTicketFlexEligibilityUsecaseImpl(
        handoverRepo,
        sessionBloc,
        clock,
      );
      final createReq = CreateTicketFlexRequestUsecaseImpl(
        handoverRepo,
        sessionBloc,
        clock,
      );
      final cancelReq = CancelTicketFlexRequestUsecaseImpl(
        handoverRepo,
        sessionBloc,
        clock,
      );
      final loadSender = LoadSenderTicketFlexRequestsUsecaseImpl(
        handoverRepo,
        sessionBloc,
      );
      final loadReceiver = LoadReceiverTicketFlexRequestsUsecaseImpl(
        handoverRepo,
        sessionBloc,
      );
      final acceptReq = AcceptTicketFlexRequestUsecaseImpl(
        handoverRepo,
        sessionBloc,
        clock,
      );
      final declineReq = DeclineTicketFlexRequestUsecaseImpl(
        handoverRepo,
        sessionBloc,
        clock,
      );
      final loadOp = LoadDemoOperatorRequestsUsecaseImpl(
        handoverRepo,
        sessionBloc,
      );
      final decideOp = DecideDemoOperatorRequestUsecaseImpl(
        handoverRepo,
        sessionBloc,
        clock,
      );
      final loadNotifs = LoadNotificationsUsecaseImpl(
        notificationsRepo,
        sessionBloc,
      );
      final markRead = MarkNotificationReadUsecaseImpl(
        notificationsRepo,
        sessionBloc,
      );
      final markAllRead = MarkAllNotificationsReadUsecaseImpl(
        notificationsRepo,
        sessionBloc,
      );

      for (final state in unauthorizedSessions) {
        when(() => sessionBloc.state).thenReturn(state);

        expect(
          (await loadElig(ticketNumber: 'TKT-1', languageCode: 'en')).fold(
            (Failure f) => (f.type, f.code),
            (_) => null,
          ),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await createReq(
                ticketNumber: 'TKT-1',
                receiverFullName: 'Karim',
                receiverMobile: '01811000002',
                languageCode: 'en',
              ))
              .fold((Failure f) => (f.type, f.code), (_) => null),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await cancelReq(requestId: 'req-1', languageCode: 'en')).fold(
            (Failure f) => (f.type, f.code),
            (_) => null,
          ),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await loadSender(languageCode: 'en')).fold(
            (Failure f) => (f.type, f.code),
            (_) => null,
          ),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await loadReceiver(languageCode: 'en')).fold(
            (Failure f) => (f.type, f.code),
            (_) => null,
          ),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await acceptReq(requestId: 'req-1', languageCode: 'en')).fold(
            (Failure f) => (f.type, f.code),
            (_) => null,
          ),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await declineReq(requestId: 'req-1', languageCode: 'en')).fold(
            (Failure f) => (f.type, f.code),
            (_) => null,
          ),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await loadOp(languageCode: 'en')).fold(
            (Failure f) => (f.type, f.code),
            (_) => null,
          ),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await decideOp(
                requestId: 'req-1',
                decision: DemoOperatorFlexDecision.approve,
                languageCode: 'en',
              ))
              .fold((Failure f) => (f.type, f.code), (_) => null),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await loadNotifs(languageCode: 'en')).fold(
            (Failure f) => (f.type, f.code),
            (_) => null,
          ),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await markRead(notificationId: 'n-1')).fold(
            (Failure f) => (f.type, f.code),
            (_) => null,
          ),
          (FailureType.unauthorized, 'auth_required'),
        );
        expect(
          (await markAllRead()).fold(
            (Failure f) => (f.type, f.code),
            (_) => null,
          ),
          (FailureType.unauthorized, 'auth_required'),
        );
      }

      verifyZeroInteractions(handoverRepo);
      verifyZeroInteractions(notificationsRepo);
    });
  });

  group('Authenticated delegation, clock injection, and input normalization', () {
    setUp(() {
      when(() => sessionBloc.state).thenReturn(
        const SessionState.authenticated(
          userId: '  user_rahim  ',
          isPersistent: true,
        ),
      );
    });

    test('LoadTicketFlexEligibilityUsecaseImpl resolves user, clock, and normalized language', () async {
      final entity = TicketFlexEligibilityEntity(
        ticketNumber: 'TKT-100',
        bookingNumber: 'JN-100',
        bookingType: BookingType.direct,
        ticketStatus: TicketStatus.issued,
        bookingStatus: BookingStatus.confirmed,
        isEligible: true,
        originalTicketPriceMinor: 100000,
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Express AC',
        originName: 'Dhaka',
        destinationName: 'Rajshahi',
        seatNumber: 'A1',
        departureAt: fixedDate.add(const Duration(days: 1)),
        exchangeCutoffMinutes: 120,
      );
      when(
        () => handoverRepo.loadTicketFlexEligibility(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-100',
          languageCode: 'bn',
          nowUtcMs: fixedNowMs,
        ),
      ).thenAnswer((_) async => Right<Failure, TicketFlexEligibilityEntity>(entity));

      final usecase = LoadTicketFlexEligibilityUsecaseImpl(
        handoverRepo,
        sessionBloc,
        clock,
      );
      final res = await usecase(ticketNumber: '  TKT-100 ', languageCode: 'BN');

      expect(res, Right<Failure, TicketFlexEligibilityEntity>(entity));
      verify(
        () => handoverRepo.loadTicketFlexEligibility(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-100',
          languageCode: 'bn',
          nowUtcMs: fixedNowMs,
        ),
      ).called(1);
    });

    test('CreateTicketFlexRequestUsecaseImpl validates name, mobile, message length, and forwards normalized BD mobile + clock', () async {
      final usecase = CreateTicketFlexRequestUsecaseImpl(
        handoverRepo,
        sessionBloc,
        clock,
      );

      expect(
        (await usecase(
              ticketNumber: ' ',
              receiverFullName: 'Karim',
              receiverMobile: '01811000002',
              languageCode: 'en',
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'ticket_number_required'),
      );
      expect(
        (await usecase(
              ticketNumber: 'TKT-100',
              receiverFullName: '   ',
              receiverMobile: '01811000002',
              languageCode: 'en',
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'receiver_name_required'),
      );
      expect(
        (await usecase(
              ticketNumber: 'TKT-100',
              receiverFullName: 'Karim',
              receiverMobile: '  ',
              languageCode: 'en',
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'receiver_mobile_required'),
      );
      expect(
        (await usecase(
              ticketNumber: 'TKT-100',
              receiverFullName: 'Karim',
              receiverMobile: '12345',
              languageCode: 'en',
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'receiver_mobile_invalid'),
      );
      expect(
        (await usecase(
              ticketNumber: 'TKT-100',
              receiverFullName: 'Karim',
              receiverMobile: '01811000002',
              optionalMessage: 'a' * 251,
              languageCode: 'en',
            ))
            .fold((Failure f) => (f.type, f.code), (_) => null),
        (FailureType.validation, 'flex_message_too_long'),
      );
      verifyZeroInteractions(handoverRepo);

      final created = SenderTicketFlexRequestEntity(
        requestId: 'req-1',
        originalTicketNumber: 'TKT-100',
        bookingNumber: 'JN-100',
        receiverNameSnapshot: 'Karim Hossain',
        receiverMobileSnapshot: '01811000002',
        optionalMessage: 'Take my seat',
        status: TicketFlexStatus.pending,
        createdAt: fixedDate,
        updatedAt: fixedDate,
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Express AC',
        originName: 'Dhaka',
        destinationName: 'Rajshahi',
        seatNumber: 'A1',
        departureAt: fixedDate.add(const Duration(days: 1)),
        originalTicketPriceMinor: 100000,
      );
      when(
        () => handoverRepo.createTicketFlexRequest(
          authenticatedUserId: 'user_rahim',
          ticketNumber: 'TKT-100',
          receiverFullName: 'Karim Hossain',
          normalizedReceiverMobile: '01811000002',
          optionalMessage: 'Take my seat',
          languageCode: 'en',
          nowUtcMs: fixedNowMs,
        ),
      ).thenAnswer((_) async => Right<Failure, SenderTicketFlexRequestEntity>(created));

      final res = await usecase(
        ticketNumber: ' TKT-100 ',
        receiverFullName: ' Karim Hossain ',
        receiverMobile: ' +8801811000002 ',
        optionalMessage: '  Take my seat  ',
        languageCode: 'en',
      );
      expect(res, Right<Failure, SenderTicketFlexRequestEntity>(created));
    });

    test('Cancel, Accept, Decline, DemoOperator, and Notification usecases enforce session identity and clock boundary', () async {
      final acceptResult = ReceiverAcceptTicketFlexResultEntity(
        requestId: 'req-1',
        replacementTicketNumber: 'TKT-NEW-1',
        bookingNumber: 'JN-100',
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Express AC',
        originName: 'Dhaka',
        destinationName: 'Rajshahi',
        seatNumber: 'A1',
        departureAt: fixedDate.add(const Duration(days: 1)),
        arrivalAt: fixedDate.add(const Duration(days: 1, hours: 6)),
        originalTicketPriceMinor: 100000,
        revenueSplit: const TicketFlexRevenueSplit(
          originalTicketPriceMinor: 100000,
          operatorShareMinor: 30000,
          exchangerShareMinor: 50000,
          platformShareMinor: 20000,
        ),
        completedAt: fixedDate,
      );
      when(
        () => handoverRepo.acceptApprovedTicketFlexRequest(
          authenticatedUserId: 'user_rahim',
          requestId: 'req-1',
          languageCode: 'en',
          nowUtcMs: fixedNowMs,
        ),
      ).thenAnswer(
        (_) async =>
            Right<Failure, ReceiverAcceptTicketFlexResultEntity>(acceptResult),
      );
      when(
        () => handoverRepo.decideDemoOperatorRequest(
          requestId: 'req-1',
          decision: DemoOperatorFlexDecision.approve,
          languageCode: 'en',
          nowUtcMs: fixedNowMs,
        ),
      ).thenAnswer(
        (_) async => Right<Failure, DemoOperatorFlexDecisionEntity>(
          DemoOperatorFlexDecisionEntity(
            requestId: 'req-1',
            status: TicketFlexStatus.approved,
            updatedAt: fixedDate,
          ),
        ),
      );
      when(
        () => notificationsRepo.loadNotifications(
          authenticatedUserId: 'user_rahim',
          languageCode: 'en',
        ),
      ).thenAnswer((_) async => const Right<Failure, List<NotificationEntity>>(<NotificationEntity>[]));
      when(
        () => notificationsRepo.markNotificationRead(
          authenticatedUserId: 'user_rahim',
          notificationId: 'n-1',
        ),
      ).thenAnswer((_) async => const Right<Failure, Unit>(unit));
      when(
        () => notificationsRepo.markAllNotificationsRead(
          authenticatedUserId: 'user_rahim',
        ),
      ).thenAnswer((_) async => const Right<Failure, int>(2));

      final accept = AcceptTicketFlexRequestUsecaseImpl(
        handoverRepo,
        sessionBloc,
        clock,
      );
      expect(
        (await accept(requestId: '   ', languageCode: 'en')).fold(
          (Failure f) => (f.type, f.code),
          (_) => null,
        ),
        (FailureType.validation, 'request_id_required'),
      );
      expect(
        await accept(requestId: ' req-1 ', languageCode: 'en'),
        Right<Failure, ReceiverAcceptTicketFlexResultEntity>(acceptResult),
      );

      final decide = DecideDemoOperatorRequestUsecaseImpl(
        handoverRepo,
        sessionBloc,
        clock,
      );
      final decided = await decide(
        requestId: 'req-1',
        decision: DemoOperatorFlexDecision.approve,
        languageCode: 'en',
      );
      expect(decided.isRight(), isTrue);

      final loadNotifs = LoadNotificationsUsecaseImpl(
        notificationsRepo,
        sessionBloc,
      );
      expect((await loadNotifs(languageCode: 'en')).isRight(), isTrue);

      final markOne = MarkNotificationReadUsecaseImpl(
        notificationsRepo,
        sessionBloc,
      );
      expect(
        (await markOne(notificationId: '')).fold(
          (Failure f) => (f.type, f.code),
          (_) => null,
        ),
        (FailureType.validation, 'notification_id_required'),
      );
      expect((await markOne(notificationId: ' n-1 ')).isRight(), isTrue);

      final markAll = MarkAllNotificationsReadUsecaseImpl(
        notificationsRepo,
        sessionBloc,
      );
      expect(await markAll(), const Right<Failure, int>(2));
    });
  });
}
