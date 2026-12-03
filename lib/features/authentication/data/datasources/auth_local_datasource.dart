import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/authentication/data/models/user_model.dart';
import 'package:sqflite/sqflite.dart';

/// Internal data-layer pair binding a [UserModel] to its stored
/// `credential_hash` for local verification only.
class AuthUserRecord {
  const AuthUserRecord({required this.user, required this.credentialHash});

  final UserModel user;
  final String credentialHash;
}

abstract class IAuthLocalDataSource {
  Future<UserModel> insertUser({
    required UserModel user,
    required String credentialHash,
  });

  Future<UserModel?> findUserByEmail(String normalizedEmail);

  Future<UserModel?> findUserByMobile(String normalizedMobile);

  Future<UserModel?> findUserById(String userId);

  Future<AuthUserRecord?> findAuthRecordByEmail(String normalizedEmail);

  Future<AuthUserRecord?> findAuthRecordByMobile(String normalizedMobile);

  /// Updates only `full_name`, `email`, `avatar_key`, and `updated_at` on the
  /// matching `users` row, returning the updated [UserModel] or `null` if not
  /// found.
  Future<UserModel?> updateUserProfile({
    required String userId,
    required String fullName,
    required String? email,
    required String avatarKey,
    required int updatedAtUtcMs,
  });
}

@LazySingleton(as: IAuthLocalDataSource)
class AuthLocalDataSourceImpl implements IAuthLocalDataSource {
  AuthLocalDataSourceImpl(this._database);

  final Database _database;

  static const List<String> _publicColumns = <String>[
    UsersCols.id,
    UsersCols.fullName,
    UsersCols.mobile,
    UsersCols.email,
    UsersCols.avatarKey,
    UsersCols.createdAt,
    UsersCols.updatedAt,
  ];

  @override
  Future<UserModel> insertUser({
    required UserModel user,
    required String credentialHash,
  }) async {
    await _database.insert(
      DbTables.users,
      user.toMap(credentialHash: credentialHash),
    );
    return user;
  }

  @override
  Future<UserModel?> findUserByEmail(String normalizedEmail) async {
    final rows = await _database.query(
      DbTables.users,
      columns: _publicColumns,
      where: 'LOWER(${UsersCols.email}) = ?',
      whereArgs: <Object?>[normalizedEmail],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return UserModel.fromMap(rows.first);
  }

  @override
  Future<UserModel?> findUserByMobile(String normalizedMobile) async {
    final rows = await _database.query(
      DbTables.users,
      columns: _publicColumns,
      where: '${UsersCols.mobile} = ?',
      whereArgs: <Object?>[normalizedMobile],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return UserModel.fromMap(rows.first);
  }

  @override
  Future<UserModel?> findUserById(String userId) async {
    final rows = await _database.query(
      DbTables.users,
      columns: _publicColumns,
      where: '${UsersCols.id} = ?',
      whereArgs: <Object?>[userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return UserModel.fromMap(rows.first);
  }

  @override
  Future<AuthUserRecord?> findAuthRecordByEmail(String normalizedEmail) async {
    final rows = await _database.query(
      DbTables.users,
      where: 'LOWER(${UsersCols.email}) = ?',
      whereArgs: <Object?>[normalizedEmail],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    final row = rows.first;
    return AuthUserRecord(
      user: UserModel.fromMap(row),
      credentialHash: row[UsersCols.credentialHash]! as String,
    );
  }

  @override
  Future<AuthUserRecord?> findAuthRecordByMobile(
    String normalizedMobile,
  ) async {
    final rows = await _database.query(
      DbTables.users,
      where: '${UsersCols.mobile} = ?',
      whereArgs: <Object?>[normalizedMobile],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    final row = rows.first;
    return AuthUserRecord(
      user: UserModel.fromMap(row),
      credentialHash: row[UsersCols.credentialHash]! as String,
    );
  }

  @override
  Future<UserModel?> updateUserProfile({
    required String userId,
    required String fullName,
    required String? email,
    required String avatarKey,
    required int updatedAtUtcMs,
  }) async {
    final affected = await _database.update(
      DbTables.users,
      <String, Object?>{
        UsersCols.fullName: fullName,
        UsersCols.email: email,
        UsersCols.avatarKey: avatarKey,
        UsersCols.updatedAt: updatedAtUtcMs,
      },
      where: '${UsersCols.id} = ?',
      whereArgs: <Object?>[userId],
    );
    if (affected == 0) {
      return null;
    }
    return findUserById(userId);
  }
}
