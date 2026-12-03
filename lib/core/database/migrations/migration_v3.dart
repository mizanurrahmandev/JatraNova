import 'package:flutter/foundation.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:sqflite/sqflite.dart';

/// Database schema migration (v3) adding nullable encrypted QR-token storage
/// columns to `ticket_qr_tokens` (`Phase 2.4C Decision 8`).
///
/// Preserves existing `ticket_qr_tokens` rows (`token_hash`, `status`, FKs, and
/// `uidx_active_qr_per_ticket`) as well as the `tickets` table untouched.
/// Pre-existing hash-only rows retain `NULL` for both new columns without
/// generating placeholder tokens or cryptographic keys.
abstract final class MigrationV3 {
  /// Test-only hook invoked after adding `encrypted_token` and before adding
  /// `key_version`, enabling atomic DDL rollback verification inside SQLite
  /// transactions without altering production execution.
  @visibleForTesting
  static Future<void> Function(DatabaseExecutor db)? debugBeforeKeyVersionAdd;

  static Future<void> up(DatabaseExecutor db) async {
    await db.execute('''
      ALTER TABLE ${DbTables.ticketQrTokens}
        ADD COLUMN ${TicketQrTokensCols.encryptedToken} TEXT NULL
    ''');

    final hook = debugBeforeKeyVersionAdd;
    if (hook != null) {
      await hook(db);
    }

    await db.execute('''
      ALTER TABLE ${DbTables.ticketQrTokens}
        ADD COLUMN ${TicketQrTokensCols.keyVersion} INTEGER NULL
    ''');
  }
}
