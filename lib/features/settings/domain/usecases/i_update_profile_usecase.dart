import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';

/// Updates editable profile fields for the signed-in passenger.
abstract class IUpdateProfileUsecase {
  Future<Either<Failure, UserEntity>> call({
    required String userId,
    required String fullName,
    String? email,
    required String avatarKey,
  });
}
