import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/data/datasources/auth_local_datasource.dart';
import 'package:jatra_nova/features/authentication/data/models/user_model.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/authentication/domain/services/i_password_hasher.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

@LazySingleton(as: IAuthRepository)
class AuthRepositoryImpl implements IAuthRepository {
  AuthRepositoryImpl(this._localDataSource, this._passwordHasher);

  final IAuthLocalDataSource _localDataSource;
  final IPasswordHasher _passwordHasher;
  final Uuid _uuid = const Uuid();

  @override
  Future<Either<Failure, UserEntity>> register({
    required String fullName,
    required String email,
    required String mobile,
    required String password,
  }) async {
    final trimmedName = fullName.trim();
    final normalizedEmail = AuthInputNormalizer.normalizeEmail(email);
    final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      mobile,
    );

    if (trimmedName.isEmpty ||
        !AuthInputNormalizer.isValidEmail(normalizedEmail) ||
        normalizedMobile == null ||
        password.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_registration_data',
        ),
      );
    }

    try {
      final existingEmail = await _localDataSource.findUserByEmail(
        normalizedEmail,
      );
      if (existingEmail != null) {
        return const Left<Failure, UserEntity>(
          Failure(type: FailureType.conflict, code: 'email_already_exists'),
        );
      }

      final existingMobile = await _localDataSource.findUserByMobile(
        normalizedMobile,
      );
      if (existingMobile != null) {
        return const Left<Failure, UserEntity>(
          Failure(type: FailureType.conflict, code: 'mobile_already_exists'),
        );
      }

      final credentialHash = _passwordHasher.hashPassword(password);
      final nowUtcMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final model = UserModel(
        id: _uuid.v4(),
        fullName: trimmedName,
        mobile: normalizedMobile,
        email: normalizedEmail,
        avatarKey: 'initials',
        createdAtUtcMs: nowUtcMs,
        updatedAtUtcMs: nowUtcMs,
      );

      final inserted = await _localDataSource.insertUser(
        user: model,
        credentialHash: credentialHash,
      );
      return Right<Failure, UserEntity>(inserted.toEntity());
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        return const Left<Failure, UserEntity>(
          Failure(type: FailureType.conflict, code: 'account_already_exists'),
        );
      }
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.unknown, code: 'registration_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, UserEntity>> login({
    required String identifier,
    required String password,
  }) async {
    final parsed = AuthInputNormalizer.parseLoginIdentifier(identifier);
    if (parsed == null || password.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'invalid_login_input'),
      );
    }

    try {
      final AuthUserRecord? record;
      switch (parsed.type) {
        case AuthIdentifierType.email:
          record = await _localDataSource.findAuthRecordByEmail(
            parsed.normalized,
          );
        case AuthIdentifierType.mobile:
          record = await _localDataSource.findAuthRecordByMobile(
            parsed.normalized,
          );
      }

      if (record == null ||
          !_passwordHasher.verifyPassword(password, record.credentialHash)) {
        return const Left<Failure, UserEntity>(
          Failure(type: FailureType.unauthorized, code: 'invalid_credentials'),
        );
      }

      return Right<Failure, UserEntity>(record.user.toEntity());
    } on DatabaseException {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.unknown, code: 'login_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, UserEntity>> getUserById(String userId) async {
    final trimmed = userId.trim();
    if (trimmed.isEmpty) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'user_id_required'),
      );
    }

    try {
      final user = await _localDataSource.findUserById(trimmed);
      if (user == null) {
        return const Left<Failure, UserEntity>(
          Failure(type: FailureType.notFound, code: 'user_not_found'),
        );
      }
      return Right<Failure, UserEntity>(user.toEntity());
    } on DatabaseException {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.unknown, code: 'user_lookup_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, UserEntity?>> findUserByEmail(
    String normalizedEmail,
  ) async {
    try {
      final user = await _localDataSource.findUserByEmail(
        AuthInputNormalizer.normalizeEmail(normalizedEmail),
      );
      return Right<Failure, UserEntity?>(user?.toEntity());
    } on DatabaseException {
      return const Left<Failure, UserEntity?>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, UserEntity?>(
        Failure(type: FailureType.unknown, code: 'user_lookup_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, UserEntity?>> findUserByMobile(
    String normalizedMobile,
  ) async {
    final canonical = AuthInputNormalizer.normalizeBangladeshMobile(
      normalizedMobile,
    );
    if (canonical == null) {
      return const Left<Failure, UserEntity?>(
        Failure(type: FailureType.validation, code: 'mobile_invalid'),
      );
    }

    try {
      final user = await _localDataSource.findUserByMobile(canonical);
      return Right<Failure, UserEntity?>(user?.toEntity());
    } on DatabaseException {
      return const Left<Failure, UserEntity?>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, UserEntity?>(
        Failure(type: FailureType.unknown, code: 'user_lookup_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, UserEntity>> updateUserProfile({
    required String userId,
    required String fullName,
    String? email,
    required String avatarKey,
  }) async {
    final trimmedUserId = userId.trim();
    final trimmedName = fullName.trim();
    final normalizedEmailRaw = email == null
        ? ''
        : AuthInputNormalizer.normalizeEmail(email);
    final String? normalizedEmail = normalizedEmailRaw.isEmpty
        ? null
        : normalizedEmailRaw;
    final normalizedAvatar = ProfileAvatarPresets.normalize(avatarKey);

    if (trimmedUserId.isEmpty ||
        trimmedName.isEmpty ||
        (normalizedEmail != null &&
            !AuthInputNormalizer.isValidEmail(normalizedEmail))) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.validation, code: 'invalid_profile_data'),
      );
    }

    try {
      if (normalizedEmail != null) {
        final existingEmail = await _localDataSource.findUserByEmail(
          normalizedEmail,
        );
        if (existingEmail != null && existingEmail.id != trimmedUserId) {
          return const Left<Failure, UserEntity>(
            Failure(type: FailureType.conflict, code: 'email_already_exists'),
          );
        }
      }

      final nowUtcMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final updated = await _localDataSource.updateUserProfile(
        userId: trimmedUserId,
        fullName: trimmedName,
        email: normalizedEmail,
        avatarKey: normalizedAvatar,
        updatedAtUtcMs: nowUtcMs,
      );
      if (updated == null) {
        return const Left<Failure, UserEntity>(
          Failure(type: FailureType.notFound, code: 'user_not_found'),
        );
      }

      return Right<Failure, UserEntity>(updated.toEntity());
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        return const Left<Failure, UserEntity>(
          Failure(type: FailureType.conflict, code: 'email_already_exists'),
        );
      }
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, UserEntity>(
        Failure(type: FailureType.unknown, code: 'profile_update_failed'),
      );
    }
  }
}
