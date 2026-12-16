import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/i_load_booking_history_usecase.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockSessionBloc extends Mock implements SessionBloc {}

class _FakeLoadBookingHistoryUsecase implements ILoadBookingHistoryUsecase {
  _FakeLoadBookingHistoryUsecase(this._sessionBloc, this.handler);

  final SessionBloc _sessionBloc;
  final Future<Either<Failure, BookingHistoryLoadResult>> Function({
    required String? sessionUserId,
    required BookingHistoryFilter filter,
    required String languageCode,
  })
  handler;

  final List<
    ({String? userId, BookingHistoryFilter filter, String languageCode})
  >
  calls =
      <
        ({String? userId, BookingHistoryFilter filter, String languageCode})
      >[];

  @override
  Future<Either<Failure, BookingHistoryLoadResult>> call({
    required BookingHistoryFilter filter,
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

BookingHistoryEntryEntity _makeEntry({
  required String bookingNumber,
  BookingHistoryCategory category = BookingHistoryCategory.upcoming,
  BookingStatus bookingStatus = BookingStatus.confirmed,
  BookingHistoryTicketFlexSummaryEntity? flexSummary,
}) {
  final now = DateTime.utc(2026, 12, 16, 12, 0);
  return BookingHistoryEntryEntity(
    bookingNumber: bookingNumber,
    primaryTicketNumber: 'TKT-$bookingNumber',
    primaryTicketStatus: category == BookingHistoryCategory.ticketFlex
        ? TicketStatus.revokedExchanged
        : TicketStatus.issued,
    ownedTicketCount: 1,
    bookingType: BookingType.direct,
    bookingStatus: bookingStatus,
    bookingPaymentStatus: BookingPaymentStatus.paid,
    paymentMethod: DemoPaymentMethod.mobileBanking,
    paymentAttemptStatus: DemoPaymentAttemptStatus.success,
    totalAmountMinor: 85000,
    createdAt: now,
    legs: <BookingHistoryLegEntity>[
      BookingHistoryLegEntity(
        legOrder: 1,
        originName: 'Dhaka',
        destinationName: 'Sylhet',
        operatorName: 'Demo Express',
        busName: 'Green Coach',
        busType: 'ac_business',
        departureAt: now.add(const Duration(hours: 4)),
        arrivalAt: now.add(const Duration(hours: 9)),
        seatNumbers: const <String>['A1'],
      ),
    ],
    category: category,
    ticketFlexSummary: flexSummary,
  );
}

void main() {
  late _MockSessionBloc sessionBloc;
  late StreamController<SessionState> sessionController;

  setUp(() {
    sessionBloc = _MockSessionBloc();
    sessionController = StreamController<SessionState>.broadcast();
  });

  tearDown(() async {
    await sessionController.close();
  });

  void setSession(SessionState state, {bool emitStream = true}) {
    when(() => sessionBloc.state).thenReturn(state);
    when(() => sessionBloc.stream).thenAnswer((_) => sessionController.stream);
    if (emitStream && !sessionController.isClosed) {
      sessionController.add(state);
    }
  }

  group('BookingHistoryBloc - Basic & Filter Lifecycle', () {
    test('initial state defaults to initial, All filter, and default language', () {
      setSession(const SessionState.guest(), emitStream: false);
      final usecase = _FakeLoadBookingHistoryUsecase(
        sessionBloc,
        ({required sessionUserId, required filter, required languageCode}) async =>
            Right<Failure, BookingHistoryLoadResult>(
              BookingHistoryLoadResult(
                filter: filter,
                entries: const <BookingHistoryEntryEntity>[],
                totalBookingCount: 0,
              ),
            ),
      );

      final bloc = BookingHistoryBloc(usecase, sessionBloc);
      addTearDown(bloc.close);

      expect(bloc.state, const BookingHistoryState.initial());
      expect(bloc.state.selectedFilter, BookingHistoryFilter.all);
      expect(bloc.state.languageCode, AppConstants.defaultLanguageCode);
      expect(usecase.calls, isEmpty);
    });

    test(
      'unauthenticated and blank-userId startups stay unauthenticated without querying usecase',
      () async {
        for (final invalidSession in const <SessionState>[
          SessionState.initial(),
          SessionState.guest(),
          SessionState.authenticated(userId: '   ', isPersistent: false),
        ]) {
          setSession(invalidSession, emitStream: false);
          final usecase = _FakeLoadBookingHistoryUsecase(
            sessionBloc,
            ({
              required sessionUserId,
              required filter,
              required languageCode,
            }) async => Right<Failure, BookingHistoryLoadResult>(
              BookingHistoryLoadResult(
                filter: filter,
                entries: const <BookingHistoryEntryEntity>[],
                totalBookingCount: 0,
              ),
            ),
          );

          final bloc = BookingHistoryBloc(usecase, sessionBloc);
          bloc.add(const BookingHistoryStarted());
          await pumpEventQueue();

          expect(bloc.state.status, BookingHistoryStatus.unauthenticated);
          expect(bloc.state.entries, isEmpty);
          expect(usecase.calls, isEmpty);
          await bloc.close();
        }
      },
    );

    test(
      'loads all 5 filters (All, Upcoming, Completed, Cancelled, Ticket Flex), distinguishes empty from failure, retries, refreshes, and updates locale',
      () async {
        setSession(
          const SessionState.authenticated(
            userId: 'user_a',
            isPersistent: false,
          ),
          emitStream: false,
        );

        final upcomingEntry = _makeEntry(
          bookingNumber: 'JN-UP',
          flexSummary: const BookingHistoryTicketFlexSummaryEntity(
            status: TicketFlexStatus.pending,
            hasCompletedHistory: false,
            isSenderSide: true,
            isReceiverSide: false,
          ),
        );
        final completedEntry = _makeEntry(
          bookingNumber: 'JN-COMP',
          category: BookingHistoryCategory.completed,
        );
        final flexEntry = _makeEntry(
          bookingNumber: 'JN-FLEX',
          category: BookingHistoryCategory.ticketFlex,
          flexSummary: const BookingHistoryTicketFlexSummaryEntity(
            status: TicketFlexStatus.completed,
            hasCompletedHistory: true,
            isSenderSide: true,
            isReceiverSide: false,
          ),
        );

        var failCancelled = true;

        final usecase = _FakeLoadBookingHistoryUsecase(
          sessionBloc,
          ({
            required sessionUserId,
            required filter,
            required languageCode,
          }) async {
            switch (filter) {
              case BookingHistoryFilter.all:
                return Right<Failure, BookingHistoryLoadResult>(
                  BookingHistoryLoadResult(
                    filter: filter,
                    entries: <BookingHistoryEntryEntity>[
                      upcomingEntry,
                      completedEntry,
                      flexEntry,
                    ],
                    totalBookingCount: 3,
                  ),
                );
              case BookingHistoryFilter.upcoming:
                return Right<Failure, BookingHistoryLoadResult>(
                  BookingHistoryLoadResult(
                    filter: filter,
                    entries: <BookingHistoryEntryEntity>[upcomingEntry],
                    totalBookingCount: 3,
                  ),
                );
              case BookingHistoryFilter.completed:
                return Right<Failure, BookingHistoryLoadResult>(
                  BookingHistoryLoadResult(
                    filter: filter,
                    entries: <BookingHistoryEntryEntity>[completedEntry],
                    totalBookingCount: 3,
                  ),
                );
              case BookingHistoryFilter.cancelled:
                if (failCancelled) {
                  return const Left<Failure, BookingHistoryLoadResult>(
                    Failure(type: FailureType.database, code: 'db_fail'),
                  );
                }
                return const Right<Failure, BookingHistoryLoadResult>(
                  BookingHistoryLoadResult(
                    filter: BookingHistoryFilter.cancelled,
                    entries: <BookingHistoryEntryEntity>[],
                    totalBookingCount: 3,
                  ),
                );
              case BookingHistoryFilter.ticketFlex:
                return Right<Failure, BookingHistoryLoadResult>(
                  BookingHistoryLoadResult(
                    filter: filter,
                    entries: <BookingHistoryEntryEntity>[
                      upcomingEntry,
                      flexEntry,
                    ],
                    totalBookingCount: 3,
                  ),
                );
            }
          },
        );

        final bloc = BookingHistoryBloc(usecase, sessionBloc);
        addTearDown(bloc.close);

        // Initial load -> All
        bloc.add(const BookingHistoryStarted());
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.loaded);
        expect(bloc.state.selectedFilter, BookingHistoryFilter.all);
        expect(bloc.state.entries.length, 3);
        expect(bloc.state.totalBookingCount, 3);

        // Duplicate filter change to same loaded filter should not re-query.
        bloc.add(const BookingHistoryFilterChanged(BookingHistoryFilter.all));
        await pumpEventQueue();
        expect(usecase.calls.length, 1);

        // Upcoming
        bloc.add(
          const BookingHistoryFilterChanged(BookingHistoryFilter.upcoming),
        );
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.loaded);
        expect(bloc.state.entries.single.bookingNumber, 'JN-UP');

        // Completed
        bloc.add(
          const BookingHistoryFilterChanged(BookingHistoryFilter.completed),
        );
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.loaded);
        expect(bloc.state.entries.single.bookingNumber, 'JN-COMP');

        // Cancelled -> failure clears previous entries!
        bloc.add(
          const BookingHistoryFilterChanged(BookingHistoryFilter.cancelled),
        );
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.failure);
        expect(bloc.state.entries, isEmpty);
        expect(bloc.state.failureType, FailureType.database);
        expect(bloc.state.canRetry, isTrue);

        // Retry -> empty (distinct from failure, preserves Cancelled filter)
        failCancelled = false;
        bloc.add(const BookingHistoryRetryRequested());
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.empty);
        expect(bloc.state.selectedFilter, BookingHistoryFilter.cancelled);
        expect(bloc.state.totalBookingCount, 3);

        // Ticket Flex filter includes pending upcoming + completed revoked
        bloc.add(
          const BookingHistoryFilterChanged(BookingHistoryFilter.ticketFlex),
        );
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.loaded);
        expect(
          bloc.state.entries.map((e) => e.bookingNumber).toList(),
          const <String>['JN-UP', 'JN-FLEX'],
        );

        // Locale change preserves selectedFilter & refreshes
        bloc.add(const BookingHistoryLocaleChanged('bn'));
        await pumpEventQueue();
        expect(bloc.state.selectedFilter, BookingHistoryFilter.ticketFlex);
        expect(bloc.state.languageCode, 'bn');

        // Explicit Refresh preserves selectedFilter & language
        bloc.add(const BookingHistoryRefreshRequested());
        await pumpEventQueue();
        expect(bloc.state.selectedFilter, BookingHistoryFilter.ticketFlex);
        expect(bloc.state.languageCode, 'bn');
      },
    );
  });

  group('BookingHistoryBloc - Session Isolation', () {
    test(
      'handles initial -> authenticated restoration, User A -> User B, User A -> Guest/Logout, and session expiry cleanly',
      () async {
        setSession(const SessionState.initial(), emitStream: false);
        final usecase = _FakeLoadBookingHistoryUsecase(
          sessionBloc,
          ({
            required sessionUserId,
            required filter,
            required languageCode,
          }) async {
            if (sessionUserId == 'user_a') {
              return Right<Failure, BookingHistoryLoadResult>(
                BookingHistoryLoadResult(
                  filter: filter,
                  entries: <BookingHistoryEntryEntity>[
                    _makeEntry(bookingNumber: 'JN-ALICE'),
                  ],
                  totalBookingCount: 1,
                ),
              );
            }
            if (sessionUserId == 'user_b') {
              return Right<Failure, BookingHistoryLoadResult>(
                BookingHistoryLoadResult(
                  filter: filter,
                  entries: <BookingHistoryEntryEntity>[
                    _makeEntry(bookingNumber: 'JN-BOB'),
                  ],
                  totalBookingCount: 1,
                ),
              );
            }
            return const Left<Failure, BookingHistoryLoadResult>(
              Failure(type: FailureType.unauthorized, code: 'auth_required'),
            );
          },
        );

        final bloc = BookingHistoryBloc(usecase, sessionBloc);
        addTearDown(bloc.close);

        // Startup while initial -> unauthenticated without querying DB
        bloc.add(const BookingHistoryStarted());
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.unauthenticated);
        expect(usecase.calls, isEmpty);

        // Session restores User A -> automatically loads User A
        setSession(
          const SessionState.authenticated(
            userId: 'user_a',
            isPersistent: true,
          ),
        );
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.loaded);
        expect(bloc.state.entries.single.bookingNumber, 'JN-ALICE');

        // User A switches filter to Upcoming, then User B logs in -> resets to All and loads ONLY User B
        bloc.add(
          const BookingHistoryFilterChanged(BookingHistoryFilter.upcoming),
        );
        await pumpEventQueue();
        expect(bloc.state.selectedFilter, BookingHistoryFilter.upcoming);

        setSession(
          const SessionState.authenticated(
            userId: 'user_b',
            isPersistent: false,
          ),
        );
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.loaded);
        expect(bloc.state.selectedFilter, BookingHistoryFilter.all);
        expect(bloc.state.entries.single.bookingNumber, 'JN-BOB');

        // Session expires -> immediately clears User B entries
        setSession(const SessionState.guest(showSessionExpiredNotice: true));
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.unauthenticated);
        expect(bloc.state.entries, isEmpty);
        expect(bloc.state.totalBookingCount, 0);

        // Guest cannot reload via FilterChanged or Refresh
        bloc.add(
          const BookingHistoryFilterChanged(BookingHistoryFilter.completed),
        );
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.unauthenticated);
        expect(bloc.state.entries, isEmpty);
      },
    );

    test(
      'rejects stale User A delayed response arriving after User B login or logout',
      () async {
        setSession(
          const SessionState.authenticated(
            userId: 'user_a',
            isPersistent: false,
          ),
          emitStream: false,
        );
        final userACompleter =
            Completer<Either<Failure, BookingHistoryLoadResult>>();
        final usecase = _FakeLoadBookingHistoryUsecase(
          sessionBloc,
          ({
            required sessionUserId,
            required filter,
            required languageCode,
          }) {
            if (sessionUserId == 'user_a') {
              return userACompleter.future;
            }
            return Future<Either<Failure, BookingHistoryLoadResult>>.value(
              Right<Failure, BookingHistoryLoadResult>(
                BookingHistoryLoadResult(
                  filter: filter,
                  entries: <BookingHistoryEntryEntity>[
                    _makeEntry(bookingNumber: 'JN-BOB'),
                  ],
                  totalBookingCount: 1,
                ),
              ),
            );
          },
        );

        final bloc = BookingHistoryBloc(usecase, sessionBloc);
        addTearDown(bloc.close);

        bloc.add(const BookingHistoryStarted());
        await pumpEventQueue();
        expect(bloc.state.isLoading, isTrue);

        // User B logs in while User A request is still in-flight
        setSession(
          const SessionState.authenticated(
            userId: 'user_b',
            isPersistent: false,
          ),
        );
        await pumpEventQueue();
        expect(bloc.state.status, BookingHistoryStatus.loaded);
        expect(bloc.state.entries.single.bookingNumber, 'JN-BOB');

        // Late User A result arrives -> must be discarded!
        userACompleter.complete(
          Right<Failure, BookingHistoryLoadResult>(
            BookingHistoryLoadResult(
              filter: BookingHistoryFilter.all,
              entries: <BookingHistoryEntryEntity>[
                _makeEntry(bookingNumber: 'JN-ALICE-STALE'),
              ],
              totalBookingCount: 1,
            ),
          ),
        );
        await pumpEventQueue();
        expect(bloc.state.entries.single.bookingNumber, 'JN-BOB');

        // Now test logout discarding an in-flight User B refresh
        final userBCompleter =
            Completer<Either<Failure, BookingHistoryLoadResult>>();
        final usecase2 = _FakeLoadBookingHistoryUsecase(
          sessionBloc,
          ({
            required sessionUserId,
            required filter,
            required languageCode,
          }) => userBCompleter.future,
        );
        setSession(
          const SessionState.authenticated(
            userId: 'user_b',
            isPersistent: false,
          ),
          emitStream: false,
        );
        final bloc2 = BookingHistoryBloc(usecase2, sessionBloc);
        addTearDown(bloc2.close);

        bloc2.add(const BookingHistoryStarted());
        await pumpEventQueue();
        expect(bloc2.state.isLoading, isTrue);

        setSession(const SessionState.guest());
        await pumpEventQueue();
        expect(bloc2.state.status, BookingHistoryStatus.unauthenticated);

        userBCompleter.complete(
          Right<Failure, BookingHistoryLoadResult>(
            BookingHistoryLoadResult(
              filter: BookingHistoryFilter.all,
              entries: <BookingHistoryEntryEntity>[
                _makeEntry(bookingNumber: 'JN-BOB-STALE'),
              ],
              totalBookingCount: 1,
            ),
          ),
        );
        await pumpEventQueue();
        expect(bloc2.state.status, BookingHistoryStatus.unauthenticated);
        expect(bloc2.state.entries, isEmpty);
      },
    );
  });

  group('BookingHistoryBloc - Request Safety & Lifecycle', () {
    test(
      'rapid filter changes reject older response, deduplicate identical started, and cancel cleanly on close',
      () async {
        setSession(
          const SessionState.authenticated(
            userId: 'user_a',
            isPersistent: false,
          ),
          emitStream: false,
        );
        final allCompleter =
            Completer<Either<Failure, BookingHistoryLoadResult>>();
        final completedCompleter =
            Completer<Either<Failure, BookingHistoryLoadResult>>();

        final usecase = _FakeLoadBookingHistoryUsecase(
          sessionBloc,
          ({
            required sessionUserId,
            required filter,
            required languageCode,
          }) {
            if (filter == BookingHistoryFilter.all) {
              return allCompleter.future;
            }
            return completedCompleter.future;
          },
        );

        final bloc = BookingHistoryBloc(usecase, sessionBloc);
        bloc.add(const BookingHistoryStarted());
        // Duplicate concurrent identical Started should be ignored while loading
        bloc.add(const BookingHistoryStarted());
        await pumpEventQueue();
        expect(usecase.calls.length, 1);

        // Rapid filter switch while `all` is in-flight
        bloc.add(
          const BookingHistoryFilterChanged(BookingHistoryFilter.completed),
        );
        await pumpEventQueue();
        expect(usecase.calls.length, 2);

        completedCompleter.complete(
          Right<Failure, BookingHistoryLoadResult>(
            BookingHistoryLoadResult(
              filter: BookingHistoryFilter.completed,
              entries: <BookingHistoryEntryEntity>[
                _makeEntry(
                  bookingNumber: 'JN-COMP',
                  category: BookingHistoryCategory.completed,
                ),
              ],
              totalBookingCount: 2,
            ),
          ),
        );
        await pumpEventQueue();
        expect(bloc.state.selectedFilter, BookingHistoryFilter.completed);
        expect(bloc.state.entries.single.bookingNumber, 'JN-COMP');

        // Stale `all` finishes late -> must be discarded!
        allCompleter.complete(
          Right<Failure, BookingHistoryLoadResult>(
            BookingHistoryLoadResult(
              filter: BookingHistoryFilter.all,
              entries: <BookingHistoryEntryEntity>[
                _makeEntry(bookingNumber: 'JN-ALL-STALE'),
              ],
              totalBookingCount: 2,
            ),
          ),
        );
        await pumpEventQueue();
        expect(bloc.state.selectedFilter, BookingHistoryFilter.completed);
        expect(bloc.state.entries.single.bookingNumber, 'JN-COMP');

        // Closing BLoC mid-refresh prevents post-close emissions
        bloc.add(const BookingHistoryRefreshRequested());
        await pumpEventQueue();
        await bloc.close();
        expect(sessionController.hasListener, isFalse);
      },
    );
  });
}
