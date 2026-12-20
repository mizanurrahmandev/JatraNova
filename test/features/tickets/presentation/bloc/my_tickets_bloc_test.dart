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
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_my_tickets_usecase.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_lookup_guest_ticket_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_state.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/tickets_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _MockLookupGuestTicketUsecase extends Mock
    implements ILookupGuestTicketUsecase {}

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

class _FakeLoadMyTicketsUsecase implements ILoadMyTicketsUsecase {
  _FakeLoadMyTicketsUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, MyTicketsLoadResult>> Function({
    required String? sessionUserId,
    required MyTicketsFilter filter,
    required String languageCode,
  })
  handler;

  final List<({String? userId, MyTicketsFilter filter, String languageCode})>
  calls = <({String? userId, MyTicketsFilter filter, String languageCode})>[];

  @override
  Future<Either<Failure, MyTicketsLoadResult>> call({
    required MyTicketsFilter filter,
    required String languageCode,
  }) {
    final session = _sessionBloc.state;
    final resolvedUserId = session.isAuthenticated
        ? session.userId?.trim()
        : null;
    calls.add((
      userId: resolvedUserId,
      filter: filter,
      languageCode: languageCode,
    ));
    return handler(
      sessionUserId: resolvedUserId,
      filter: filter,
      languageCode: languageCode,
    );
  }
}

MyTicketSummaryEntity _makeTicket({
  required String ticketNumber,
  MyTicketCategory category = MyTicketCategory.upcoming,
  TicketStatus ticketStatus = TicketStatus.issued,
  BookingStatus bookingStatus = BookingStatus.confirmed,
}) {
  final now = DateTime.utc(2026, 12, 16, 12, 0);
  return MyTicketSummaryEntity(
    ticketNumber: ticketNumber,
    bookingNumber: 'JN-$ticketNumber',
    passengerGroupIndex: 1,
    bookingType: BookingType.direct,
    bookingStatus: bookingStatus,
    ticketStatus: ticketStatus,
    holderName: 'Passenger $ticketNumber',
    holderMobile: '01711000001',
    originalTicketPriceMinor: 85000,
    issuedAt: now,
    hasActiveQr: category == MyTicketCategory.upcoming,
    category: category,
    legs: <GuestTicketLegEntity>[
      GuestTicketLegEntity(
        legOrder: 1,
        busName: 'Demo Express',
        busType: 'non_ac',
        operatorName: 'Demo Line',
        originName: 'Dhaka',
        destinationName: 'Chattogram',
        boardingPoint: 'Gabtoli',
        dropOffPoint: 'Dampara',
        departureAt: now.add(const Duration(hours: 6)),
        arrivalAt: now.add(const Duration(hours: 12)),
        seatNumber: 'A1',
        boardingStatus: TicketLegBoardingStatus.pending,
      ),
    ],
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

  group('MyTicketsBloc - Initial Loading', () {
    test('authenticated startup loads Upcoming filter through use case', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: true),
        emitStream: false,
      );
      final ticketA = _makeTicket(ticketNumber: 'TKT-A1');
      final usecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) async {
          expect(sessionUserId, 'user_a');
          return Right<Failure, MyTicketsLoadResult>(
            MyTicketsLoadResult(
              filter: filter,
              tickets: <MyTicketSummaryEntity>[ticketA],
              totalOwnedCount: 2,
            ),
          );
        },
      );

      final bloc = MyTicketsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const MyTicketsStarted());
      await expectLater(
        bloc.stream,
        emitsInOrder(<MyTicketsState>[
          const MyTicketsState(
            status: MyTicketsStatus.loading,
            selectedFilter: MyTicketsFilter.upcoming,
          ),
          MyTicketsState(
            status: MyTicketsStatus.loaded,
            selectedFilter: MyTicketsFilter.upcoming,
            tickets: <MyTicketSummaryEntity>[ticketA],
            totalOwnedCount: 2,
          ),
        ]),
      );
      expect(usecase.calls.length, 1);
      expect(usecase.calls.single.filter, MyTicketsFilter.upcoming);
    });

    test('session restoration during startup transitions initial -> authenticated and loads Upcoming', () async {
      setSession(const SessionState.initial(), emitStream: false);
      final ticketA = _makeTicket(ticketNumber: 'TKT-RESTORED');
      final usecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) async {
          return Right<Failure, MyTicketsLoadResult>(
            MyTicketsLoadResult(
              filter: filter,
              tickets: <MyTicketSummaryEntity>[ticketA],
              totalOwnedCount: 1,
            ),
          );
        },
      );

      final bloc = MyTicketsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const MyTicketsStarted());
      await expectLater(
        bloc.stream,
        emits(const MyTicketsState.unauthenticated()),
      );
      expect(usecase.calls, isEmpty);

      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: true),
      );
      await expectLater(
        bloc.stream,
        emitsInOrder(<MyTicketsState>[
          const MyTicketsState(
            status: MyTicketsStatus.loading,
            selectedFilter: MyTicketsFilter.upcoming,
          ),
          MyTicketsState(
            status: MyTicketsStatus.loaded,
            selectedFilter: MyTicketsFilter.upcoming,
            tickets: <MyTicketSummaryEntity>[ticketA],
            totalOwnedCount: 1,
          ),
        ]),
      );
      expect(usecase.calls.single.userId, 'user_a');
    });

    test('unauthenticated or blank-userId startup fails closed without querying use case', () async {
      setSession(const SessionState.guest(), emitStream: false);
      final usecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) async =>
            throw StateError('Should not be called while guest'),
      );

      final bloc = MyTicketsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const MyTicketsStarted());
      await expectLater(
        bloc.stream,
        emits(const MyTicketsState.unauthenticated()),
      );

      // Blank userId inside an authenticated SessionState still fails closed.
      setSession(
        const SessionState.authenticated(userId: '   ', isPersistent: false),
      );
      bloc.add(const MyTicketsRefreshRequested());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, MyTicketsStatus.unauthenticated);
      expect(bloc.state.tickets, isEmpty);
      expect(usecase.calls, isEmpty);
    });
  });

  group('MyTicketsBloc - Filters, Refresh, Retry, and Stale Protection', () {
    test('loads Upcoming, Completed, and History (including empty vs failure distinction)', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final upcomingTicket = _makeTicket(ticketNumber: 'TKT-UP');
      final historyTicket = _makeTicket(
        ticketNumber: 'TKT-HIST',
        category: MyTicketCategory.history,
        ticketStatus: TicketStatus.cancelled,
      );

      final usecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) async {
          switch (filter) {
            case MyTicketsFilter.upcoming:
              return Right<Failure, MyTicketsLoadResult>(
                MyTicketsLoadResult(
                  filter: filter,
                  tickets: <MyTicketSummaryEntity>[upcomingTicket],
                  totalOwnedCount: 2,
                ),
              );
            case MyTicketsFilter.completed:
              return Right<Failure, MyTicketsLoadResult>(
                MyTicketsLoadResult(
                  filter: filter,
                  tickets: const <MyTicketSummaryEntity>[],
                  totalOwnedCount: 2,
                ),
              );
            case MyTicketsFilter.history:
              return Right<Failure, MyTicketsLoadResult>(
                MyTicketsLoadResult(
                  filter: filter,
                  tickets: <MyTicketSummaryEntity>[historyTicket],
                  totalOwnedCount: 2,
                ),
              );
          }
        },
      );

      final bloc = MyTicketsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const MyTicketsStarted());
      await expectLater(
        bloc.stream,
        emitsInOrder(<MyTicketsState>[
          const MyTicketsState(
            status: MyTicketsStatus.loading,
            selectedFilter: MyTicketsFilter.upcoming,
          ),
          MyTicketsState(
            status: MyTicketsStatus.loaded,
            selectedFilter: MyTicketsFilter.upcoming,
            tickets: <MyTicketSummaryEntity>[upcomingTicket],
            totalOwnedCount: 2,
          ),
        ]),
      );

      bloc.add(const MyTicketsFilterChanged(MyTicketsFilter.completed));
      await expectLater(
        bloc.stream,
        emitsInOrder(<MyTicketsState>[
          const MyTicketsState(
            status: MyTicketsStatus.loading,
            selectedFilter: MyTicketsFilter.completed,
          ),
          const MyTicketsState(
            status: MyTicketsStatus.empty,
            selectedFilter: MyTicketsFilter.completed,
            tickets: <MyTicketSummaryEntity>[],
            totalOwnedCount: 2,
          ),
        ]),
      );

      bloc.add(const MyTicketsFilterChanged(MyTicketsFilter.history));
      await expectLater(
        bloc.stream,
        emitsInOrder(<MyTicketsState>[
          const MyTicketsState(
            status: MyTicketsStatus.loading,
            selectedFilter: MyTicketsFilter.history,
          ),
          MyTicketsState(
            status: MyTicketsStatus.loaded,
            selectedFilter: MyTicketsFilter.history,
            tickets: <MyTicketSummaryEntity>[historyTicket],
            totalOwnedCount: 2,
          ),
        ]),
      );
    });

    test('rapid filter changes discard stale results via generation guard', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final completedCompleter =
          Completer<Either<Failure, MyTicketsLoadResult>>();
      final historyCompleter =
          Completer<Either<Failure, MyTicketsLoadResult>>();

      final completedTicket = _makeTicket(
        ticketNumber: 'TKT-COMP-STALE',
        category: MyTicketCategory.completed,
        ticketStatus: TicketStatus.used,
      );
      final historyTicket = _makeTicket(
        ticketNumber: 'TKT-HIST-FRESH',
        category: MyTicketCategory.history,
        ticketStatus: TicketStatus.cancelled,
      );

      final usecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) {
          if (filter == MyTicketsFilter.completed) {
            return completedCompleter.future;
          }
          if (filter == MyTicketsFilter.history) {
            return historyCompleter.future;
          }
          throw StateError('Unexpected filter $filter');
        },
      );

      final bloc = MyTicketsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      final emitted = <MyTicketsState>[];
      final sub = bloc.stream.listen(emitted.add);
      addTearDown(sub.cancel);

      bloc.add(const MyTicketsFilterChanged(MyTicketsFilter.completed));
      bloc.add(const MyTicketsFilterChanged(MyTicketsFilter.history));
      await Future<void>.delayed(Duration.zero);

      expect(usecase.calls.length, 2);

      // Latest request resolves first, then older request resolves late.
      historyCompleter.complete(
        Right<Failure, MyTicketsLoadResult>(
          MyTicketsLoadResult(
            filter: MyTicketsFilter.history,
            tickets: <MyTicketSummaryEntity>[historyTicket],
            totalOwnedCount: 1,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      completedCompleter.complete(
        Right<Failure, MyTicketsLoadResult>(
          MyTicketsLoadResult(
            filter: MyTicketsFilter.completed,
            tickets: <MyTicketSummaryEntity>[completedTicket],
            totalOwnedCount: 1,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, MyTicketsStatus.loaded);
      expect(bloc.state.selectedFilter, MyTicketsFilter.history);
      expect(bloc.state.tickets, <MyTicketSummaryEntity>[historyTicket]);
      expect(
        emitted.any(
          (MyTicketsState s) =>
              s.status == MyTicketsStatus.loaded &&
              s.selectedFilter == MyTicketsFilter.completed,
        ),
        isFalse,
      );
    });

    test('refresh preserves selected filter and retry recovers from failure without leaking secrets', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      var shouldFail = true;
      final historyTicket = _makeTicket(
        ticketNumber: 'TKT-HIST-1',
        category: MyTicketCategory.history,
        ticketStatus: TicketStatus.cancelled,
      );

      final usecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) async {
          if (shouldFail) {
            return const Left<Failure, MyTicketsLoadResult>(
              Failure(
                type: FailureType.database,
                code: 'database_error',
                debugMessage: 'Sensitive SQL row dump should never appear in state',
              ),
            );
          }
          return Right<Failure, MyTicketsLoadResult>(
            MyTicketsLoadResult(
              filter: filter,
              tickets: <MyTicketSummaryEntity>[historyTicket],
              totalOwnedCount: 1,
            ),
          );
        },
      );

      final bloc = MyTicketsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const MyTicketsFilterChanged(MyTicketsFilter.history));
      await expectLater(
        bloc.stream,
        emitsInOrder(<MyTicketsState>[
          const MyTicketsState(
            status: MyTicketsStatus.loading,
            selectedFilter: MyTicketsFilter.history,
          ),
          const MyTicketsState(
            status: MyTicketsStatus.failure,
            selectedFilter: MyTicketsFilter.history,
            failureType: FailureType.database,
            failureCode: 'database_error',
          ),
        ]),
      );
      expect(bloc.state.canRetry, isTrue);
      expect(
        bloc.state.toString(),
        isNot(contains('Sensitive SQL row dump')),
      );

      shouldFail = false;
      bloc.add(const MyTicketsRetryRequested());
      await expectLater(
        bloc.stream,
        emitsInOrder(<MyTicketsState>[
          const MyTicketsState(
            status: MyTicketsStatus.loading,
            selectedFilter: MyTicketsFilter.history,
          ),
          MyTicketsState(
            status: MyTicketsStatus.loaded,
            selectedFilter: MyTicketsFilter.history,
            tickets: <MyTicketSummaryEntity>[historyTicket],
            totalOwnedCount: 1,
          ),
        ]),
      );

      bloc.add(const MyTicketsRefreshRequested(languageCode: 'bn'));
      await expectLater(
        bloc.stream,
        emitsInOrder(<MyTicketsState>[
          const MyTicketsState(
            status: MyTicketsStatus.loading,
            selectedFilter: MyTicketsFilter.history,
            languageCode: 'bn',
          ),
          MyTicketsState(
            status: MyTicketsStatus.loaded,
            selectedFilter: MyTicketsFilter.history,
            languageCode: 'bn',
            tickets: <MyTicketSummaryEntity>[historyTicket],
            totalOwnedCount: 1,
          ),
        ]),
      );
      expect(usecase.calls.last.filter, MyTicketsFilter.history);
      expect(usecase.calls.last.languageCode, 'bn');
    });

    test('deduplicates concurrent identical MyTicketsStarted / Refresh requests', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final completer = Completer<Either<Failure, MyTicketsLoadResult>>();
      final usecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) =>
            completer.future,
      );

      final bloc = MyTicketsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const MyTicketsStarted());
      bloc.add(const MyTicketsStarted());
      bloc.add(const MyTicketsRefreshRequested());
      await Future<void>.delayed(Duration.zero);

      expect(usecase.calls.length, 1);
      expect(sessionListenCount, 1);

      completer.complete(
        const Right<Failure, MyTicketsLoadResult>(
          MyTicketsLoadResult(
            filter: MyTicketsFilter.upcoming,
            tickets: <MyTicketSummaryEntity>[],
            totalOwnedCount: 0,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, MyTicketsStatus.empty);
    });
  });

  group('MyTicketsBloc - Session Isolation', () {
    test('User A -> Guest / logout and expired session clear all authenticated data immediately', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: true),
        emitStream: false,
      );
      final ticketA = _makeTicket(ticketNumber: 'TKT-SECRET-A');
      final usecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) async {
          return Right<Failure, MyTicketsLoadResult>(
            MyTicketsLoadResult(
              filter: filter,
              tickets: <MyTicketSummaryEntity>[ticketA],
              totalOwnedCount: 1,
            ),
          );
        },
      );

      final bloc = MyTicketsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const MyTicketsStarted());
      await expectLater(
        bloc.stream,
        emitsInOrder(<MyTicketsState>[
          const MyTicketsState(status: MyTicketsStatus.loading),
          MyTicketsState(
            status: MyTicketsStatus.loaded,
            tickets: <MyTicketSummaryEntity>[ticketA],
            totalOwnedCount: 1,
          ),
        ]),
      );

      // Logout (User A -> Guest)
      setSession(const SessionState.guest());
      await expectLater(
        bloc.stream,
        emits(const MyTicketsState.unauthenticated()),
      );
      expect(bloc.state.tickets, isEmpty);
      expect(bloc.state.totalOwnedCount, 0);
      expect(usecase.calls.length, 1);

      // Re-login then expire session (showSessionExpiredNotice: true).
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: true),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, MyTicketsStatus.loaded);

      setSession(const SessionState.guest(showSessionExpiredNotice: true));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state, const MyTicketsState.unauthenticated());
      expect(bloc.state.tickets, isEmpty);
    });

    test('User A -> User B clears User A data BEFORE loading User B and blocks delayed User A response', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final ticketAInitial = _makeTicket(ticketNumber: 'TKT-USER-A-0');
      final delayedUserACompleter =
          Completer<Either<Failure, MyTicketsLoadResult>>();
      final userBCompleter =
          Completer<Either<Failure, MyTicketsLoadResult>>();
      final ticketALate = _makeTicket(ticketNumber: 'TKT-USER-A-LATE');
      final ticketB = _makeTicket(ticketNumber: 'TKT-USER-B-1');

      var userACallCount = 0;
      final usecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) async {
          if (sessionUserId == 'user_a') {
            userACallCount++;
            if (userACallCount == 1) {
              return Right<Failure, MyTicketsLoadResult>(
                MyTicketsLoadResult(
                  filter: filter,
                  tickets: <MyTicketSummaryEntity>[ticketAInitial],
                  totalOwnedCount: 1,
                ),
              );
            }
            return delayedUserACompleter.future;
          }
          if (sessionUserId == 'user_b') {
            return userBCompleter.future;
          }
          throw StateError('Unexpected user $sessionUserId');
        },
      );

      final bloc = MyTicketsBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      bloc.add(const MyTicketsStarted());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.tickets, <MyTicketSummaryEntity>[ticketAInitial]);

      // Start an in-flight refresh for User A.
      bloc.add(const MyTicketsFilterChanged(MyTicketsFilter.history));
      await Future<void>.delayed(Duration.zero);

      // Immediately switch session to User B before User A's refresh completes.
      final observed = <MyTicketsState>[];
      final sub = bloc.stream.listen(observed.add);
      addTearDown(sub.cancel);

      setSession(
        const SessionState.authenticated(userId: 'user_b', isPersistent: false),
      );
      await Future<void>.delayed(Duration.zero);

      // While User B is loading, state is cleared and reset to Upcoming.
      expect(bloc.state.status, MyTicketsStatus.loading);
      expect(bloc.state.selectedFilter, MyTicketsFilter.upcoming);
      expect(bloc.state.tickets, isEmpty);
      expect(bloc.state.totalOwnedCount, 0);

      // Delayed User A response arrives AFTER User B started -> MUST be rejected!
      delayedUserACompleter.complete(
        Right<Failure, MyTicketsLoadResult>(
          MyTicketsLoadResult(
            filter: MyTicketsFilter.history,
            tickets: <MyTicketSummaryEntity>[ticketALate],
            totalOwnedCount: 1,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, MyTicketsStatus.loading);
      expect(bloc.state.tickets, isEmpty);

      // User B resolves -> only User B tickets are published.
      userBCompleter.complete(
        Right<Failure, MyTicketsLoadResult>(
          MyTicketsLoadResult(
            filter: MyTicketsFilter.upcoming,
            tickets: <MyTicketSummaryEntity>[ticketB],
            totalOwnedCount: 1,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, MyTicketsStatus.loaded);
      expect(bloc.state.tickets, <MyTicketSummaryEntity>[ticketB]);
      expect(
        observed.any(
          (MyTicketsState s) =>
              s.tickets.any((t) => t.ticketNumber.contains('USER-A')),
        ),
        isFalse,
      );
    });

    test('guest lookup results in TicketsBloc never appear in MyTicketsState across login/logout', () async {
      setSession(const SessionState.guest(), emitStream: false);
      final guestTicket = GuestTicketEntity(
        ticketNumber: 'JTN-GUEST-LOOKUP-999',
        bookingNumber: 'JN-G-999',
        bookingType: BookingType.direct,
        bookingStatus: BookingStatus.confirmed,
        ticketStatus: TicketStatus.issued,
        holderName: 'Guest Only',
        holderMobile: '01711000999',
        originalTicketPriceMinor: 50000,
        issuedAt: DateTime.utc(2026, 12, 16),
        hasActiveQrToken: true,
        legs: <GuestTicketLegEntity>[
          GuestTicketLegEntity(
            legOrder: 1,
            busName: 'Guest Bus',
            busType: 'non_ac',
            operatorName: 'Demo Op',
            originName: 'Dhaka',
            destinationName: 'Sylhet',
            boardingPoint: 'Gabtoli',
            dropOffPoint: 'Sylhet',
            departureAt: DateTime.utc(2026, 12, 18, 9),
            arrivalAt: DateTime.utc(2026, 12, 18, 15),
            seatNumber: 'C1',
            boardingStatus: TicketLegBoardingStatus.pending,
          ),
        ],
      );
      final guestUsecase = _MockLookupGuestTicketUsecase();
      when(
        () => guestUsecase(
          ticketNumber: 'JTN-GUEST-LOOKUP-999',
          mobileNumber: '01711000999',
          languageCode: 'en',
        ),
      ).thenAnswer(
        (_) async => Right<Failure, GuestTicketLookupResult>(
          GuestTicketLookupResult.found(guestTicket),
        ),
      );

      final userTicket = _makeTicket(ticketNumber: 'TKT-AUTH-ONLY');
      final myTicketsUsecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) async {
          return Right<Failure, MyTicketsLoadResult>(
            MyTicketsLoadResult(
              filter: filter,
              tickets: <MyTicketSummaryEntity>[userTicket],
              totalOwnedCount: 1,
            ),
          );
        },
      );

      final ticketsBloc = TicketsBloc(guestUsecase, sessionBloc);
      final myTicketsBloc = MyTicketsBloc(myTicketsUsecase, sessionBloc);
      addTearDown(ticketsBloc.close);
      addTearDown(myTicketsBloc.close);

      // Guest looks up a ticket while MyTicketsBloc starts as unauthenticated.
      myTicketsBloc.add(const MyTicketsStarted());
      ticketsBloc.add(
        const GuestTicketLookupSubmitted(
          ticketNumber: 'JTN-GUEST-LOOKUP-999',
          mobileNumber: '01711000999',
          languageCode: 'en',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(ticketsBloc.state.status, TicketsLookupStatus.found);
      expect(myTicketsBloc.state.status, MyTicketsStatus.unauthenticated);
      expect(myTicketsBloc.state.tickets, isEmpty);

      // Switching Guest -> Authenticated clears guest lookup AND loads only User A tickets.
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
      );
      await Future<void>.delayed(Duration.zero);

      expect(ticketsBloc.state, const TicketsState.initial());
      expect(ticketsBloc.state.ticket, isNull);
      expect(myTicketsBloc.state.status, MyTicketsStatus.loaded);
      expect(
        myTicketsBloc.state.tickets.map((t) => t.ticketNumber).toList(),
        <String>['TKT-AUTH-ONLY'],
      );

      // Logout clears both blocs cleanly.
      setSession(const SessionState.guest());
      await Future<void>.delayed(Duration.zero);

      expect(ticketsBloc.state, const TicketsState.initial());
      expect(myTicketsBloc.state, const MyTicketsState.unauthenticated());
      expect(myTicketsBloc.state.tickets, isEmpty);
    });
  });

  group('MyTicketsBloc - Lifecycle & Subscription Hygiene', () {
    test('cancels SessionBloc subscription on close and blocks post-close emissions', () async {
      setSession(
        const SessionState.authenticated(userId: 'user_a', isPersistent: false),
        emitStream: false,
      );
      final completer = Completer<Either<Failure, MyTicketsLoadResult>>();
      final usecase = _FakeLoadMyTicketsUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) =>
            completer.future,
      );

      final bloc = MyTicketsBloc(usecase, sessionBloc);
      expect(sessionController.hasListener, isTrue);
      expect(sessionListenCount, 1);

      final emitted = <MyTicketsState>[];
      final sub = bloc.stream.listen(emitted.add);
      addTearDown(sub.cancel);

      bloc.add(const MyTicketsStarted());
      bloc.add(const MyTicketsRefreshRequested());
      await Future<void>.delayed(Duration.zero);
      expect(sessionListenCount, 1);

      await bloc.close();
      expect(sessionController.hasListener, isFalse);

      // Resolving the delayed request after close produces zero emissions.
      completer.complete(
        Right<Failure, MyTicketsLoadResult>(
          MyTicketsLoadResult(
            filter: MyTicketsFilter.upcoming,
            tickets: <MyTicketSummaryEntity>[
              _makeTicket(ticketNumber: 'TKT-AFTER-CLOSE'),
            ],
            totalOwnedCount: 1,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(
        emitted.where((s) => s.status == MyTicketsStatus.loaded),
        isEmpty,
      );
      expect(
        bloc.state.languageCode,
        AppConstants.defaultLanguageCode,
      );
    });
  });

  group('MyTicketsBloc & TicketsBloc - Tracking Eligibility Integration', () {
    test(
      'MyTicketsBloc populates trackableTicketNumbers per ticket and clears on logout',
      () async {
        setSession(
          const SessionState.authenticated(userId: 'user_a', isPersistent: false),
          emitStream: false,
        );
        final loadUsecase = _FakeLoadMyTicketsUsecase(
          sessionBloc,
          ({required sessionUserId, required filter, required languageCode}) async =>
              Right<Failure, MyTicketsLoadResult>(
                MyTicketsLoadResult(
                  filter: filter,
                  tickets: <MyTicketSummaryEntity>[
                    _makeTicket(ticketNumber: 'TKT-ELIG-1'),
                    _makeTicket(
                      ticketNumber: 'TKT-CXL-2',
                      category: MyTicketCategory.history,
                      ticketStatus: TicketStatus.cancelled,
                    ),
                  ],
                  totalOwnedCount: 2,
                ),
              ),
        );
        final trackingEligUsecase = _FakeCheckTrackingEligibilityUsecase(({
          required ticketNumber,
          guestMobile,
        }) async {
          if (ticketNumber == 'TKT-ELIG-1') {
            return const Right<Failure, JourneyTrackingEligibilityResult>(
              JourneyTrackingEligibilityResult.eligible(isGuestReadOnly: false),
            );
          }
          return const Right<Failure, JourneyTrackingEligibilityResult>(
            JourneyTrackingEligibilityResult.ineligible(
              TrackingIneligibilityReason.ticketCancelled,
            ),
          );
        });

        final bloc = MyTicketsBloc(
          loadUsecase,
          sessionBloc,
          checkTrackingEligibilityUsecase: trackingEligUsecase,
        );
        addTearDown(bloc.close);

        bloc.add(const MyTicketsStarted());
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.status, MyTicketsStatus.loaded);
        expect(
          bloc.state.trackableTicketNumbers,
          const <String>{'TKT-ELIG-1'},
        );

        setSession(const SessionState.guest());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.status, MyTicketsStatus.unauthenticated);
        expect(bloc.state.trackableTicketNumbers, isEmpty);
      },
    );

    test(
      'TicketsBloc resolves guest isTrackingEligible on lookup and locale refresh',
      () async {
        setSession(const SessionState.guest(), emitStream: false);
        final mockLookup = _MockLookupGuestTicketUsecase();
        final trackingEligUsecase = _FakeCheckTrackingEligibilityUsecase(({
          required ticketNumber,
          guestMobile,
        }) async {
          return Right<Failure, JourneyTrackingEligibilityResult>(
            JourneyTrackingEligibilityResult.eligible(
              isGuestReadOnly: guestMobile != null,
            ),
          );
        });

        final now = DateTime.utc(2026, 12, 16, 12, 0);
        final guestTicket = GuestTicketEntity(
          ticketNumber: 'TKT-GST-1',
          bookingNumber: 'JN-GST-1',
          bookingType: BookingType.direct,
          bookingStatus: BookingStatus.confirmed,
          ticketStatus: TicketStatus.issued,
          holderName: 'Guest User',
          holderMobile: '+8801711000001',
          originalTicketPriceMinor: 85000,
          issuedAt: now,
          hasActiveQrToken: true,
          legs: <GuestTicketLegEntity>[
            GuestTicketLegEntity(
              legOrder: 1,
              busName: 'Demo Express',
              busType: 'non_ac',
              operatorName: 'Demo Line',
              originName: 'Dhaka',
              destinationName: 'Rajshahi',
              boardingPoint: 'Gabtoli',
              dropOffPoint: 'Shiroil',
              departureAt: now.add(const Duration(hours: 4)),
              arrivalAt: now.add(const Duration(hours: 9)),
              seatNumber: 'A1',
              boardingStatus: TicketLegBoardingStatus.pending,
            ),
          ],
        );

        when(
          () => mockLookup(
            ticketNumber: 'TKT-GST-1',
            mobileNumber: '01711000001',
            languageCode: any(named: 'languageCode'),
          ),
        ).thenAnswer(
          (_) async => Right<Failure, GuestTicketLookupResult>(
            GuestTicketLookupResult.found(guestTicket),
          ),
        );

        final bloc = TicketsBloc(
          mockLookup,
          sessionBloc,
          checkTrackingEligibilityUsecase: trackingEligUsecase,
        );
        addTearDown(bloc.close);

        bloc.add(
          const GuestTicketLookupSubmitted(
            ticketNumber: 'TKT-GST-1',
            mobileNumber: '01711000001',
            languageCode: 'en',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.status, TicketsLookupStatus.found);
        expect(bloc.state.isTrackingEligible, isTrue);

        bloc.add(const GuestTicketLocaleRefreshed('bn'));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.status, TicketsLookupStatus.found);
        expect(bloc.state.isTrackingEligible, isTrue);
      },
    );
  });
}
