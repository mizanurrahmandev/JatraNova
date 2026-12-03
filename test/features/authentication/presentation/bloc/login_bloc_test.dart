import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_login_usecase.dart';
import 'package:jatra_nova/features/authentication/presentation/bloc/login_bloc.dart';
import 'package:jatra_nova/features/authentication/presentation/bloc/login_event.dart';
import 'package:jatra_nova/features/authentication/presentation/bloc/login_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockLoginUsecase extends Mock implements ILoginUsecase {}

void main() {
  late _MockLoginUsecase loginUsecase;
  late LoginBloc loginBloc;

  final rahimUser = UserEntity(
    id: 'user_rahim',
    fullName: 'Rahim Ahmed',
    mobile: '01711000001',
    email: 'rahim@jatranova.demo',
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 11, 29),
  );

  setUp(() {
    loginUsecase = _MockLoginUsecase();
    loginBloc = LoginBloc(loginUsecase);
  });

  tearDown(() async {
    await loginBloc.close();
  });

  group('LoginBloc', () {
    test('initial state has Remember Me false and idle status', () {
      expect(loginBloc.state, const LoginState());
      expect(loginBloc.state.rememberMe, isFalse);
      expect(loginBloc.state.obscurePassword, isTrue);
      expect(loginBloc.state.status, LoginStatus.idle);
    });

    test('toggles Remember Me checked and unchecked', () async {
      loginBloc.add(const LoginRememberMeToggled(true));
      loginBloc.add(const LoginRememberMeToggled(false));

      await expectLater(
        loginBloc.stream,
        emitsInOrder(<Matcher>[
          isA<LoginState>().having((s) => s.rememberMe, 'rememberMe', isTrue),
          isA<LoginState>().having((s) => s.rememberMe, 'rememberMe', isFalse),
        ]),
      );
    });

    test(
      'emits required error for empty identifier and empty password',
      () async {
        loginBloc.add(const LoginSubmitted());

        await expectLater(
          loginBloc.stream,
          emits(
            isA<LoginState>()
                .having(
                  (s) => s.identifierError,
                  'identifierError',
                  LoginIdentifierError.required,
                )
                .having(
                  (s) => s.passwordError,
                  'passwordError',
                  LoginPasswordError.required,
                )
                .having((s) => s.status, 'status', LoginStatus.idle),
          ),
        );
        verifyNever(
          () => loginUsecase(
            identifier: any(named: 'identifier'),
            password: any(named: 'password'),
          ),
        );
      },
    );

    test(
      'emits invalid error for invalid email and invalid BD mobile',
      () async {
        loginBloc
          ..add(const LoginIdentifierChanged('bad-email'))
          ..add(const LoginPasswordChanged('Demo@1234'))
          ..add(const LoginSubmitted());

        await expectLater(
          loginBloc.stream,
          emitsThrough(
            isA<LoginState>().having(
              (s) => s.identifierError,
              'identifierError',
              LoginIdentifierError.invalid,
            ),
          ),
        );

        loginBloc
          ..add(const LoginIdentifierChanged('01111000001'))
          ..add(const LoginSubmitted());

        await expectLater(
          loginBloc.stream,
          emitsThrough(
            isA<LoginState>().having(
              (s) => s.identifierError,
              'identifierError',
              LoginIdentifierError.invalid,
            ),
          ),
        );
      },
    );

    test(
      'valid email login succeeds and never exposes raw password in state',
      () async {
        const secret = 'Demo@1234';
        when(
          () => loginUsecase(
            identifier: 'rahim@jatranova.demo',
            password: secret,
          ),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(rahimUser));

        final emitted = <LoginState>[];
        final sub = loginBloc.stream.listen(emitted.add);
        addTearDown(sub.cancel);

        loginBloc
          ..add(const LoginIdentifierChanged('  RAHIM@JatraNova.Demo '))
          ..add(const LoginPasswordChanged(secret))
          ..add(const LoginRememberMeToggled(true))
          ..add(const LoginSubmitted());

        await expectLater(
          loginBloc.stream,
          emitsThrough(
            isA<LoginState>()
                .having((s) => s.status, 'status', LoginStatus.success)
                .having(
                  (s) => s.authenticatedUser,
                  'authenticatedUser',
                  rahimUser,
                )
                .having((s) => s.rememberMe, 'rememberMe', isTrue),
          ),
        );

        for (final s in emitted) {
          expect(s.toString().contains(secret), isFalse);
          expect(s.props.contains(secret), isFalse);
        }
      },
    );

    test(
      'valid BD mobile normalizes identifier before calling usecase',
      () async {
        when(
          () => loginUsecase(identifier: '01711000001', password: 'Demo@1234'),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(rahimUser));

        loginBloc
          ..add(const LoginIdentifierChanged('+8801711000001'))
          ..add(const LoginPasswordChanged('Demo@1234'))
          ..add(const LoginSubmitted());

        await expectLater(
          loginBloc.stream,
          emitsThrough(
            isA<LoginState>().having(
              (s) => s.status,
              'status',
              LoginStatus.success,
            ),
          ),
        );

        verify(
          () => loginUsecase(identifier: '01711000001', password: 'Demo@1234'),
        ).called(1);
      },
    );

    test(
      'maps unauthorized failure to neutral invalidCredentials reason',
      () async {
        when(
          () => loginUsecase(
            identifier: 'rahim@jatranova.demo',
            password: 'WrongPassword',
          ),
        ).thenAnswer(
          (_) async => const Left<Failure, UserEntity>(
            Failure(
              type: FailureType.unauthorized,
              code: 'invalid_credentials',
            ),
          ),
        );

        loginBloc
          ..add(const LoginIdentifierChanged('rahim@jatranova.demo'))
          ..add(const LoginPasswordChanged('WrongPassword'))
          ..add(const LoginSubmitted());

        await expectLater(
          loginBloc.stream,
          emitsThrough(
            isA<LoginState>()
                .having((s) => s.status, 'status', LoginStatus.failure)
                .having(
                  (s) => s.failureReason,
                  'failureReason',
                  LoginFailureReason.invalidCredentials,
                ),
          ),
        );
      },
    );

    test('maps unexpected failure to unexpected reason', () async {
      when(
        () => loginUsecase(
          identifier: 'rahim@jatranova.demo',
          password: 'Demo@1234',
        ),
      ).thenAnswer(
        (_) async => const Left<Failure, UserEntity>(
          Failure(type: FailureType.database, code: 'database_error'),
        ),
      );

      loginBloc
        ..add(const LoginIdentifierChanged('rahim@jatranova.demo'))
        ..add(const LoginPasswordChanged('Demo@1234'))
        ..add(const LoginSubmitted());

      await expectLater(
        loginBloc.stream,
        emitsThrough(
          isA<LoginState>()
              .having((s) => s.status, 'status', LoginStatus.failure)
              .having(
                (s) => s.failureReason,
                'failureReason',
                LoginFailureReason.unexpected,
              ),
        ),
      );
    });

    test('prevents duplicate submissions while request is in flight', () async {
      final completer = Completer<Either<Failure, UserEntity>>();
      when(
        () => loginUsecase(
          identifier: 'rahim@jatranova.demo',
          password: 'Demo@1234',
        ),
      ).thenAnswer((_) => completer.future);

      loginBloc
        ..add(const LoginIdentifierChanged('rahim@jatranova.demo'))
        ..add(const LoginPasswordChanged('Demo@1234'))
        ..add(const LoginSubmitted())
        ..add(const LoginSubmitted());

      await Future<void>.delayed(Duration.zero);
      completer.complete(Right<Failure, UserEntity>(rahimUser));

      await expectLater(
        loginBloc.stream,
        emitsThrough(
          isA<LoginState>().having(
            (s) => s.status,
            'status',
            LoginStatus.success,
          ),
        ),
      );
      verify(
        () => loginUsecase(
          identifier: 'rahim@jatranova.demo',
          password: 'Demo@1234',
        ),
      ).called(1);
    });
  });
}
