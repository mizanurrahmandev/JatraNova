import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';

abstract class IRegisterUsecase {
  Future<Either<Failure, UserEntity>> call({
    required String fullName,
    required String email,
    required String mobile,
    required String password,
    required String confirmPassword,
  });
}
