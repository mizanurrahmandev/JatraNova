import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/repositories/i_tickets_repository.dart';
import 'package:jatra_nova/features/tickets/domain/usecases/load_booking_history_usecase_impl.dart';
import 'package:mocktail/mocktail.dart';

class _MockTicketsRepository extends Mock implements ITicketsRepository {}

class _MockSessionBloc extends Mock implements SessionBloc {}

void main() {
  setUpAll(() {
    registerFallbackValue(BookingHistoryFilter.all);
  });

  late _MockTicketsRepository repository;
  late _MockSessionBloc sessionBloc;
  const fixedNowMs = 1797400000000;

  setUp(() {
    repository = _MockTicketsRepository();
    sessionBloc = _MockSessionBloc();
  });

  group('LoadBookingHistoryUsecaseImpl', () {
    test(
      'fails closed with unauthorized when session is guest, initial, or has blank userId',
      () async {
        final usecase = LoadBookingHistoryUsecaseImpl.withClock(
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
            filter: BookingHistoryFilter.all,
            languageCode: 'en',
          );

          expect(
            res,
            const Left<Failure, BookingHistoryLoadResult>(
              Failure(type: FailureType.unauthorized, code: 'auth_required'),
            ),
          );
        }

        verifyNever(
          () => repository.loadAuthenticatedBookingHistory(
            authenticatedUserId: any(named: 'authenticatedUserId'),
            filter: any(named: 'filter'),
            languageCode: any(named: 'languageCode'),
            nowUtcMs: any(named: 'nowUtcMs'),
          ),
        );
      },
    );

    test(
      'resolves authenticatedUserId strictly from SessionBloc and trims whitespace',
      () async {
        when(() => sessionBloc.state).thenReturn(
          const SessionState(
            status: SessionStatus.authenticated,
            userId: '  user-rahim  ',
          ),
        );
        when(
          () => repository.loadAuthenticatedBookingHistory(
            authenticatedUserId: 'user-rahim',
            filter: BookingHistoryFilter.ticketFlex,
            languageCode: 'bn',
            nowUtcMs: fixedNowMs,
          ),
        ).thenAnswer(
          (_) async => const Right<Failure, BookingHistoryLoadResult>(
            BookingHistoryLoadResult(
              filter: BookingHistoryFilter.ticketFlex,
              entries: <BookingHistoryEntryEntity>[],
              totalBookingCount: 0,
            ),
          ),
        );

        final usecase = LoadBookingHistoryUsecaseImpl.withClock(
          repository,
          sessionBloc,
          () => fixedNowMs,
        );
        final res = await usecase(
          filter: BookingHistoryFilter.ticketFlex,
          languageCode: 'bn',
        );

        expect(res.isRight(), isTrue);
        verify(
          () => repository.loadAuthenticatedBookingHistory(
            authenticatedUserId: 'user-rahim',
            filter: BookingHistoryFilter.ticketFlex,
            languageCode: 'bn',
            nowUtcMs: fixedNowMs,
          ),
        ).called(1);
      },
    );
  });
}
