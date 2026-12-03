import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/saved_passengers/data/datasources/saved_passenger_local_datasource.dart';
import 'package:jatra_nova/features/saved_passengers/data/models/saved_passenger_model.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/repositories/i_saved_passenger_repository.dart';
import 'package:jatra_nova/features/saved_passengers/domain/validators/saved_passenger_validator.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

@LazySingleton(as: ISavedPassengerRepository)
class SavedPassengerRepositoryImpl implements ISavedPassengerRepository {
  SavedPassengerRepositoryImpl(this._localDataSource, this._authRepository);

  final ISavedPassengerLocalDataSource _localDataSource;
  final IAuthRepository _authRepository;
  final Uuid _uuid = const Uuid();

  Future<
    Either<Failure, ({String userId, NormalizedSavedPassengerInput input})>
  >
  _prepareValidatedWrite({
    required String userId,
    required String fullName,
    String? displayName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  }) async {
    final trimmedUserId = userId.trim();
    if (trimmedUserId.isEmpty) {
      return const Left<
        Failure,
        ({String userId, NormalizedSavedPassengerInput input})
      >(
        Failure(
          type: FailureType.unauthorized,
          code: 'authentication_required',
        ),
      );
    }

    final validation = SavedPassengerValidator.validate(
      fullName: fullName,
      displayName: displayName,
      mobile: mobile,
      email: email,
      relationshipLabel: relationshipLabel,
    );
    final NormalizedSavedPassengerInput? validated = validation.fold(
      (_) => null,
      (v) => v,
    );
    if (validated == null) {
      return Left<
        Failure,
        ({String userId, NormalizedSavedPassengerInput input})
      >(validation.fold((f) => f, (_) => throw StateError('Unreachable')));
    }

    final userResult = await _authRepository.getUserById(trimmedUserId);
    return userResult.fold(
      (Failure failure) =>
          Left<Failure, ({String userId, NormalizedSavedPassengerInput input})>(
            failure.type == FailureType.notFound
                ? const Failure(
                    type: FailureType.unauthorized,
                    code: 'authentication_required',
                  )
                : failure,
          ),
      (account) {
        if (SavedPassengerValidator.isOwnAccountMobile(
          normalizedPassengerMobile: validated.mobile,
          accountMobile: account.mobile,
        )) {
          return const Left<
            Failure,
            ({String userId, NormalizedSavedPassengerInput input})
          >(
            Failure(
              type: FailureType.validation,
              code: 'own_mobile_not_allowed',
            ),
          );
        }
        return Right<
          Failure,
          ({String userId, NormalizedSavedPassengerInput input})
        >((userId: trimmedUserId, input: validated));
      },
    );
  }

  Failure _mapDatabaseException(DatabaseException e) {
    if (e.isUniqueConstraintError()) {
      return const Failure(
        type: FailureType.conflict,
        code: 'duplicate_saved_passenger_mobile',
      );
    }
    return const Failure(type: FailureType.database, code: 'database_error');
  }

  @override
  Future<Either<Failure, List<SavedPassengerEntity>>> getSavedPassengers({
    required String userId,
  }) async {
    final trimmedUserId = userId.trim();
    if (trimmedUserId.isEmpty) {
      return const Left<Failure, List<SavedPassengerEntity>>(
        Failure(
          type: FailureType.unauthorized,
          code: 'authentication_required',
        ),
      );
    }

    try {
      final models = await _localDataSource.getAllByUserId(trimmedUserId);
      return Right<Failure, List<SavedPassengerEntity>>(
        models
            .map((SavedPassengerModel m) => m.toEntity())
            .toList(growable: false),
      );
    } on DatabaseException {
      return const Left<Failure, List<SavedPassengerEntity>>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, List<SavedPassengerEntity>>(
        Failure(
          type: FailureType.unknown,
          code: 'saved_passengers_load_failed',
        ),
      );
    }
  }

  @override
  Future<Either<Failure, SavedPassengerEntity>> getSavedPassengerById({
    required String id,
    required String userId,
  }) async {
    final trimmedUserId = userId.trim();
    if (trimmedUserId.isEmpty) {
      return const Left<Failure, SavedPassengerEntity>(
        Failure(
          type: FailureType.unauthorized,
          code: 'authentication_required',
        ),
      );
    }
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      return const Left<Failure, SavedPassengerEntity>(
        Failure(
          type: FailureType.validation,
          code: 'saved_passenger_id_required',
        ),
      );
    }

    try {
      final model = await _localDataSource.getByIdAndUserId(
        id: trimmedId,
        userId: trimmedUserId,
      );
      if (model == null) {
        return const Left<Failure, SavedPassengerEntity>(
          Failure(
            type: FailureType.notFound,
            code: 'saved_passenger_not_found',
          ),
        );
      }
      return Right<Failure, SavedPassengerEntity>(model.toEntity());
    } on DatabaseException {
      return const Left<Failure, SavedPassengerEntity>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, SavedPassengerEntity>(
        Failure(type: FailureType.unknown, code: 'saved_passenger_load_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, SavedPassengerEntity>> addSavedPassenger({
    required String userId,
    required String fullName,
    String? displayName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  }) async {
    final prepared = await _prepareValidatedWrite(
      userId: userId,
      fullName: fullName,
      displayName: displayName,
      mobile: mobile,
      email: email,
      relationshipLabel: relationshipLabel,
    );
    final payload = prepared.fold((_) => null, (value) => value);
    if (payload == null) {
      return Left<Failure, SavedPassengerEntity>(
        prepared.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    try {
      final existing = await _localDataSource.findByUserIdAndMobile(
        userId: payload.userId,
        mobile: payload.input.mobile,
      );
      if (existing != null) {
        return const Left<Failure, SavedPassengerEntity>(
          Failure(
            type: FailureType.conflict,
            code: 'duplicate_saved_passenger_mobile',
          ),
        );
      }

      final nowUtcMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final model = SavedPassengerModel(
        id: _uuid.v4(),
        userId: payload.userId,
        displayName: payload.input.displayName,
        fullName: payload.input.fullName,
        mobile: payload.input.mobile,
        email: payload.input.email,
        relationshipLabel: payload.input.relationshipLabel,
        createdAtUtcMs: nowUtcMs,
        updatedAtUtcMs: nowUtcMs,
      );

      final inserted = await _localDataSource.insertSavedPassenger(model);
      return Right<Failure, SavedPassengerEntity>(inserted.toEntity());
    } on DatabaseException catch (e) {
      return Left<Failure, SavedPassengerEntity>(_mapDatabaseException(e));
    } catch (_) {
      return const Left<Failure, SavedPassengerEntity>(
        Failure(type: FailureType.unknown, code: 'saved_passenger_add_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, SavedPassengerEntity>> updateSavedPassenger({
    required String id,
    required String userId,
    required String fullName,
    String? displayName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  }) async {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      return const Left<Failure, SavedPassengerEntity>(
        Failure(
          type: FailureType.validation,
          code: 'saved_passenger_id_required',
        ),
      );
    }

    final prepared = await _prepareValidatedWrite(
      userId: userId,
      fullName: fullName,
      displayName: displayName,
      mobile: mobile,
      email: email,
      relationshipLabel: relationshipLabel,
    );
    final payload = prepared.fold((_) => null, (value) => value);
    if (payload == null) {
      return Left<Failure, SavedPassengerEntity>(
        prepared.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    try {
      final current = await _localDataSource.getByIdAndUserId(
        id: trimmedId,
        userId: payload.userId,
      );
      if (current == null) {
        return const Left<Failure, SavedPassengerEntity>(
          Failure(
            type: FailureType.notFound,
            code: 'saved_passenger_not_found',
          ),
        );
      }

      final conflicting = await _localDataSource.findByUserIdAndMobile(
        userId: payload.userId,
        mobile: payload.input.mobile,
      );
      if (conflicting != null && conflicting.id != trimmedId) {
        return const Left<Failure, SavedPassengerEntity>(
          Failure(
            type: FailureType.conflict,
            code: 'duplicate_saved_passenger_mobile',
          ),
        );
      }

      final nowUtcMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final updated = await _localDataSource.updateSavedPassenger(
        id: trimmedId,
        userId: payload.userId,
        fullName: payload.input.fullName,
        displayName: payload.input.displayName,
        mobile: payload.input.mobile,
        email: payload.input.email,
        relationshipLabel: payload.input.relationshipLabel,
        updatedAtUtcMs: nowUtcMs,
      );
      if (updated == null) {
        return const Left<Failure, SavedPassengerEntity>(
          Failure(
            type: FailureType.notFound,
            code: 'saved_passenger_not_found',
          ),
        );
      }

      return Right<Failure, SavedPassengerEntity>(updated.toEntity());
    } on DatabaseException catch (e) {
      return Left<Failure, SavedPassengerEntity>(_mapDatabaseException(e));
    } catch (_) {
      return const Left<Failure, SavedPassengerEntity>(
        Failure(
          type: FailureType.unknown,
          code: 'saved_passenger_update_failed',
        ),
      );
    }
  }

  @override
  Future<Either<Failure, Unit>> deleteSavedPassenger({
    required String id,
    required String userId,
  }) async {
    final trimmedUserId = userId.trim();
    if (trimmedUserId.isEmpty) {
      return const Left<Failure, Unit>(
        Failure(
          type: FailureType.unauthorized,
          code: 'authentication_required',
        ),
      );
    }
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      return const Left<Failure, Unit>(
        Failure(
          type: FailureType.validation,
          code: 'saved_passenger_id_required',
        ),
      );
    }

    try {
      final deleted = await _localDataSource.deleteSavedPassenger(
        id: trimmedId,
        userId: trimmedUserId,
      );
      if (!deleted) {
        return const Left<Failure, Unit>(
          Failure(
            type: FailureType.notFound,
            code: 'saved_passenger_not_found',
          ),
        );
      }
      return const Right<Failure, Unit>(unit);
    } on DatabaseException {
      return const Left<Failure, Unit>(
        Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return const Left<Failure, Unit>(
        Failure(
          type: FailureType.unknown,
          code: 'saved_passenger_delete_failed',
        ),
      );
    }
  }
}
