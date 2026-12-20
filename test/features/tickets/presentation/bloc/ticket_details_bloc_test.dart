import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/usecases/i_check_tracking_eligibility_usecase.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_ticket_details_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_details_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeCheckTrackingEligibilityUsecase
    implements ICheckTrackingEligibilityUsecase {
  _FakeCheckTrackingEligibilityUsecase(this.handler);

  final Future<Either<Failure, JourneyTrackingEligibilityResult>> Function({
    required String ticketNumber,
    String? guestMobile,
  })
  handler;

  @override
  Future<Either<Failure, JourneyTrackingEligibilityResult>> call({
    required String ticketNumber,
    String? guestMobile,
  }) => handler(ticketNumber: ticketNumber, guestMobile: guestMobile);
}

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

  final List<
    ({
      String? sessionUserId,
      String ticketNumber,
      String? guestMobile,
      String languageCode,
    })
  >
  calls =
      <
        ({
          String? sessionUserId,
          String ticketNumber,
          String? guestMobile,
          String languageCode,
        })
      >[];

  @override
  Future<Either<Failure, TicketDetailsLoadResult>> call({
    required String ticketNumber,
    String? guestMobile,
    required String languageCode,
  }) {
    final session = _sessionBloc.state;
    final resolvedUserId = session.isAuthenticated
        ? session.userId?.trim()
        : null;
    calls.add((
      sessionUserId: resolvedUserId,
      ticketNumber: ticketNumber,
      guestMobile: guestMobile,
      languageCode: languageCode,
    ));
    return handler(
      sessionUserId: resolvedUserId,
      ticketNumber: ticketNumber,
      guestMobile: guestMobile,
      languageCode: languageCode,
    );
  }
}

TicketDetailsEntity _makeDetails({
  required String ticketNumber,
  String? holderEmail = 'owner@example.com',
  String seatNumber = 'A1',
  String busName = 'Demo Express',
}) {
  final now = DateTime.utc(2026, 12, 16, 12, 0);
  return TicketDetailsEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'JN-$ticketNumber',
    passengerGroupIndex: 1,
    ticketStatus: TicketStatus.issued,
    bookingStatus: BookingStatus.confirmed,
    bookingType: BookingType.direct,
    bookingPaymentStatus: BookingPaymentStatus.paid,
    originalTicketPriceMinor: 85000,
    bookingTotalAmountMinor: 85000,
    issuedAt: now,
    bookingCreatedAt: now,
    holderName: 'Holder $ticketNumber',
    holderMobile: '01711000001',
    holderEmail: holderEmail,
    legs: <GuestTicketLegEntity>[
      GuestTicketLegEntity(
        legOrder: 1,
        busName: busName,
        busType: 'ac_business',
        operatorName: 'Demo Line',
        originName: 'Dhaka',
        destinationName: 'Chattogram',
        boardingPoint: 'Gabtoli',
        dropOffPoint: 'Dampara',
        departureAt: now.add(const Duration(hours: 6)),
        arrivalAt: now.add(const Duration(hours: 11)),
        seatNumber: seatNumber,
        boardingStatus: TicketLegBoardingStatus.pending,
      ),
    ],
    hasActiveQr: true,
    canOpenETicket: true,
    canExportPdf: true,
    paymentSummary: TicketPaymentSummaryEntity(
      method: DemoPaymentMethod.mobileBanking,
      attemptStatus: DemoPaymentAttemptStatus.success,
      amountMinor: 85000,
      completedAt: now,
    ),
  );
}

void main() {
  late _MockSessionBloc sessionBloc;
  late StreamController<SessionState> sessionController;
  late SessionState currentSession;
  var sessionListenCount = 0;

  void setSession(SessionState next, {bool emitStream = true}) {
    currentSession = next;
    when(() => sessionBloc.state).thenReturn(currentSession);
    if (emitStream && !sessionController.isClosed) {
      sessionController.add(next);
    }
  }

  setUp(() {
    sessionListenCount = 0;
    currentSession = const SessionState.guest();
    sessionController = StreamController<SessionState>.broadcast(
      onListen: () => sessionListenCount++,
    );
    sessionBloc = _MockSessionBloc();
    when(() => sessionBloc.state).thenAnswer((_) => currentSession);
    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);
  });

  tearDown(() async {
    await sessionController.close();
  });

  group('TicketDetailsBloc - Basic & Result Lifecycle', () {
    test('initial state is TicketDetailsState.initial()', () {
      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async => const Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.notFound(),
        ),
      );
      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      expect(bloc.state, const TicketDetailsState.initial());
      expect(sessionListenCount, 1);
    });

    test('loads ticket details cleanly for authenticated user and supports refresh', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final details = _makeDetails(ticketNumber: 'TKT-A-1');
      final bnDetails = _makeDetails(
        ticketNumber: 'TKT-A-1',
        busName: 'ডেমো এক্সপ্রেস',
      );

      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async {
          expect(sessionUserId, 'user_a');
          expect(guestMobile, isNull);
          return Right<Failure, TicketDetailsLoadResult>(
            TicketDetailsLoadResult.found(
              languageCode == 'bn' ? bnDetails : details,
            ),
          );
        },
      );

      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const TicketDetailsStarted(ticketNumber: '  TKT-A-1  '));
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketDetailsState>[
          const TicketDetailsState(
            status: TicketDetailsStatus.loading,
            ticketNumber: 'TKT-A-1',
          ),
          TicketDetailsState(
            status: TicketDetailsStatus.loaded,
            ticketNumber: 'TKT-A-1',
            details: details,
          ),
        ]),
      );

      bloc.add(const TicketDetailsLocaleChanged('bn'));
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketDetailsState>[
          const TicketDetailsState(
            status: TicketDetailsStatus.loading,
            ticketNumber: 'TKT-A-1',
            languageCode: 'bn',
          ),
          TicketDetailsState(
            status: TicketDetailsStatus.loaded,
            ticketNumber: 'TKT-A-1',
            languageCode: 'bn',
            details: bnDetails,
          ),
        ]),
      );

      bloc.add(const TicketDetailsRefreshRequested());
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketDetailsState>[
          const TicketDetailsState(
            status: TicketDetailsStatus.loading,
            ticketNumber: 'TKT-A-1',
            languageCode: 'bn',
          ),
          TicketDetailsState(
            status: TicketDetailsStatus.loaded,
            ticketNumber: 'TKT-A-1',
            languageCode: 'bn',
            details: bnDetails,
          ),
        ]),
      );
      expect(usecase.calls.length, 3);
    });

    test('maps notFound and revokedExchanged states cleanly', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async {
          if (ticketNumber == 'TKT-REVOKED') {
            return const Right<Failure, TicketDetailsLoadResult>(
              TicketDetailsLoadResult.revokedExchanged(),
            );
          }
          return const Right<Failure, TicketDetailsLoadResult>(
            TicketDetailsLoadResult.notFound(),
          );
        },
      );

      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-MISSING'));
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketDetailsState>[
          const TicketDetailsState(
            status: TicketDetailsStatus.loading,
            ticketNumber: 'TKT-MISSING',
          ),
          const TicketDetailsState(
            status: TicketDetailsStatus.notFound,
            ticketNumber: 'TKT-MISSING',
          ),
        ]),
      );

      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-REVOKED'));
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketDetailsState>[
          const TicketDetailsState(
            status: TicketDetailsStatus.loading,
            ticketNumber: 'TKT-REVOKED',
          ),
          const TicketDetailsState(
            status: TicketDetailsStatus.revokedExchanged,
            ticketNumber: 'TKT-REVOKED',
          ),
        ]),
      );
      expect(bloc.state.details, isNull);
    });

    test('maps safe failure without exposing debugMessage and recovers on retry', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      var shouldFail = true;
      final details = _makeDetails(ticketNumber: 'TKT-RETRY-1');
      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async {
          if (shouldFail) {
            return const Left<Failure, TicketDetailsLoadResult>(
              Failure(
                type: FailureType.database,
                code: 'database_error',
                debugMessage: 'Sensitive SQLite trace should stay hidden',
              ),
            );
          }
          return Right<Failure, TicketDetailsLoadResult>(
            TicketDetailsLoadResult.found(details),
          );
        },
      );

      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-RETRY-1'));
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketDetailsState>[
          const TicketDetailsState(
            status: TicketDetailsStatus.loading,
            ticketNumber: 'TKT-RETRY-1',
          ),
          const TicketDetailsState(
            status: TicketDetailsStatus.failure,
            ticketNumber: 'TKT-RETRY-1',
            failureType: FailureType.database,
            failureCode: 'database_error',
          ),
        ]),
      );
      expect(bloc.state.canRetry, isTrue);
      expect(
        bloc.state.toString(),
        isNot(contains('Sensitive SQLite trace')),
      );

      shouldFail = false;
      bloc.add(const TicketDetailsRetryRequested());
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketDetailsState>[
          const TicketDetailsState(
            status: TicketDetailsStatus.loading,
            ticketNumber: 'TKT-RETRY-1',
          ),
          TicketDetailsState(
            status: TicketDetailsStatus.loaded,
            ticketNumber: 'TKT-RETRY-1',
            details: details,
          ),
        ]),
      );
    });
  });

  group('TicketDetailsBloc - Request Lifecycle & Stale Rejection', () {
    test('rejects blank ticketNumber safely without querying repository', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async => throw StateError('Should not query for blank ticketNumber'),
      );

      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const TicketDetailsStarted(ticketNumber: '   '));
      await expectLater(
        bloc.stream,
        emits(
          const TicketDetailsState(
            status: TicketDetailsStatus.failure,
            failureType: FailureType.validation,
            failureCode: 'ticket_number_required',
          ),
        ),
      );
      expect(usecase.calls, isEmpty);
    });

    test('deduplicates concurrent identical requests while allowing switch to another ticket and rejecting stale response', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final t1Completer =
          Completer<Either<Failure, TicketDetailsLoadResult>>();
      final t2Completer =
          Completer<Either<Failure, TicketDetailsLoadResult>>();
      final t1Details = _makeDetails(ticketNumber: 'TKT-1');
      final t2Details = _makeDetails(ticketNumber: 'TKT-2');

      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) {
          if (ticketNumber == 'TKT-1') {
            return t1Completer.future;
          }
          if (ticketNumber == 'TKT-2') {
            return t2Completer.future;
          }
          throw StateError('Unexpected $ticketNumber');
        },
      );

      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      final emitted = <TicketDetailsState>[];
      final sub = bloc.stream.listen(emitted.add);
      addTearDown(sub.cancel);

      // Duplicate identical calls -> only 1 in-flight query.
      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-1'));
      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-1'));
      bloc.add(const TicketDetailsRefreshRequested());
      await Future<void>.delayed(Duration.zero);
      expect(usecase.calls.length, 1);

      // Switching to TKT-2 while TKT-1 is pending starts TKT-2 immediately.
      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-2'));
      await Future<void>.delayed(Duration.zero);
      expect(usecase.calls.length, 2);
      expect(bloc.state.ticketNumber, 'TKT-2');
      expect(bloc.state.details, isNull);

      // Latest resolves first, then older TKT-1 resolves late -> rejected.
      t2Completer.complete(
        Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(t2Details),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      t1Completer.complete(
        Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(t1Details),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, TicketDetailsStatus.loaded);
      expect(bloc.state.details, t2Details);
      expect(
        emitted.any((s) => s.details?.ticketNumber == 'TKT-1'),
        isFalse,
      );
    });

    test('clears previous ticket details immediately when starting a different ticket', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final t1Details = _makeDetails(ticketNumber: 'TKT-1');
      final t2Completer =
          Completer<Either<Failure, TicketDetailsLoadResult>>();
      final t2Details = _makeDetails(ticketNumber: 'TKT-2');

      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async {
          if (ticketNumber == 'TKT-1') {
            return Right<Failure, TicketDetailsLoadResult>(
              TicketDetailsLoadResult.found(t1Details),
            );
          }
          return t2Completer.future;
        },
      );

      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-1'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.details, t1Details);

      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-2'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketDetailsStatus.loading);
      expect(bloc.state.details, isNull);

      t2Completer.complete(
        Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(t2Details),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.details, t2Details);
    });
  });

  group('TicketDetailsBloc - Session Isolation & Guest Security', () {
    test('session transitions clear details immediately across User A -> Guest, expiry, and User A -> User B', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: true),
        emitStream: false,
      );
      final userADetails = _makeDetails(ticketNumber: 'TKT-A-OWNED');
      final delayedACompleter =
          Completer<Either<Failure, TicketDetailsLoadResult>>();
      final userBCompleter =
          Completer<Either<Failure, TicketDetailsLoadResult>>();
      var userACalls = 0;

      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async {
          if (sessionUserId == 'user_a') {
            userACalls++;
            if (userACalls == 1) {
              return Right<Failure, TicketDetailsLoadResult>(
                TicketDetailsLoadResult.found(userADetails),
              );
            }
            return delayedACompleter.future;
          }
          if (sessionUserId == 'user_b') {
            return userBCompleter.future;
          }
          throw StateError('Unexpected session $sessionUserId');
        },
      );

      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-A-OWNED'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketDetailsStatus.loaded);
      expect(bloc.state.details, userADetails);

      // Logout (User A -> Guest) clears everything cleanly.
      setSession(const SessionState.guest());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketDetailsStatus.unauthenticated);
      expect(bloc.state.details, isNull);
      expect(bloc.state.ticketNumber, isNull);

      // Refresh after logout remains unauthenticated without querying repository.
      final callsBeforeRefresh = usecase.calls.length;
      bloc.add(const TicketDetailsRefreshRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketDetailsStatus.unauthenticated);
      expect(usecase.calls.length, callsBeforeRefresh);

      // Re-login as User A, start async refresh, then switch to User B mid-flight.
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: true),
      );
      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-A-OWNED'));
      await Future<void>.delayed(Duration.zero);

      setSession(
        const SessionState.authenticated(userId: 'user_b', isPersistent: false),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketDetailsStatus.loading);
      expect(bloc.state.details, isNull);

      // Delayed User A response arrives after User B switch -> REJECTED!
      delayedACompleter.complete(
        Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(userADetails),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketDetailsStatus.loading);
      expect(bloc.state.details, isNull);

      // User B resolves notFound for User A's ticket.
      userBCompleter.complete(
        const Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.notFound(),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketDetailsStatus.notFound);
      expect(bloc.state.details, isNull);

      // Expired session clears everything immediately.
      setSession(const SessionState.guest(showSessionExpiredNotice: true));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketDetailsStatus.unauthenticated);
      expect(bloc.state.details, isNull);
    });

    test('startup session restoration loads pending authenticated ticket automatically', () async {
      setSession(const SessionState.initial(), emitStream: false);
      final details = _makeDetails(ticketNumber: 'TKT-RESTORED');
      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async {
          expect(sessionUserId, 'user_restored');
          return Right<Failure, TicketDetailsLoadResult>(
            TicketDetailsLoadResult.found(details),
          );
        },
      );

      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-RESTORED'));
      await expectLater(
        bloc.stream,
        emits(const TicketDetailsState.unauthenticated()),
      );
      expect(usecase.calls, isEmpty);

      setSession(
        const SessionState.authenticated(
          userId: 'user_restored',
          isPersistent: true,
        ),
      );
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketDetailsState>[
          const TicketDetailsState(
            status: TicketDetailsStatus.loading,
            ticketNumber: 'TKT-RESTORED',
          ),
          TicketDetailsState(
            status: TicketDetailsStatus.loaded,
            ticketNumber: 'TKT-RESTORED',
            details: details,
          ),
        ]),
      );
    });

    test('guest verification requires mobile, hides email & mobile in state/logs, and clears guest context on login', () async {
      setSession(const SessionState.guest(), emitStream: false);
      final guestDetails = _makeDetails(
        ticketNumber: 'TKT-GUEST-1',
        holderEmail: null,
      );
      final authDetails = _makeDetails(
        ticketNumber: 'TKT-GUEST-1',
        holderEmail: 'owner@example.com',
      );

      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) async {
          if (sessionUserId == null) {
            if (guestMobile == 'bad') {
              return const Left<Failure, TicketDetailsLoadResult>(
                Failure(type: FailureType.validation, code: 'mobile_invalid'),
              );
            }
            return Right<Failure, TicketDetailsLoadResult>(
              TicketDetailsLoadResult.found(guestDetails),
            );
          }
          expect(guestMobile, isNull);
          return Right<Failure, TicketDetailsLoadResult>(
            TicketDetailsLoadResult.found(authDetails),
          );
        },
      );

      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      // Unauthenticated without guestMobile fails closed without querying.
      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-GUEST-1'));
      await expectLater(
        bloc.stream,
        emits(const TicketDetailsState.unauthenticated()),
      );
      expect(usecase.calls, isEmpty);

      // Invalid guest mobile -> safe failure without leaking mobile in state/logs.
      const startInvalid = TicketDetailsStarted(
        ticketNumber: 'TKT-GUEST-1',
        guestMobile: 'bad',
      );
      expect(startInvalid.toString(), isNot(contains('bad')));
      bloc.add(startInvalid);
      await expectLater(
        bloc.stream,
        emitsInOrder(<TicketDetailsState>[
          const TicketDetailsState(
            status: TicketDetailsStatus.loading,
            ticketNumber: 'TKT-GUEST-1',
          ),
          const TicketDetailsState(
            status: TicketDetailsStatus.failure,
            ticketNumber: 'TKT-GUEST-1',
            failureType: FailureType.validation,
            failureCode: 'mobile_invalid',
          ),
        ]),
      );

      // Valid guest verification loads details with holderEmail == null and no mobile in state.
      const validStart = TicketDetailsStarted(
        ticketNumber: 'TKT-GUEST-1',
        guestMobile: '+8801711223344',
      );
      expect(validStart.toString(), isNot(contains('01711223344')));
      bloc.add(validStart);
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketDetailsStatus.loaded);
      expect(bloc.state.details?.holderEmail, isNull);
      expect(bloc.state.toString(), isNot(contains('01711223344')));

      // Guest -> Authenticated user A clears guest context and reloads cleanly as User A.
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, TicketDetailsStatus.loaded);
      expect(bloc.state.details?.holderEmail, 'owner@example.com');
      expect(usecase.calls.last.guestMobile, isNull);
    });

    test('cancels SessionBloc subscription on close and prevents post-close emissions', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final completer = Completer<Either<Failure, TicketDetailsLoadResult>>();
      final usecase = _FakeLoadTicketDetailsUsecase(
        sessionBloc,
        ({
          required sessionUserId,
          required ticketNumber,
          required guestMobile,
          required languageCode,
        }) => completer.future,
      );

      final bloc = TicketDetailsBloc(usecase, sessionBloc);
      expect(sessionController.hasListener, isTrue);

      final emitted = <TicketDetailsState>[];
      final sub = bloc.stream.listen(emitted.add);
      addTearDown(sub.cancel);

      bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-CLOSE'));
      await Future<void>.delayed(Duration.zero);
      await bloc.close();
      expect(sessionController.hasListener, isFalse);

      completer.complete(
        Right<Failure, TicketDetailsLoadResult>(
          TicketDetailsLoadResult.found(_makeDetails(ticketNumber: 'TKT-CLOSE')),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        emitted.where((s) => s.status == TicketDetailsStatus.loaded),
        isEmpty,
      );
      expect(bloc.state.languageCode, AppConstants.defaultLanguageCode);
    });
  });

  group('TicketDetailsBloc - Tracking Eligibility Integration', () {
    test(
      'populates isTrackingEligible via ICheckTrackingEligibilityUsecase for eligible owner and verified guest, and hides for ineligible',
      () async {
        setSession(
          const SessionState.authenticated(userId: 'user_a', isPersistent: false),
          emitStream: false,
        );
        final detailsUsecase = _FakeLoadTicketDetailsUsecase(
          sessionBloc,
          ({
            required sessionUserId,
            required ticketNumber,
            required guestMobile,
            required languageCode,
          }) async => Right<Failure, TicketDetailsLoadResult>(
            TicketDetailsLoadResult.found(_makeDetails(ticketNumber: ticketNumber)),
          ),
        );
        final trackingEligUsecase = _FakeCheckTrackingEligibilityUsecase(({
          required ticketNumber,
          guestMobile,
        }) async {
          if (ticketNumber == 'TKT-INELIG') {
            return const Right<Failure, JourneyTrackingEligibilityResult>(
              JourneyTrackingEligibilityResult.ineligible(
                TrackingIneligibilityReason.ticketCancelled,
              ),
            );
          }
          return Right<Failure, JourneyTrackingEligibilityResult>(
            JourneyTrackingEligibilityResult.eligible(
              isGuestReadOnly: guestMobile != null,
            ),
          );
        });

        final bloc = TicketDetailsBloc(
          detailsUsecase,
          sessionBloc,
          checkTrackingEligibilityUsecase: trackingEligUsecase,
        );
        addTearDown(bloc.close);

        bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-ELIG'));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.status, TicketDetailsStatus.loaded);
        expect(bloc.state.isTrackingEligible, isTrue);

        bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-INELIG'));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.status, TicketDetailsStatus.loaded);
        expect(bloc.state.isTrackingEligible, isFalse);

        // Verified guest gets isTrackingEligible == true without exposing mobile.
        setSession(const SessionState.guest());
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          const TicketDetailsStarted(
            ticketNumber: 'TKT-GUEST-TRK',
            guestMobile: '+8801711223344',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.status, TicketDetailsStatus.loaded);
        expect(bloc.state.isTrackingEligible, isTrue);
        expect(bloc.state.toString(), isNot(contains('01711223344')));
      },
    );

    test(
      'fails closed to unauthenticated if tracking eligibility returns unauthorized',
      () async {
        setSession(
          const SessionState.authenticated(userId: 'user_a', isPersistent: false),
          emitStream: false,
        );
        final detailsUsecase = _FakeLoadTicketDetailsUsecase(
          sessionBloc,
          ({
            required sessionUserId,
            required ticketNumber,
            required guestMobile,
            required languageCode,
          }) async => Right<Failure, TicketDetailsLoadResult>(
            TicketDetailsLoadResult.found(_makeDetails(ticketNumber: ticketNumber)),
          ),
        );
        final trackingEligUsecase = _FakeCheckTrackingEligibilityUsecase(({
          required ticketNumber,
          guestMobile,
        }) async => const Left<Failure, JourneyTrackingEligibilityResult>(
          Failure(type: FailureType.unauthorized, code: 'auth_required'),
        ));

        final bloc = TicketDetailsBloc(
          detailsUsecase,
          sessionBloc,
          checkTrackingEligibilityUsecase: trackingEligUsecase,
        );
        addTearDown(bloc.close);

        bloc.add(const TicketDetailsStarted(ticketNumber: 'TKT-UNAUTH'));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.status, TicketDetailsStatus.unauthenticated);
        expect(bloc.state.details, isNull);
      },
    );
  });
}
