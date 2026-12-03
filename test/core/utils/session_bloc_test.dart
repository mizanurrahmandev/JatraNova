import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockGetUserByIdUsecase extends Mock implements IGetUserByIdUsecase {}

void main() {
  late IPreferencesService preferencesService;
  late _MockGetUserByIdUsecase getUserByIdUsecase;
  late SessionBloc sessionBloc;

  final rahimUser = UserEntity(
    id: 'user_rahim',
    fullName: 'Rahim Ahmed',
    mobile: '01711000001',
    email: 'rahim@jatranova.demo',
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 11, 29),
  );

  final karimUser = UserEntity(
    id: 'user_karim',
    fullName: 'Karim Hossain',
    mobile: '01811000002',
    email: 'karim@jatranova.demo',
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 11, 29),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    preferencesService = PreferencesServiceImpl(prefs);
    getUserByIdUsecase = _MockGetUserByIdUsecase();
    sessionBloc = SessionBloc(preferencesService, getUserByIdUsecase);
  });

  tearDown(() async {
    await sessionBloc.close();
  });

  group('SessionBloc', () {
    test(
      'enters guest state without DB lookup when no persisted session exists',
      () async {
        sessionBloc.add(const SessionRestored());
        await expectLater(
          sessionBloc.stream,
          emits(const SessionState.guest()),
        );
        verifyNever(() => getUserByIdUsecase(any()));
      },
    );

    test(
      'enters guest state without DB lookup when stored userId is empty',
      () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('remember_me', true);
        await prefs.setString('session_user_id', '');

        sessionBloc.add(const SessionRestored());
        await expectLater(
          sessionBloc.stream,
          emits(const SessionState.guest()),
        );
        expect(preferencesService.sessionUserId, isNull);
        expect(preferencesService.rememberMe, isFalse);
        verifyNever(() => getUserByIdUsecase(any()));
      },
    );

    test(
      'restores authenticated state when persistent userId exists in SQLite',
      () async {
        await preferencesService.savePersistentSession(userId: 'user_rahim');
        when(
          () => getUserByIdUsecase('user_rahim'),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(rahimUser));

        sessionBloc.add(const SessionRestored());
        await expectLater(
          sessionBloc.stream,
          emits(
            const SessionState.authenticated(
              userId: 'user_rahim',
              isPersistent: true,
            ),
          ),
        );
        verify(() => getUserByIdUsecase('user_rahim')).called(1);
      },
    );

    test(
      'clears stale session and emits guest when userId is not found in SQLite',
      () async {
        await preferencesService.savePersistentSession(userId: 'stale-user');
        when(() => getUserByIdUsecase('stale-user')).thenAnswer(
          (_) async => const Left<Failure, UserEntity>(
            Failure(type: FailureType.notFound, code: 'user_not_found'),
          ),
        );

        sessionBloc.add(const SessionRestored());
        await expectLater(
          sessionBloc.stream,
          emits(const SessionState.guest(showSessionExpiredNotice: true)),
        );
        expect(preferencesService.sessionUserId, isNull);
        expect(preferencesService.rememberMe, isFalse);
      },
    );

    test(
      'clears session and emits guest safely on database lookup failure',
      () async {
        await preferencesService.savePersistentSession(userId: 'user_rahim');
        when(() => getUserByIdUsecase('user_rahim')).thenAnswer(
          (_) async => const Left<Failure, UserEntity>(
            Failure(type: FailureType.database, code: 'database_error'),
          ),
        );

        sessionBloc.add(const SessionRestored());
        await expectLater(
          sessionBloc.stream,
          emits(const SessionState.guest(showSessionExpiredNotice: true)),
        );
        expect(preferencesService.sessionUserId, isNull);
        expect(preferencesService.rememberMe, isFalse);
      },
    );

    test('persists session across restart when rememberMe is true', () async {
      when(
        () => getUserByIdUsecase('user_rahim'),
      ).thenAnswer((_) async => Right<Failure, UserEntity>(rahimUser));

      sessionBloc.add(
        const SessionStarted(userId: 'user_rahim', rememberMe: true),
      );
      await expectLater(
        sessionBloc.stream,
        emits(
          const SessionState.authenticated(
            userId: 'user_rahim',
            isPersistent: true,
          ),
        ),
      );

      final restartedBloc = SessionBloc(preferencesService, getUserByIdUsecase);
      addTearDown(restartedBloc.close);
      restartedBloc.add(const SessionRestored());
      await expectLater(
        restartedBloc.stream,
        emits(
          const SessionState.authenticated(
            userId: 'user_rahim',
            isPersistent: true,
          ),
        ),
      );
    });

    test(
      'keeps session in memory when rememberMe is false and restarts as guest',
      () async {
        sessionBloc.add(
          const SessionStarted(userId: 'user_karim', rememberMe: false),
        );
        await expectLater(
          sessionBloc.stream,
          emits(
            const SessionState.authenticated(
              userId: 'user_karim',
              isPersistent: false,
            ),
          ),
        );
        expect(preferencesService.sessionUserId, isNull);
        expect(preferencesService.rememberMe, isFalse);

        final restartedBloc = SessionBloc(
          preferencesService,
          getUserByIdUsecase,
        );
        addTearDown(restartedBloc.close);
        restartedBloc.add(const SessionRestored());
        await expectLater(
          restartedBloc.stream,
          emits(const SessionState.guest()),
        );
        verifyNever(() => getUserByIdUsecase(any()));
      },
    );

    test(
      'clears persisted session on SessionCleared while preserving onboarding and language preferences',
      () async {
        await preferencesService.setOnboardingCompleted(true);
        await preferencesService.setSelectedLanguage('bn');
        await preferencesService.setBanglaNumeralsEnabled(true);
        await preferencesService.setThemeMode('dark');
        await preferencesService.setNotifBookingUpdatesEnabled(false);
        await preferencesService.setNotifJourneyAlertsEnabled(false);
        await preferencesService.setNotifTicketExchangeUpdatesEnabled(false);
        await preferencesService.savePersistentSession(userId: 'user_rahim');

        sessionBloc.add(const SessionCleared());
        await expectLater(
          sessionBloc.stream,
          emits(const SessionState.guest()),
        );

        expect(preferencesService.sessionUserId, isNull);
        expect(preferencesService.rememberMe, isFalse);
        expect(preferencesService.onboardingCompleted, isTrue);
        expect(preferencesService.selectedLanguage, 'bn');
        expect(preferencesService.banglaNumeralsEnabled, isTrue);
        expect(preferencesService.themeMode, 'dark');
        expect(preferencesService.notifBookingUpdatesEnabled, isFalse);
        expect(preferencesService.notifJourneyAlertsEnabled, isFalse);
        expect(preferencesService.notifTicketExchangeUpdatesEnabled, isFalse);
      },
    );

    test(
      'duplicate SessionRestored does not perform repeated DB lookup',
      () async {
        await preferencesService.savePersistentSession(userId: 'user_rahim');
        final completer = Completer<Either<Failure, UserEntity>>();
        when(
          () => getUserByIdUsecase('user_rahim'),
        ).thenAnswer((_) => completer.future);

        sessionBloc.add(const SessionRestored());
        sessionBloc.add(const SessionRestored());
        await Future<void>.delayed(Duration.zero);

        completer.complete(Right<Failure, UserEntity>(rahimUser));
        await expectLater(
          sessionBloc.stream,
          emits(
            const SessionState.authenticated(
              userId: 'user_rahim',
              isPersistent: true,
            ),
          ),
        );

        sessionBloc.add(const SessionRestored());
        await Future<void>.delayed(Duration.zero);
        verify(() => getUserByIdUsecase('user_rahim')).called(1);
      },
    );

    test(
      'duplicate restoration does not overwrite a newer SessionStarted event',
      () async {
        await preferencesService.savePersistentSession(userId: 'user_rahim');
        final completer = Completer<Either<Failure, UserEntity>>();
        when(
          () => getUserByIdUsecase('user_rahim'),
        ).thenAnswer((_) => completer.future);

        sessionBloc.add(const SessionRestored());
        await Future<void>.delayed(Duration.zero);

        sessionBloc.add(
          const SessionStarted(userId: 'user_karim', rememberMe: false),
        );
        await expectLater(
          sessionBloc.stream,
          emits(
            const SessionState.authenticated(
              userId: 'user_karim',
              isPersistent: false,
            ),
          ),
        );

        completer.complete(Right<Failure, UserEntity>(karimUser));
        await Future<void>.delayed(Duration.zero);

        expect(
          sessionBloc.state,
          const SessionState.authenticated(
            userId: 'user_karim',
            isPersistent: false,
          ),
        );
      },
    );

    test(
      'SessionExpiredNoticeDismissed resets showSessionExpiredNotice to false',
      () async {
        await preferencesService.savePersistentSession(userId: 'user_missing');
        when(() => getUserByIdUsecase('user_missing')).thenAnswer(
          (_) async => const Left<Failure, UserEntity>(
            Failure(type: FailureType.notFound, code: 'user_not_found'),
          ),
        );

        sessionBloc.add(const SessionRestored());
        await expectLater(
          sessionBloc.stream,
          emits(const SessionState.guest(showSessionExpiredNotice: true)),
        );

        sessionBloc.add(const SessionExpiredNoticeDismissed());
        await expectLater(
          sessionBloc.stream,
          emits(const SessionState.guest(showSessionExpiredNotice: false)),
        );
        expect(sessionBloc.state.showSessionExpiredNotice, isFalse);
      },
    );
  });
}
