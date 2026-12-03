import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_login_usecase.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';

@Injectable(as: ILoginUsecase)
class LoginUsecaseImpl implements ILoginUsecase {
  LoginUsecaseImpl(this._repository);

  final IAuthRepository _repository;

  @override
  Future<Either<Failure, UserEntity>> call({
    required String identifier,
    required String password,
  }) async {
    final trimmedIdentifier = identifier.trim();
    if (trimmedIdentifier.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'identifier_required'),
      );
    }

    final parsed = AuthInputNormalizer.parseLoginIdentifier(trimmedIdentifier);
    if (parsed == null) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'identifier_invalid'),
      );
    }

    if (password.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'password_required'),
      );
    }

    return _repository.login(identifier: parsed.normalized, password: password);
  }
}
