import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/saved_passengers/data/models/saved_passenger_model.dart';
import 'package:sqflite/sqflite.dart';

abstract class ISavedPassengerLocalDataSource {
  Future<List<SavedPassengerModel>> getAllByUserId(String userId);

  Future<SavedPassengerModel?> getByIdAndUserId({
    required String id,
    required String userId,
  });

  Future<SavedPassengerModel?> findByUserIdAndMobile({
    required String userId,
    required String mobile,
  });

  Future<SavedPassengerModel> insertSavedPassenger(
    SavedPassengerModel passenger,
  );

  Future<SavedPassengerModel?> updateSavedPassenger({
    required String id,
    required String userId,
    required String fullName,
    required String displayName,
    required String mobile,
    required String? email,
    required String? relationshipLabel,
    required int updatedAtUtcMs,
  });

  Future<bool> deleteSavedPassenger({
    required String id,
    required String userId,
  });
}

@LazySingleton(as: ISavedPassengerLocalDataSource)
class SavedPassengerLocalDataSourceImpl
    implements ISavedPassengerLocalDataSource {
  SavedPassengerLocalDataSourceImpl(this._database);

  final Database _database;

  static const List<String> _columns = <String>[
    SavedPassengersCols.id,
    SavedPassengersCols.userId,
    SavedPassengersCols.displayName,
    SavedPassengersCols.fullName,
    SavedPassengersCols.mobile,
    SavedPassengersCols.email,
    SavedPassengersCols.relationshipLabel,
    SavedPassengersCols.createdAt,
    SavedPassengersCols.updatedAt,
  ];

  static String _canonicalMobile(String rawMobile) =>
      AuthInputNormalizer.normalizeBangladeshMobile(rawMobile) ??
      rawMobile.trim();

  static String _resolveDisplayName({
    required String fullName,
    required String displayName,
  }) {
    final trimmedDisplay = displayName.trim();
    return trimmedDisplay.isEmpty ? fullName.trim() : trimmedDisplay;
  }

  @override
  Future<List<SavedPassengerModel>> getAllByUserId(String userId) async {
    final rows = await _database.query(
      DbTables.savedPassengers,
      columns: _columns,
      where: '${SavedPassengersCols.userId} = ?',
      whereArgs: <Object?>[userId],
      orderBy:
          '${SavedPassengersCols.updatedAt} DESC, '
          '${SavedPassengersCols.createdAt} DESC, '
          '${SavedPassengersCols.id} ASC',
    );
    return rows.map(SavedPassengerModel.fromMap).toList(growable: false);
  }

  @override
  Future<SavedPassengerModel?> getByIdAndUserId({
    required String id,
    required String userId,
  }) async {
    final rows = await _database.query(
      DbTables.savedPassengers,
      columns: _columns,
      where:
          '${SavedPassengersCols.id} = ? AND ${SavedPassengersCols.userId} = ?',
      whereArgs: <Object?>[id, userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return SavedPassengerModel.fromMap(rows.first);
  }

  @override
  Future<SavedPassengerModel?> findByUserIdAndMobile({
    required String userId,
    required String mobile,
  }) async {
    final canonical = _canonicalMobile(mobile);
    final rows = await _database.query(
      DbTables.savedPassengers,
      columns: _columns,
      where:
          '${SavedPassengersCols.userId} = ? AND ${SavedPassengersCols.mobile} = ?',
      whereArgs: <Object?>[userId, canonical],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return SavedPassengerModel.fromMap(rows.first);
  }

  @override
  Future<SavedPassengerModel> insertSavedPassenger(
    SavedPassengerModel passenger,
  ) {
    final trimmedFullName = passenger.fullName.trim();
    final resolvedDisplayName = _resolveDisplayName(
      fullName: trimmedFullName,
      displayName: passenger.displayName,
    );
    final sanitized = SavedPassengerModel(
      id: passenger.id,
      userId: passenger.userId,
      displayName: resolvedDisplayName,
      fullName: trimmedFullName,
      mobile: _canonicalMobile(passenger.mobile),
      email: passenger.email,
      relationshipLabel: passenger.relationshipLabel,
      createdAtUtcMs: passenger.createdAtUtcMs,
      updatedAtUtcMs: passenger.updatedAtUtcMs,
    );

    return _database.transaction((Transaction txn) async {
      await txn.insert(DbTables.savedPassengers, sanitized.toMap());
      return sanitized;
    });
  }

  @override
  Future<SavedPassengerModel?> updateSavedPassenger({
    required String id,
    required String userId,
    required String fullName,
    required String displayName,
    required String mobile,
    required String? email,
    required String? relationshipLabel,
    required int updatedAtUtcMs,
  }) {
    final trimmedFullName = fullName.trim();
    final resolvedDisplayName = _resolveDisplayName(
      fullName: trimmedFullName,
      displayName: displayName,
    );
    final canonicalMobile = _canonicalMobile(mobile);

    return _database.transaction((Transaction txn) async {
      final affected = await txn.update(
        DbTables.savedPassengers,
        <String, Object?>{
          SavedPassengersCols.displayName: resolvedDisplayName,
          SavedPassengersCols.fullName: trimmedFullName,
          SavedPassengersCols.mobile: canonicalMobile,
          SavedPassengersCols.email: email,
          SavedPassengersCols.relationshipLabel: relationshipLabel,
          SavedPassengersCols.updatedAt: updatedAtUtcMs,
        },
        where:
            '${SavedPassengersCols.id} = ? AND ${SavedPassengersCols.userId} = ?',
        whereArgs: <Object?>[id, userId],
      );
      if (affected == 0) {
        return null;
      }

      final rows = await txn.query(
        DbTables.savedPassengers,
        columns: _columns,
        where:
            '${SavedPassengersCols.id} = ? AND ${SavedPassengersCols.userId} = ?',
        whereArgs: <Object?>[id, userId],
        limit: 1,
      );
      if (rows.isEmpty) {
        return null;
      }
      return SavedPassengerModel.fromMap(rows.first);
    });
  }

  @override
  Future<bool> deleteSavedPassenger({
    required String id,
    required String userId,
  }) {
    return _database.transaction((Transaction txn) async {
      final deleted = await txn.delete(
        DbTables.savedPassengers,
        where:
            '${SavedPassengersCols.id} = ? AND ${SavedPassengersCols.userId} = ?',
        whereArgs: <Object?>[id, userId],
      );
      return deleted > 0;
    });
  }
}
