import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';

/// Hand-written SQLite model for rows in [DbTables.savedPassengers].
class SavedPassengerModel {
  const SavedPassengerModel({
    required this.id,
    required this.userId,
    required this.displayName,
    required this.fullName,
    required this.mobile,
    this.email,
    this.relationshipLabel,
    required this.createdAtUtcMs,
    required this.updatedAtUtcMs,
  });

  factory SavedPassengerModel.fromMap(Map<String, Object?> map) {
    return SavedPassengerModel(
      id: map[SavedPassengersCols.id]! as String,
      userId: map[SavedPassengersCols.userId]! as String,
      displayName: map[SavedPassengersCols.displayName]! as String,
      fullName: map[SavedPassengersCols.fullName]! as String,
      mobile: map[SavedPassengersCols.mobile]! as String,
      email: map[SavedPassengersCols.email] as String?,
      relationshipLabel: map[SavedPassengersCols.relationshipLabel] as String?,
      createdAtUtcMs: map[SavedPassengersCols.createdAt]! as int,
      updatedAtUtcMs: map[SavedPassengersCols.updatedAt]! as int,
    );
  }

  final String id;
  final String userId;
  final String displayName;
  final String fullName;
  final String mobile;
  final String? email;
  final String? relationshipLabel;
  final int createdAtUtcMs;
  final int updatedAtUtcMs;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      SavedPassengersCols.id: id,
      SavedPassengersCols.userId: userId,
      SavedPassengersCols.displayName: displayName,
      SavedPassengersCols.fullName: fullName,
      SavedPassengersCols.mobile: mobile,
      SavedPassengersCols.email: email,
      SavedPassengersCols.relationshipLabel: relationshipLabel,
      SavedPassengersCols.createdAt: createdAtUtcMs,
      SavedPassengersCols.updatedAt: updatedAtUtcMs,
    };
  }

  SavedPassengerEntity toEntity() {
    return SavedPassengerEntity(
      id: id,
      userId: userId,
      fullName: fullName,
      displayName: displayName,
      mobile: mobile,
      email: email,
      relationshipLabel: relationshipLabel,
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
