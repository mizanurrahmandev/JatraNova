import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/load_my_tickets_usecase_impl.dart';
import 'package:mocktail/mocktail.dart';

class _MockTicketsRepository extends Mock implements ITicketsRepository {}

class _MockSessionBloc extends Mock implements SessionBloc {}

void main() {
  setUpAll(() {
    registerFallbackValue(MyTicketsFilter.upcoming);
  });

  late _MockTicketsRepository repository;
  late _MockSessionBloc sessionBloc;
  const fixedNowMs = 1797400000000;

  setUp(() {
    repository = _MockTicketsRepository();
    sessionBloc = _MockSessionBloc();
  });

  group('LoadMyTicketsUsecaseImpl', () {
    test('fails closed with unauthorized when session is guest, initial, or has blank userId', () async {
      final usecase = LoadMyTicketsUsecaseImpl.withClock(
        repository,
        sessionBloc,
        () => fixedNowMs,
      );

      for (final state in const <SessionState>[
        SessionState(status: SessionStatus.initial),
        SessionState(status: SessionStatus.guest),
        SessionState(status: SessionStatus.authenticated, userId: null),
        SessionState(status: SessionStatus.authenticated, userId: '   '),
      ]) {
        when(() => sessionBloc.state).thenReturn(state);

        final res = await usecase(
          filter: MyTicketsFilter.upcoming,
          languageCode: 'en',
        );

        expect(
          res,
          const Left<Failure, MyTicketsLoadResult>(
            Failure(type: FailureType.unauthorized, code: 'auth_required'),
          ),
        );
      }

      verifyNever(
        () => repository.loadAuthenticatedTickets(
          authenticatedUserId: any(named: 'authenticatedUserId'),
          filter: any(named: 'filter'),
          languageCode: any(named: 'languageCode'),
          nowUtcMs: any(named: 'nowUtcMs'),
        ),
      );
    });

    test('forwards trimmed authenticated session userId and deterministic clock to repository', () async {
      when(() => sessionBloc.state).thenReturn(
        const SessionState(
          status: SessionStatus.authenticated,
          userId: '  user_rahim  ',
        ),
      );

      const expectedResult = MyTicketsLoadResult(
        filter: MyTicketsFilter.completed,
        tickets: <MyTicketSummaryEntity>[],
        totalOwnedCount: 0,
      );

      when(
        () => repository.loadAuthenticatedTickets(
          authenticatedUserId: 'user_rahim',
          filter: MyTicketsFilter.completed,
          languageCode: 'bn',
          nowUtcMs: fixedNowMs,
        ),
      ).thenAnswer(
        (_) async => const Right<Failure, MyTicketsLoadResult>(expectedResult),
      );

      final usecase = LoadMyTicketsUsecaseImpl.withClock(
        repository,
        sessionBloc,
        () => fixedNowMs,
      );

      final res = await usecase(
        filter: MyTicketsFilter.completed,
        languageCode: 'bn',
      );

      expect(res, const Right<Failure, MyTicketsLoadResult>(expectedResult));
      verify(
        () => repository.loadAuthenticatedTickets(
          authenticatedUserId: 'user_rahim',
          filter: MyTicketsFilter.completed,
          languageCode: 'bn',
          nowUtcMs: fixedNowMs,
        ),
      ).called(1);
    });
  });
}
