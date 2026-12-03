import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';

/// Hand-written SQLite model for rows in [DbTables.users].
///
/// Intentionally excludes raw passwords, password confirmation, and
/// `credential_hash` from its fields so sensitive credential data never leaks
/// into domain entities or UI state.
class UserModel {
  const UserModel({
    required this.id,
    required this.fullName,
    required this.mobile,
    this.email,
    this.avatarKey = 'initials',
    required this.createdAtUtcMs,
    required this.updatedAtUtcMs,
  });

  factory UserModel.fromMap(Map<String, Object?> map) {
    return UserModel(
      id: map[UsersCols.id]! as String,
      fullName: map[UsersCols.fullName]! as String,
      mobile: map[UsersCols.mobile]! as String,
      email: map[UsersCols.email] as String?,
      avatarKey: map[UsersCols.avatarKey] as String? ?? 'initials',
      createdAtUtcMs: map[UsersCols.createdAt]! as int,
      updatedAtUtcMs: map[UsersCols.updatedAt]! as int,
    );
  }

  final String id;
  final String fullName;
  final String mobile;
  final String? email;
  final String avatarKey;
  final int createdAtUtcMs;
  final int updatedAtUtcMs;

  Map<String, Object?> toMap({required String credentialHash}) {
    return <String, Object?>{
      UsersCols.id: id,
      UsersCols.fullName: fullName,
      UsersCols.mobile: mobile,
      UsersCols.email: email,
      UsersCols.credentialHash: credentialHash,
      UsersCols.avatarKey: avatarKey,
      UsersCols.createdAt: createdAtUtcMs,
      UsersCols.updatedAt: updatedAtUtcMs,
    };
  }

  UserEntity toEntity() {
    return UserEntity(
      id: id,
      fullName: fullName,
      mobile: mobile,
      email: email,
      avatarKey: avatarKey,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        createdAtUtcMs,
        isUtc: true,
      ).toLocal(),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        updatedAtUtcMs,
        isUtc: true,
      ).toLocal(),
    );
  }
}
