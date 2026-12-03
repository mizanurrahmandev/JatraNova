import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/database/migrations/migration_v1.dart';
import 'package:jatra_nova/core/database/migrations/migration_v2.dart';
import 'package:jatra_nova/core/database/migrations/migration_v3.dart';
import 'package:jatra_nova/core/database/seed/seed_data.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  const int nowMs = 1795600000000;

  setUpAll(() {
    sqfliteFfiInit();
  });

  tearDown(() async {
    MigrationV3.debugBeforeKeyVersionAdd = null;
    await AppDatabase.resetConfiguration();
  });

  String createTempDbPath() {
    final tempDir = Directory.systemTemp.createTempSync('jatranova_mig_v3_');
    addTearDown(() async {
      await AppDatabase.resetConfiguration();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    return p.join(tempDir.path, 'test_v3.db');
  }

  Future<Map<String, ({String type, bool nullable})>> queryTableColumns(
    DatabaseExecutor db,
    String table,
  ) async {
    final rows = await db.rawQuery('PRAGMA table_info($table)');
    return <String, ({String type, bool nullable})>{
      for (final row in rows)
        row['name']! as String: (
          type: (row['type'] as String? ?? '').toUpperCase(),
          nullable: (row['notnull']! as int) == 0,
        ),
    };
  }

  Future<Set<String>> queryIndexNames(DatabaseExecutor db) async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index'",
    );
    return rows.map((Map<String, Object?> r) => r['name']! as String).toSet();
  }

  Future<void> insertTicketAndQrFixture(
    DatabaseExecutor db, {
    required String suffix,
    required String tokenHash,
    String status = 'active',
    int? revokedAt,
  }) async {
    final trips = await db.query(DbTables.trips, limit: 1);
    final tripId = trips.first[TripsCols.id]! as String;
    final seats = await db.query(
      DbTables.tripSeats,
      where: '${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.status} = ?',
      whereArgs: <Object?>[tripId, 'available'],
      limit: 1,
    );
    final seat = seats.first;
    final seatId = seat[TripSeatsCols.id]! as String;
    final seatNumber = seat[TripSeatsCols.seatNumber]! as String;

    final bookingId = 'bk-$suffix';
    final legId = 'leg-$suffix';
    final passengerId = 'bp-$suffix';
    final ticketId = 'tkt-$suffix';

    await db.insert(DbTables.bookings, <String, Object?>{
      BookingsCols.id: bookingId,
      BookingsCols.bookingNumber: 'JN-$suffix',
      BookingsCols.userId: 'user_rahim',
      BookingsCols.bookingType: 'direct',
      BookingsCols.bookingStatus: 'confirmed',
      BookingsCols.paymentStatus: 'paid',
      BookingsCols.totalAmountMinor: 100000,
      BookingsCols.createdAt: nowMs,
      BookingsCols.updatedAt: nowMs,
    });
    await db.insert(DbTables.bookingLegs, <String, Object?>{
      BookingLegsCols.id: legId,
      BookingLegsCols.bookingId: bookingId,
      BookingLegsCols.tripId: tripId,
      BookingLegsCols.legOrder: 1,
    });
    await db.insert(DbTables.bookingPassengers, <String, Object?>{
      BookingPassengersCols.id: passengerId,
      BookingPassengersCols.bookingId: bookingId,
      BookingPassengersCols.bookingLegId: legId,
      BookingPassengersCols.tripId: tripId,
      BookingPassengersCols.savedPassengerId: null,
      BookingPassengersCols.passengerGroupIndex: 1,
      BookingPassengersCols.passengerName: 'Md Rahim',
      BookingPassengersCols.passengerMobile: '01711000001',
      BookingPassengersCols.passengerEmail: null,
      BookingPassengersCols.seatId: seatId,
      BookingPassengersCols.seatNumberSnapshot: seatNumber,
    });
    await db.update(
      DbTables.tripSeats,
      <String, Object?>{
        TripSeatsCols.status: 'booked',
        TripSeatsCols.bookingId: bookingId,
      },
      where: '${TripSeatsCols.id} = ?',
      whereArgs: <Object?>[seatId],
    );
    await db.insert(DbTables.tickets, <String, Object?>{
      TicketsCols.id: ticketId,
      TicketsCols.ticketNumber: 'TKT-$suffix',
      TicketsCols.bookingId: bookingId,
      TicketsCols.passengerGroupIndex: 1,
      TicketsCols.ownerUserId: 'user_rahim',
      TicketsCols.holderName: 'Md Rahim',
      TicketsCols.holderMobile: '01711000001',
      TicketsCols.holderEmail: null,
      TicketsCols.originalTicketPriceMinor: 100000,
      TicketsCols.status: status == 'revoked' ? 'revoked_exchanged' : 'issued',
      TicketsCols.issuedAt: nowMs,
    });
    await db.insert(DbTables.ticketLegs, <String, Object?>{
      TicketLegsCols.id: 'tl-$suffix',
      TicketLegsCols.ticketId: ticketId,
      TicketLegsCols.bookingId: bookingId,
      TicketLegsCols.bookingLegId: legId,
      TicketLegsCols.legOrder: 1,
      TicketLegsCols.bookingPassengerId: passengerId,
      TicketLegsCols.passengerGroupIndex: 1,
      TicketLegsCols.boardingStatus: 'pending',
    });
    await db.insert(DbTables.ticketQrTokens, <String, Object?>{
      TicketQrTokensCols.id: 'qr-$suffix',
      TicketQrTokensCols.ticketId: ticketId,
      TicketQrTokensCols.tokenHash: tokenHash,
      TicketQrTokensCols.status: status,
      TicketQrTokensCols.createdAt: nowMs,
      TicketQrTokensCols.revokedAt: revokedAt,
    });
  }

  Future<Database> openLegacyDatabase(
    String dbPath, {
    required int version,
    Future<void> Function(Database db)? populateData,
  }) async {
    final db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: (Database d) => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: (Database d, int v) async {
          await MigrationV1.up(d);
          if (v >= 2) {
            await MigrationV2.up(d);
          }
          await SeedData.seed(d, nowUtcMs: nowMs);
        },
      ),
    );
    if (populateData != null) {
      await populateData(db);
    }
    return db;
  }

  group('MigrationV3 — Fresh Schema & Target Table Verification', () {
    test(
      'fresh installation creates v3 schema with nullable encrypted_token and key_version only on ticket_qr_tokens (never tickets)',
      () async {
        await AppDatabase.configureForTesting(
          databaseFactory: databaseFactoryFfi,
          databasePath: inMemoryDatabasePath,
        );
        final db = await AppDatabase.instance.database;

        expect(await db.getVersion(), 3);
        expect(AppDatabase.databaseVersion, 3);

        final qrCols = await queryTableColumns(db, DbTables.ticketQrTokens);
        expect(qrCols.containsKey(TicketQrTokensCols.tokenHash), isTrue);
        expect(qrCols[TicketQrTokensCols.encryptedToken], isNotNull);
        expect(qrCols[TicketQrTokensCols.encryptedToken]!.type, 'TEXT');
        expect(qrCols[TicketQrTokensCols.encryptedToken]!.nullable, isTrue);
        expect(qrCols[TicketQrTokensCols.keyVersion], isNotNull);
        expect(qrCols[TicketQrTokensCols.keyVersion]!.type, 'INTEGER');
        expect(qrCols[TicketQrTokensCols.keyVersion]!.nullable, isTrue);

        final ticketCols = await queryTableColumns(db, DbTables.tickets);
        expect(ticketCols.containsKey(TicketQrTokensCols.tokenHash), isFalse);
        expect(
          ticketCols.containsKey(TicketQrTokensCols.encryptedToken),
          isFalse,
        );
        expect(ticketCols.containsKey(TicketQrTokensCols.keyVersion), isFalse);

        final indexes = await queryIndexNames(db);
        expect(indexes.contains(DbIndexes.activeQrPerTicket), isTrue);
      },
    );
  });

  group('MigrationV3 — Upgrade Paths, Legacy Preservation & Constraints', () {
    for (final startVersion in <int>[1, 2]) {
      test(
        'upgrades cleanly from v$startVersion to v3, preserves tickets/token_hash with NULL encrypted columns, preserves indexes & FKs, and ignores rerun on reopen',
        () async {
          final dbPath = createTempDbPath();
          final legacyDb = await openLegacyDatabase(
            dbPath,
            version: startVersion,
            populateData: (Database db) async {
              await insertTicketAndQrFixture(
                db,
                suffix: 'active',
                tokenHash: 'sha256-legacy-active-hash',
                status: 'active',
              );
              await insertTicketAndQrFixture(
                db,
                suffix: 'revoked',
                tokenHash: 'sha256-legacy-revoked-hash',
                status: 'revoked',
                revokedAt: nowMs + 1000,
              );
            },
          );
          expect(await legacyDb.getVersion(), startVersion);
          final legacyQrCols = await queryTableColumns(
            legacyDb,
            DbTables.ticketQrTokens,
          );
          expect(
            legacyQrCols.containsKey(TicketQrTokensCols.encryptedToken),
            isFalse,
          );
          expect(
            legacyQrCols.containsKey(TicketQrTokensCols.keyVersion),
            isFalse,
          );
          await legacyDb.close();

          await AppDatabase.configureForTesting(
            databaseFactory: databaseFactoryFfi,
            databasePath: dbPath,
          );
          final upgradedDb = await AppDatabase.instance.database;

          expect(await upgradedDb.getVersion(), 3);

          final qrCols = await queryTableColumns(
            upgradedDb,
            DbTables.ticketQrTokens,
          );
          expect(qrCols[TicketQrTokensCols.encryptedToken]!.nullable, isTrue);
          expect(qrCols[TicketQrTokensCols.keyVersion]!.nullable, isTrue);

          final ticketCols = await queryTableColumns(
            upgradedDb,
            DbTables.tickets,
          );
          expect(
            ticketCols.containsKey(TicketQrTokensCols.encryptedToken),
            isFalse,
          );
          expect(
            ticketCols.containsKey(TicketQrTokensCols.keyVersion),
            isFalse,
          );

          // Verify legacy QR rows preserved verbatim with NULL encrypted columns.
          final qrRows = await upgradedDb.query(
            DbTables.ticketQrTokens,
            orderBy: '${TicketQrTokensCols.id} ASC',
          );
          expect(qrRows.length, 2);

          expect(qrRows[0][TicketQrTokensCols.id], 'qr-active');
          expect(qrRows[0][TicketQrTokensCols.ticketId], 'tkt-active');
          expect(
            qrRows[0][TicketQrTokensCols.tokenHash],
            'sha256-legacy-active-hash',
          );
          expect(qrRows[0][TicketQrTokensCols.status], 'active');
          expect(qrRows[0][TicketQrTokensCols.createdAt], nowMs);
          expect(qrRows[0][TicketQrTokensCols.revokedAt], isNull);
          expect(qrRows[0][TicketQrTokensCols.encryptedToken], isNull);
          expect(qrRows[0][TicketQrTokensCols.keyVersion], isNull);

          expect(qrRows[1][TicketQrTokensCols.id], 'qr-revoked');
          expect(qrRows[1][TicketQrTokensCols.ticketId], 'tkt-revoked');
          expect(
            qrRows[1][TicketQrTokensCols.tokenHash],
            'sha256-legacy-revoked-hash',
          );
          expect(qrRows[1][TicketQrTokensCols.status], 'revoked');
          expect(qrRows[1][TicketQrTokensCols.revokedAt], nowMs + 1000);
          expect(qrRows[1][TicketQrTokensCols.encryptedToken], isNull);
          expect(qrRows[1][TicketQrTokensCols.keyVersion], isNull);

          // Verify tickets records remained untouched.
          final ticketRows = await upgradedDb.query(
            DbTables.tickets,
            orderBy: '${TicketsCols.id} ASC',
          );
          expect(ticketRows.length, 2);
          expect(ticketRows[0][TicketsCols.ticketNumber], 'TKT-active');
          expect(ticketRows[1][TicketsCols.ticketNumber], 'TKT-revoked');

          // Existing uidx_active_qr_per_ticket rejects a second active token for tkt-active.
          await expectLater(
            upgradedDb.insert(DbTables.ticketQrTokens, <String, Object?>{
              TicketQrTokensCols.id: 'qr-dup-active',
              TicketQrTokensCols.ticketId: 'tkt-active',
              TicketQrTokensCols.tokenHash: 'sha256-other-hash',
              TicketQrTokensCols.status: 'active',
              TicketQrTokensCols.createdAt: nowMs + 2000,
              TicketQrTokensCols.encryptedToken: 'cipher',
              TicketQrTokensCols.keyVersion: 1,
            }),
            throwsA(isA<DatabaseException>()),
          );

          // Existing FK rejects non-existent ticket_id and cascades delete from tickets -> ticket_qr_tokens.
          expect(
            (await upgradedDb.rawQuery(
              'PRAGMA foreign_keys',
            )).first.values.first,
            1,
          );
          await expectLater(
            upgradedDb.insert(DbTables.ticketQrTokens, <String, Object?>{
              TicketQrTokensCols.id: 'qr-orphan',
              TicketQrTokensCols.ticketId: 'missing-ticket',
              TicketQrTokensCols.tokenHash: 'sha256-orphan-hash',
              TicketQrTokensCols.status: 'active',
              TicketQrTokensCols.createdAt: nowMs + 2000,
            }),
            throwsA(isA<DatabaseException>()),
          );

          // Allow a new active QR token on a ticket that previously only had 'revoked', then test cascade.
          await upgradedDb.insert(DbTables.ticketQrTokens, <String, Object?>{
            TicketQrTokensCols.id: 'qr-revoked-new-active',
            TicketQrTokensCols.ticketId: 'tkt-revoked',
            TicketQrTokensCols.tokenHash: 'sha256-replacement-hash',
            TicketQrTokensCols.status: 'active',
            TicketQrTokensCols.createdAt: nowMs + 3000,
            TicketQrTokensCols.encryptedToken: 'encrypted-payload-v1',
            TicketQrTokensCols.keyVersion: 1,
          });

          // Reopening at v3 succeeds without re-running MigrationV3 and preserves v3 & legacy rows.
          await AppDatabase.instance.close();
          final reopenedDb = await AppDatabase.instance.database;
          expect(await reopenedDb.getVersion(), 3);

          final reopenedRows = await reopenedDb.query(
            DbTables.ticketQrTokens,
            orderBy: '${TicketQrTokensCols.id} ASC',
          );
          expect(reopenedRows.length, 3);
          final replacement = reopenedRows.firstWhere(
            (Map<String, Object?> r) =>
                r[TicketQrTokensCols.id] == 'qr-revoked-new-active',
          );
          expect(
            replacement[TicketQrTokensCols.encryptedToken],
            'encrypted-payload-v1',
          );
          expect(replacement[TicketQrTokensCols.keyVersion], 1);

          // Verify ON DELETE CASCADE from tickets -> ticket_qr_tokens still works on v3.
          await reopenedDb.delete(
            DbTables.tickets,
            where: '${TicketsCols.id} = ?',
            whereArgs: <Object?>['tkt-revoked'],
          );
          final remainingForRevoked = await reopenedDb.query(
            DbTables.ticketQrTokens,
            where: '${TicketQrTokensCols.ticketId} = ?',
            whereArgs: <Object?>['tkt-revoked'],
          );
          expect(remainingForRevoked, isEmpty);
        },
      );
    }
  });

  group('MigrationV3 — Atomic Failure Rollback', () {
    test(
      'simulated failure mid-MigrationV3 rolls back completely leaving v2 schema and legacy data untouched',
      () async {
        final dbPath = createTempDbPath();
        final v2Db = await openLegacyDatabase(
          dbPath,
          version: 2,
          populateData: (Database db) async {
            await insertTicketAndQrFixture(
              db,
              suffix: 'rollback',
              tokenHash: 'sha256-rollback-hash',
              status: 'active',
            );
          },
        );
        expect(await v2Db.getVersion(), 2);
        await v2Db.close();

        MigrationV3.debugBeforeKeyVersionAdd = (DatabaseExecutor _) async {
          throw StateError('Simulated failure before adding key_version');
        };

        await AppDatabase.configureForTesting(
          databaseFactory: databaseFactoryFfi,
          databasePath: dbPath,
        );

        await expectLater(AppDatabase.instance.database, throwsStateError);
        MigrationV3.debugBeforeKeyVersionAdd = null;

        final inspectDb = await databaseFactoryFfi.openDatabase(
          dbPath,
          options: OpenDatabaseOptions(readOnly: true),
        );
        addTearDown(inspectDb.close);

        expect(await inspectDb.getVersion(), 2);
        final qrCols = await queryTableColumns(
          inspectDb,
          DbTables.ticketQrTokens,
        );
        expect(qrCols.containsKey(TicketQrTokensCols.encryptedToken), isFalse);
        expect(qrCols.containsKey(TicketQrTokensCols.keyVersion), isFalse);

        final qrRows = await inspectDb.query(DbTables.ticketQrTokens);
        expect(qrRows.length, 1);
        expect(
          qrRows.first[TicketQrTokensCols.tokenHash],
          'sha256-rollback-hash',
        );
      },
    );
  });
}
