import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/splash_bloc.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/splash_event.dart';
import 'package:jatra_nova/features/onboarding/presentation/bloc/splash_state.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockGetUserByIdUsecase extends Mock implements IGetUserByIdUsecase {}

void main() {
  late IPreferencesService preferencesService;
  late _MockGetUserByIdUsecase getUserByIdUsecase;
  late SessionBloc sessionBloc;
  late SplashBloc splashBloc;

  final rahimUser = UserEntity(
    id: 'user_rahim',
    fullName: 'Rahim Ahmed',
    mobile: '01711000001',
    email: 'rahim@jatranova.demo',
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 11, 29),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    preferencesService = PreferencesServiceImpl(prefs);
    getUserByIdUsecase = _MockGetUserByIdUsecase();
    sessionBloc = SessionBloc(preferencesService, getUserByIdUsecase);
    splashBloc = SplashBloc(preferencesService, sessionBloc);
  });

  tearDown(() async {
    await splashBloc.close();
    await sessionBloc.close();
  });

  group('SplashBloc', () {
    test(
      'routes to onboarding on first launch when onboardingCompleted is false',
      () async {
        splashBloc.add(const SplashStarted(minimumDuration: Duration.zero));

        await expectLater(
          splashBloc.stream,
          emits(const SplashNavigationReady(SplashDestination.onboarding)),
        );
      },
    );

    test(
      'routes to guestHome on returning launch with no persistent session',
      () async {
        await preferencesService.setOnboardingCompleted(true);
        sessionBloc.add(const SessionRestored());
        await sessionBloc.stream.first;

        splashBloc.add(const SplashStarted(minimumDuration: Duration.zero));

        await expectLater(
          splashBloc.stream,
          emits(const SplashNavigationReady(SplashDestination.guestHome)),
        );
      },
    );

    test(
      'waits for async SessionRestored DB validation and routes valid user to signedInHome',
      () async {
        await preferencesService.setOnboardingCompleted(true);
        await preferencesService.savePersistentSession(userId: 'user_rahim');
        final completer = Completer<Either<Failure, UserEntity>>();
        when(
          () => getUserByIdUsecase('user_rahim'),
        ).thenAnswer((_) => completer.future);

        splashBloc.add(const SplashStarted(minimumDuration: Duration.zero));
        await Future<void>.delayed(Duration.zero);

        completer.complete(Right<Failure, UserEntity>(rahimUser));

        await expectLater(
          splashBloc.stream,
          emits(const SplashNavigationReady(SplashDestination.signedInHome)),
        );
      },
    );

    test(
      'routes to guestHome when stored session user is missing in SQLite',
      () async {
        await preferencesService.setOnboardingCompleted(true);
        await preferencesService.savePersistentSession(userId: 'stale-user');
        when(() => getUserByIdUsecase('stale-user')).thenAnswer(
          (_) async => const Left<Failure, UserEntity>(
            Failure(type: FailureType.notFound, code: 'user_not_found'),
          ),
        );

        splashBloc.add(const SplashStarted(minimumDuration: Duration.zero));

        await expectLater(
          splashBloc.stream,
          emits(const SplashNavigationReady(SplashDestination.guestHome)),
        );
      },
    );
  });
}
