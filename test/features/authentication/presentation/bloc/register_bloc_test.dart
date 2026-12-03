import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_register_usecase.dart';
import 'package:jatra_nova/features/authentication/presentation/bloc/register_bloc.dart';
import 'package:jatra_nova/features/authentication/presentation/bloc/register_event.dart';
import 'package:jatra_nova/features/authentication/presentation/bloc/register_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockRegisterUsecase extends Mock implements IRegisterUsecase {}

void main() {
  late _MockRegisterUsecase registerUsecase;
  late RegisterBloc registerBloc;

  final createdUser = UserEntity(
    id: 'new-user-1',
    fullName: 'Nadia Islam',
    mobile: '01755000001',
    email: 'nadia@example.com',
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 11, 29),
  );

  setUp(() {
    registerUsecase = _MockRegisterUsecase();
    registerBloc = RegisterBloc(registerUsecase);
  });

  tearDown(() async {
    await registerBloc.close();
  });

  void fillValidForm(RegisterBloc bloc, {String mobile = '+8801755000001'}) {
    bloc
      ..add(const RegisterFullNameChanged('  Nadia Islam  '))
      ..add(const RegisterEmailChanged('  NADIA@Example.COM '))
      ..add(RegisterPhoneChanged(mobile))
      ..add(const RegisterPasswordChanged('Secret123'))
      ..add(const RegisterConfirmPasswordChanged('Secret123'))
      ..add(const RegisterTermsToggled(true));
  }

  group('RegisterBloc', () {
    test(
      'initial state has empty fields, obscured passwords, and idle status',
      () {
        expect(registerBloc.state, const RegisterState());
        expect(registerBloc.state.obscurePassword, isTrue);
        expect(registerBloc.state.obscureConfirmPassword, isTrue);
        expect(registerBloc.state.agreedToTerms, isFalse);
        expect(registerBloc.state.status, RegisterStatus.idle);
      },
    );

    test(
      'toggles password and confirm password visibility independently',
      () async {
        registerBloc
          ..add(const RegisterPasswordVisibilityToggled())
          ..add(const RegisterConfirmPasswordVisibilityToggled());

        await expectLater(
          registerBloc.stream,
          emitsInOrder(<Matcher>[
            isA<RegisterState>()
                .having((s) => s.obscurePassword, 'obscurePassword', isFalse)
                .having(
                  (s) => s.obscureConfirmPassword,
                  'obscureConfirmPassword',
                  isTrue,
                ),
            isA<RegisterState>()
                .having((s) => s.obscurePassword, 'obscurePassword', isFalse)
                .having(
                  (s) => s.obscureConfirmPassword,
                  'obscureConfirmPassword',
                  isFalse,
                ),
          ]),
        );
      },
    );

    test('emits required errors when submitting empty form', () async {
      registerBloc.add(const RegisterSubmitted());

      await expectLater(
        registerBloc.stream,
        emits(
          isA<RegisterState>()
              .having(
                (s) => s.fullNameError,
                'fullNameError',
                RegisterFullNameError.required,
              )
              .having(
                (s) => s.emailError,
                'emailError',
                RegisterEmailError.required,
              )
              .having(
                (s) => s.phoneError,
                'phoneError',
                RegisterPhoneError.required,
              )
              .having(
                (s) => s.passwordError,
                'passwordError',
                RegisterPasswordError.required,
              )
              .having(
                (s) => s.confirmPasswordError,
                'confirmPasswordError',
                RegisterConfirmPasswordError.required,
              )
              .having(
                (s) => s.termsError,
                'termsError',
                RegisterTermsError.required,
              )
              .having((s) => s.status, 'status', RegisterStatus.idle),
        ),
      );
    });

    test(
      'validates invalid email, invalid BD mobile, short password, and password mismatch',
      () async {
        registerBloc
          ..add(const RegisterFullNameChanged('Nadia'))
          ..add(const RegisterEmailChanged('bad-email'))
          ..add(const RegisterPhoneChanged('01111000001'))
          ..add(const RegisterPasswordChanged('12345'))
          ..add(const RegisterConfirmPasswordChanged('123456'))
          ..add(const RegisterTermsToggled(true))
          ..add(const RegisterSubmitted());

        await expectLater(
          registerBloc.stream,
          emitsThrough(
            isA<RegisterState>()
                .having((s) => s.fullNameError, 'fullNameError', isNull)
                .having(
                  (s) => s.emailError,
                  'emailError',
                  RegisterEmailError.invalid,
                )
                .having(
                  (s) => s.phoneError,
                  'phoneError',
                  RegisterPhoneError.invalid,
                )
                .having(
                  (s) => s.passwordError,
                  'passwordError',
                  RegisterPasswordError.tooShort,
                )
                .having(
                  (s) => s.confirmPasswordError,
                  'confirmPasswordError',
                  RegisterConfirmPasswordError.mismatch,
                )
                .having((s) => s.termsError, 'termsError', isNull),
          ),
        );
      },
    );

    test(
      'normalizes email and BD mobile, succeeds, clears passwords, and never exposes raw password in state',
      () async {
        const secret = 'Secret123';
        when(
          () => registerUsecase(
            fullName: 'Nadia Islam',
            email: 'nadia@example.com',
            mobile: '01755000001',
            password: secret,
            confirmPassword: secret,
          ),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(createdUser));

        final emitted = <RegisterState>[];
        final sub = registerBloc.stream.listen(emitted.add);
        addTearDown(sub.cancel);

        fillValidForm(registerBloc, mobile: '8801755000001');
        registerBloc.add(const RegisterSubmitted());

        await expectLater(
          registerBloc.stream,
          emitsThrough(
            isA<RegisterState>()
                .having((s) => s.status, 'status', RegisterStatus.success)
                .having((s) => s.registeredUser, 'registeredUser', createdUser)
                .having((s) => s.hasPassword, 'hasPassword', isFalse)
                .having(
                  (s) => s.hasConfirmPassword,
                  'hasConfirmPassword',
                  isFalse,
                ),
          ),
        );

        for (final s in emitted) {
          expect(s.toString().contains(secret), isFalse);
          expect(s.props.contains(secret), isFalse);
        }

        // Submitting again after password was cleared fails validation rather than reusing stale password.
        registerBloc.add(const RegisterSubmitted());
        await expectLater(
          registerBloc.stream,
          emitsThrough(
            isA<RegisterState>()
                .having(
                  (s) => s.passwordError,
                  'passwordError',
                  RegisterPasswordError.required,
                )
                .having(
                  (s) => s.confirmPasswordError,
                  'confirmPasswordError',
                  RegisterConfirmPasswordError.required,
                ),
          ),
        );
      },
    );

    test(
      'maps duplicate email, duplicate mobile, generic conflict, and unexpected failures',
      () async {
        for (final entry
            in <({Failure failure, RegisterFailureReason expected})>[
              (
                failure: const Failure(
                  type: FailureType.conflict,
                  code: 'email_already_exists',
                ),
                expected: RegisterFailureReason.emailAlreadyExists,
              ),
              (
                failure: const Failure(
                  type: FailureType.conflict,
                  code: 'mobile_already_exists',
                ),
                expected: RegisterFailureReason.mobileAlreadyExists,
              ),
              (
                failure: const Failure(
                  type: FailureType.conflict,
                  code: 'account_already_exists',
                ),
                expected: RegisterFailureReason.accountAlreadyExists,
              ),
              (
                failure: const Failure(
                  type: FailureType.database,
                  code: 'database_error',
                ),
                expected: RegisterFailureReason.unexpected,
              ),
            ]) {
          when(
            () => registerUsecase(
              fullName: any(named: 'fullName'),
              email: any(named: 'email'),
              mobile: any(named: 'mobile'),
              password: any(named: 'password'),
              confirmPassword: any(named: 'confirmPassword'),
            ),
          ).thenAnswer((_) async => Left<Failure, UserEntity>(entry.failure));

          fillValidForm(registerBloc);
          registerBloc.add(const RegisterSubmitted());

          await expectLater(
            registerBloc.stream,
            emitsThrough(
              isA<RegisterState>()
                  .having((s) => s.status, 'status', RegisterStatus.failure)
                  .having(
                    (s) => s.failureReason,
                    'failureReason',
                    entry.expected,
                  ),
            ),
          );
        }
      },
    );

    test('prevents duplicate submissions while request is in flight', () async {
      final completer = Completer<Either<Failure, UserEntity>>();
      when(
        () => registerUsecase(
          fullName: any(named: 'fullName'),
          email: any(named: 'email'),
          mobile: any(named: 'mobile'),
          password: any(named: 'password'),
          confirmPassword: any(named: 'confirmPassword'),
        ),
      ).thenAnswer((_) => completer.future);

      fillValidForm(registerBloc);
      registerBloc
        ..add(const RegisterSubmitted())
        ..add(const RegisterSubmitted());

      await Future<void>.delayed(Duration.zero);
      completer.complete(Right<Failure, UserEntity>(createdUser));

      await expectLater(
        registerBloc.stream,
        emitsThrough(
          isA<RegisterState>().having(
            (s) => s.status,
            'status',
            RegisterStatus.success,
          ),
        ),
      );
      verify(
        () => registerUsecase(
          fullName: any(named: 'fullName'),
          email: any(named: 'email'),
          mobile: any(named: 'mobile'),
          password: any(named: 'password'),
          confirmPassword: any(named: 'confirmPassword'),
        ),
      ).called(1);
    });
  });
}
