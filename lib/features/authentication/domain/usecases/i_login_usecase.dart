import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';

abstract class ILoginUsecase {
  Future<Either<Failure, UserEntity>> call({
    required String identifier,
    required String password,
  });
}
