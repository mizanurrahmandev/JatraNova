import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';

/// Domain repository contract for local demo authentication (`PD-T06`).
abstract class IAuthRepository {
  Future<Either<Failure, UserEntity>> register({
    required String fullName,
    required String email,
    required String mobile,
    required String password,
  });

  Future<Either<Failure, UserEntity>> login({
    required String identifier,
    required String password,
  });

  Future<Either<Failure, UserEntity>> getUserById(String userId);

  Future<Either<Failure, UserEntity?>> findUserByEmail(String normalizedEmail);

  Future<Either<Failure, UserEntity?>> findUserByMobile(
    String normalizedMobile,
  );

  /// Updates editable profile fields (`full_name`, `email`, `avatar_key`,
  /// `updated_at`) for [userId] without modifying mobile, credentials, or
  /// `created_at`.
  Future<Either<Failure, UserEntity>> updateUserProfile({
    required String userId,
    required String fullName,
    String? email,
    required String avatarKey,
  });
}
