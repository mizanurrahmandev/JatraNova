import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_register_usecase.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';

@Injectable(as: IRegisterUsecase)
class RegisterUsecaseImpl implements IRegisterUsecase {
  RegisterUsecaseImpl(this._repository);

  static const int minPasswordLength = 6;

  final IAuthRepository _repository;

  @override
  Future<Either<Failure, UserEntity>> call({
    required String fullName,
    required String email,
    required String mobile,
    required String password,
    required String confirmPassword,
  }) async {
    final trimmedName = fullName.trim();
    if (trimmedName.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'full_name_required'),
      );
    }

    final normalizedEmail = AuthInputNormalizer.normalizeEmail(email);
    if (normalizedEmail.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'email_required'),
      );
    }
    if (!AuthInputNormalizer.isValidEmail(normalizedEmail)) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'email_invalid'),
      );
    }

    final trimmedMobile = mobile.trim();
    if (trimmedMobile.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'mobile_required'),
      );
    }
    final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      trimmedMobile,
    );
    if (normalizedMobile == null) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'mobile_invalid'),
      );
    }

    if (password.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'password_required'),
      );
    }
    if (password.length < minPasswordLength) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'password_too_short'),
      );
    }

    if (confirmPassword.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(
          type: FailureType.validation,
          code: 'confirm_password_required',
        ),
      );
    }
    if (confirmPassword != password) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'password_mismatch'),
      );
    }

    return _repository.register(
      fullName: trimmedName,
      email: normalizedEmail,
      mobile: normalizedMobile,
      password: password,
    );
  }
}
