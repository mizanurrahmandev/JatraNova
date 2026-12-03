import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/get_user_by_id_usecase_impl.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/login_usecase_impl.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/register_usecase_impl.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements IAuthRepository {}

void main() {
  late _MockAuthRepository repository;
  late RegisterUsecaseImpl registerUsecase;
  late LoginUsecaseImpl loginUsecase;
  late GetUserByIdUsecaseImpl getUserByIdUsecase;

  final sampleUser = UserEntity(
    id: 'user-1',
    fullName: 'Rahim Uddin',
    mobile: '01711000001',
    email: 'rahim@example.com',
    createdAt: DateTime.utc(2026, 11, 29),
    updatedAt: DateTime.utc(2026, 11, 29),
  );

  setUp(() {
    repository = _MockAuthRepository();
    registerUsecase = RegisterUsecaseImpl(repository);
    loginUsecase = LoginUsecaseImpl(repository);
    getUserByIdUsecase = GetUserByIdUsecaseImpl(repository);
  });

  group('RegisterUsecaseImpl', () {
    test('rejects password mismatch without calling repository', () async {
      final result = await registerUsecase(
        fullName: 'Rahim',
        email: 'rahim@example.com',
        mobile: '01711000001',
        password: 'Password123',
        confirmPassword: 'DifferentPassword',
      );

      expect(result.fold((f) => f.code, (_) => null), 'password_mismatch');
      verifyNever(
        () => repository.register(
          fullName: any(named: 'fullName'),
          email: any(named: 'email'),
          mobile: any(named: 'mobile'),
          password: any(named: 'password'),
        ),
      );
    });

    test('rejects short password (< 6) and invalid mobile/email', () async {
      final shortPass = await registerUsecase(
        fullName: 'Rahim',
        email: 'rahim@example.com',
        mobile: '01711000001',
        password: '12345',
        confirmPassword: '12345',
      );
      expect(shortPass.fold((f) => f.code, (_) => null), 'password_too_short');

      final badMobile = await registerUsecase(
        fullName: 'Rahim',
        email: 'rahim@example.com',
        mobile: '01111000001',
        password: 'Password123',
        confirmPassword: 'Password123',
      );
      expect(badMobile.fold((f) => f.code, (_) => null), 'mobile_invalid');
    });

    test(
      'normalizes inputs and delegates to repository on valid registration',
      () async {
        when(
          () => repository.register(
            fullName: 'Rahim Uddin',
            email: 'rahim@example.com',
            mobile: '01711000001',
            password: 'Password123',
          ),
        ).thenAnswer((_) async => Right<Failure, UserEntity>(sampleUser));

        final result = await registerUsecase(
          fullName: '  Rahim Uddin  ',
          email: '  RAHIM@Example.COM ',
          mobile: '+8801711000001',
          password: 'Password123',
          confirmPassword: 'Password123',
        );

        expect(result, Right<Failure, UserEntity>(sampleUser));
        verify(
          () => repository.register(
            fullName: 'Rahim Uddin',
            email: 'rahim@example.com',
            mobile: '01711000001',
            password: 'Password123',
          ),
        ).called(1);
      },
    );
  });

  group('LoginUsecaseImpl', () {
    test('rejects invalid identifier without calling repository', () async {
      final result = await loginUsecase(
        identifier: 'not-an-email-or-bd-mobile',
        password: 'Password123',
      );

      expect(result.fold((f) => f.code, (_) => null), 'identifier_invalid');
      verifyNever(
        () => repository.login(
          identifier: any(named: 'identifier'),
          password: any(named: 'password'),
        ),
      );
    });

    test('normalizes email or BD mobile and delegates to repository', () async {
      when(
        () => repository.login(
          identifier: '01711000001',
          password: 'Password123',
        ),
      ).thenAnswer((_) async => Right<Failure, UserEntity>(sampleUser));

      final result = await loginUsecase(
        identifier: '8801711000001',
        password: 'Password123',
      );

      expect(result, Right<Failure, UserEntity>(sampleUser));
    });
  });

  group('GetUserByIdUsecaseImpl', () {
    test('validates non-empty userId and delegates to repository', () async {
      final emptyResult = await getUserByIdUsecase('   ');
      expect(
        emptyResult.fold((f) => f.type, (_) => null),
        FailureType.validation,
      );

      when(
        () => repository.getUserById('user-1'),
      ).thenAnswer((_) async => Right<Failure, UserEntity>(sampleUser));

      final validResult = await getUserByIdUsecase(' user-1 ');
      expect(validResult, Right<Failure, UserEntity>(sampleUser));
    });
  });
}
