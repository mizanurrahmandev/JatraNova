import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:sqflite/sqflite.dart';

/// Exception thrown when a schema migration pre-check or step cannot complete
/// safely without risking user data loss.
class DatabaseMigrationException implements Exception {
  const DatabaseMigrationException(this.message);

  final String message;

  @override
  String toString() => 'DatabaseMigrationException: $message';
}

/// Database schema migration (v2) adding per-user mobile uniqueness on
/// `saved_passengers` (`SP-04`).
///
/// Preserves existing tables, columns, foreign keys, and indexes, and aborts
/// safely without modifying rows if duplicate `(user_id, mobile)` conflicts
/// already exist.
abstract final class MigrationV2 {
  static Future<void> up(DatabaseExecutor db) async {
    await _ensureNoSavedPassengerMobileConflicts(db);
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS ${DbIndexes.savedPassengersUserMobile}
        ON ${DbTables.savedPassengers}(${SavedPassengersCols.userId}, ${SavedPassengersCols.mobile})
    ''');
  }

  static Future<void> _ensureNoSavedPassengerMobileConflicts(
    DatabaseExecutor db,
  ) async {
    // Query raw rows read-only so canonical Bangladesh mobile formatting
    // differences (e.g., 017... vs +88017...) are also caught without rewriting
    // or deleting existing passenger records.
    final rows = await db.query(
      DbTables.savedPassengers,
      columns: <String>[SavedPassengersCols.userId, SavedPassengersCols.mobile],
    );

    final seenKeys = <String>{};
    final conflictKeys = <String>{};

    for (final row in rows) {
      final userId = row[SavedPassengersCols.userId] as String?;
      final rawMobile = row[SavedPassengersCols.mobile] as String?;
      if (userId == null || rawMobile == null) {
        continue;
      }
      final canonicalMobile =
          AuthInputNormalizer.normalizeBangladeshMobile(rawMobile) ??
          rawMobile.trim();
      final compositeKey = '$userId\u0000$canonicalMobile';
      if (!seenKeys.add(compositeKey)) {
        conflictKeys.add(compositeKey);
      }
    }

    if (conflictKeys.isNotEmpty) {
      throw DatabaseMigrationException(
        'Migration v2 aborted: found ${conflictKeys.length} duplicate '
        '(user_id, mobile) group(s) in ${DbTables.savedPassengers}. '
        'No records were modified or deleted and '
        '${DbIndexes.savedPassengersUserMobile} was not created.',
      );
    }
  }
}
