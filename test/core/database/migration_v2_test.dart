import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/database/migrations/migration_v1.dart';
import 'package:jatra_nova/core/database/migrations/migration_v2.dart';
import 'package:jatra_nova/core/database/seed/seed_data.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  const int nowMs = 1795600000000;

  setUpAll(() {
    sqfliteFfiInit();
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  String createTempDbPath() {
    final tempDir = Directory.systemTemp.createTempSync('jatranova_mig_v2_');
    addTearDown(() async {
      await AppDatabase.resetConfiguration();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });
    return p.join(tempDir.path, 'test_v2.db');
  }

  Future<Database> createV1Database(
    String dbPath, {
    bool seed = true,
    Future<void> Function(Database db)? populateV1Data,
  }) async {
    final v1Db = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onConfigure: (Database db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (Database db, int version) async {
          await MigrationV1.up(db);
          if (seed) {
            await SeedData.seed(db, nowUtcMs: nowMs);
          }
        },
      ),
    );
    if (populateV1Data != null) {
      await populateV1Data(v1Db);
    }
    return v1Db;
  }

  Future<Set<String>> queryIndexNames(Database db) async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'index'",
    );
    return rows.map((Map<String, Object?> r) => r['name']! as String).toSet();
  }

  Future<void> insertSavedPassengerRow(
    Database db, {
    required String id,
    required String userId,
    required String displayName,
    required String fullName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  }) async {
    await db.insert(DbTables.savedPassengers, <String, Object?>{
      SavedPassengersCols.id: id,
      SavedPassengersCols.userId: userId,
      SavedPassengersCols.displayName: displayName,
      SavedPassengersCols.fullName: fullName,
      SavedPassengersCols.mobile: mobile,
      SavedPassengersCols.email: email,
      SavedPassengersCols.relationshipLabel: relationshipLabel,
      SavedPassengersCols.createdAt: nowMs,
      SavedPassengersCols.updatedAt: nowMs,
    });
  }

  group('Fresh installation with MigrationV2 invariants', () {
    test(
      'opens at latest schema version, keeps 20 tables + FKs + idx_saved_passengers_user, adds uidx_saved_passengers_user_mobile, and leaves saved_passengers empty',
      () async {
        await AppDatabase.configureForTesting(
          databaseFactory: databaseFactoryFfi,
          databasePath: inMemoryDatabasePath,
        );
        final db = await AppDatabase.instance.database;

        expect(await db.getVersion(), AppDatabase.databaseVersion);

        final tableRows = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name NOT LIKE 'sqlite_%' AND name != 'android_metadata'",
        );
        final tableNames = tableRows
            .map((Map<String, Object?> r) => r['name']! as String)
            .toSet();
        expect(tableNames, equals(DbTables.allTables.toSet()));

        final indexNames = await queryIndexNames(db);
        expect(indexNames.contains(DbIndexes.savedPassengersUser), isTrue);
        expect(
          indexNames.contains(DbIndexes.savedPassengersUserMobile),
          isTrue,
        );

        final fkStatus = await db.rawQuery('PRAGMA foreign_keys');
        expect(fkStatus.first.values.first, 1);

        final savedRows = await db.query(DbTables.savedPassengers);
        expect(savedRows, isEmpty);
      },
    );
  });

  group('Version 1 to Version 2 upgrade', () {
    test(
      'preserves v1 saved_passengers and booking_passengers intact and upgrades to version 2 once',
      () async {
        final dbPath = createTempDbPath();
        final v1Db = await createV1Database(
          dbPath,
          populateV1Data: (Database db) async {
            await insertSavedPassengerRow(
              db,
              id: 'sp-1',
              userId: 'user_rahim',
              displayName: 'Ayesha',
              fullName: 'Ayesha Begum',
              mobile: '01722000011',
              email: 'ayesha@example.com',
              relationshipLabel: 'spouse',
            );

            final trips = await db.query(DbTables.trips, limit: 1);
            final tripId = trips.first[TripsCols.id]! as String;
            final seats = await db.query(
              DbTables.tripSeats,
              where:
                  '${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.status} = ?',
              whereArgs: <Object?>[tripId, 'available'],
              limit: 1,
            );
            final seat = seats.first;

            await db.insert(DbTables.bookings, <String, Object?>{
              BookingsCols.id: 'bk-v1',
              BookingsCols.bookingNumber: 'JN-V1-001',
              BookingsCols.userId: 'user_rahim',
              BookingsCols.bookingType: 'direct',
              BookingsCols.bookingStatus: 'confirmed',
              BookingsCols.paymentStatus: 'paid',
              BookingsCols.totalAmountMinor: 100000,
              BookingsCols.createdAt: nowMs,
              BookingsCols.updatedAt: nowMs,
            });
            await db.insert(DbTables.bookingLegs, <String, Object?>{
              BookingLegsCols.id: 'leg-v1',
              BookingLegsCols.bookingId: 'bk-v1',
              BookingLegsCols.tripId: tripId,
              BookingLegsCols.legOrder: 1,
            });
            await db.insert(DbTables.bookingPassengers, <String, Object?>{
              BookingPassengersCols.id: 'bp-v1',
              BookingPassengersCols.bookingId: 'bk-v1',
              BookingPassengersCols.bookingLegId: 'leg-v1',
              BookingPassengersCols.tripId: tripId,
              BookingPassengersCols.savedPassengerId: 'sp-1',
              BookingPassengersCols.passengerGroupIndex: 1,
              BookingPassengersCols.passengerName: 'Ayesha Begum',
              BookingPassengersCols.passengerMobile: '01722000011',
              BookingPassengersCols.passengerEmail: 'ayesha@example.com',
              BookingPassengersCols.seatId: seat[TripSeatsCols.id]! as String,
              BookingPassengersCols.seatNumberSnapshot:
                  seat[TripSeatsCols.seatNumber]! as String,
            });
          },
        );
        expect(await v1Db.getVersion(), 1);
        final v1IndexNames = await queryIndexNames(v1Db);
        expect(
          v1IndexNames.contains(DbIndexes.savedPassengersUserMobile),
          isFalse,
        );
        await v1Db.close();

        await AppDatabase.configureForTesting(
          databaseFactory: databaseFactoryFfi,
          databasePath: dbPath,
        );
        final upgradedDb = await AppDatabase.instance.database;

        expect(await upgradedDb.getVersion(), AppDatabase.databaseVersion);
        final upgradedIndexes = await queryIndexNames(upgradedDb);
        expect(upgradedIndexes.contains(DbIndexes.savedPassengersUser), isTrue);
        expect(
          upgradedIndexes.contains(DbIndexes.savedPassengersUserMobile),
          isTrue,
        );

        final savedRows = await upgradedDb.query(DbTables.savedPassengers);
        expect(savedRows.length, 1);
        expect(savedRows.first[SavedPassengersCols.id], 'sp-1');
        expect(savedRows.first[SavedPassengersCols.displayName], 'Ayesha');
        expect(savedRows.first[SavedPassengersCols.fullName], 'Ayesha Begum');
        expect(savedRows.first[SavedPassengersCols.mobile], '01722000011');
        expect(
          savedRows.first[SavedPassengersCols.relationshipLabel],
          'spouse',
        );

        final bpRows = await upgradedDb.query(DbTables.bookingPassengers);
        expect(bpRows.length, 1);
        expect(bpRows.first[BookingPassengersCols.savedPassengerId], 'sp-1');
        expect(
          bpRows.first[BookingPassengersCols.passengerName],
          'Ayesha Begum',
        );

        // Closing and reopening at current version does not re-run migrations or alter rows.
        await AppDatabase.instance.close();
        final reopenedDb = await AppDatabase.instance.database;
        expect(await reopenedDb.getVersion(), AppDatabase.databaseVersion);
        expect((await reopenedDb.query(DbTables.savedPassengers)).length, 1);
      },
    );
  });

  group('Duplicate conflict pre-check', () {
    for (final testCase
        in <({String label, String firstMobile, String secondMobile})>[
          (
            label: 'exact duplicate (user_id, mobile)',
            firstMobile: '01711223344',
            secondMobile: '01711223344',
          ),
          (
            label: 'canonical-equivalent duplicate (017... vs +88017...)',
            firstMobile: '01711223344',
            secondMobile: '+8801711223344',
          ),
        ]) {
      test(
        'aborts safely on ${testCase.label} without deleting/modifying rows, creating index, or bumping version',
        () async {
          final dbPath = createTempDbPath();
          final v1Db = await createV1Database(
            dbPath,
            populateV1Data: (Database db) async {
              await insertSavedPassengerRow(
                db,
                id: 'sp-dup-1',
                userId: 'user_rahim',
                displayName: 'Passenger One',
                fullName: 'Passenger One',
                mobile: testCase.firstMobile,
              );
              await insertSavedPassengerRow(
                db,
                id: 'sp-dup-2',
                userId: 'user_rahim',
                displayName: 'Passenger Two',
                fullName: 'Passenger Two',
                mobile: testCase.secondMobile,
              );
            },
          );
          await v1Db.close();

          await AppDatabase.configureForTesting(
            databaseFactory: databaseFactoryFfi,
            databasePath: dbPath,
          );

          await expectLater(
            AppDatabase.instance.database,
            throwsA(
              isA<DatabaseMigrationException>().having(
                (DatabaseMigrationException e) => e.message,
                'message',
                contains('uidx_saved_passengers_user_mobile'),
              ),
            ),
          );

          // Reopen directly at v1 to verify rollback / untouched state.
          final inspectDb = await databaseFactoryFfi.openDatabase(
            dbPath,
            options: OpenDatabaseOptions(readOnly: true),
          );
          addTearDown(inspectDb.close);

          expect(await inspectDb.getVersion(), 1);
          final indexNames = await queryIndexNames(inspectDb);
          expect(
            indexNames.contains(DbIndexes.savedPassengersUserMobile),
            isFalse,
          );

          final rows = await inspectDb.query(
            DbTables.savedPassengers,
            orderBy: '${SavedPassengersCols.id} ASC',
          );
          expect(rows.length, 2);
          expect(rows[0][SavedPassengersCols.mobile], testCase.firstMobile);
          expect(rows[1][SavedPassengersCols.mobile], testCase.secondMobile);
        },
      );
    }
  });

  group('Uniqueness enforcement & FK regressions', () {
    test(
      'blocks duplicate (user_id, mobile) for same user and permits same mobile across different users',
      () async {
        await AppDatabase.configureForTesting(
          databaseFactory: databaseFactoryFfi,
          databasePath: inMemoryDatabasePath,
        );
        final db = await AppDatabase.instance.database;

        await insertSavedPassengerRow(
          db,
          id: 'sp-rahim-1',
          userId: 'user_rahim',
          displayName: 'Friend One',
          fullName: 'Friend One',
          mobile: '01911000055',
        );

        // Same user + same mobile fails due to uidx_saved_passengers_user_mobile.
        await expectLater(
          insertSavedPassengerRow(
            db,
            id: 'sp-rahim-dup',
            userId: 'user_rahim',
            displayName: 'Friend One Copy',
            fullName: 'Friend One Copy',
            mobile: '01911000055',
          ),
          throwsA(isA<DatabaseException>()),
        );

        // Different user + same mobile succeeds.
        await insertSavedPassengerRow(
          db,
          id: 'sp-karim-1',
          userId: 'user_karim',
          displayName: 'Karim Friend',
          fullName: 'Karim Friend',
          mobile: '01911000055',
        );

        // Invalid user_id rejected by FK.
        await expectLater(
          insertSavedPassengerRow(
            db,
            id: 'sp-orphan',
            userId: 'missing-user',
            displayName: 'Orphan',
            fullName: 'Orphan',
            mobile: '01911000066',
          ),
          throwsA(isA<DatabaseException>()),
        );
      },
    );

    test(
      'preserves ON DELETE CASCADE from users and ON DELETE SET NULL on booking_passengers snapshots',
      () async {
        await AppDatabase.configureForTesting(
          databaseFactory: databaseFactoryFfi,
          databasePath: inMemoryDatabasePath,
        );
        final db = await AppDatabase.instance.database;

        await insertSavedPassengerRow(
          db,
          id: 'sp-fk-1',
          userId: 'user_rahim',
          displayName: 'Sibling',
          fullName: 'Tariq Ahmed',
          mobile: '01611000077',
          email: 'tariq@example.com',
          relationshipLabel: 'sibling',
        );

        final trips = await db.query(DbTables.trips, limit: 1);
        final tripId = trips.first[TripsCols.id]! as String;
        final seats = await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.status} = ?',
          whereArgs: <Object?>[tripId, 'available'],
          limit: 1,
        );
        final seat = seats.first;

        await db.insert(DbTables.bookings, <String, Object?>{
          BookingsCols.id: 'bk-fk-1',
          BookingsCols.bookingNumber: 'JN-FK-001',
          BookingsCols.userId: 'user_rahim',
          BookingsCols.bookingType: 'direct',
          BookingsCols.bookingStatus: 'confirmed',
          BookingsCols.paymentStatus: 'paid',
          BookingsCols.totalAmountMinor: 100000,
          BookingsCols.createdAt: nowMs,
          BookingsCols.updatedAt: nowMs,
        });
        await db.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: 'leg-fk-1',
          BookingLegsCols.bookingId: 'bk-fk-1',
          BookingLegsCols.tripId: tripId,
          BookingLegsCols.legOrder: 1,
        });
        await db.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: 'bp-fk-1',
          BookingPassengersCols.bookingId: 'bk-fk-1',
          BookingPassengersCols.bookingLegId: 'leg-fk-1',
          BookingPassengersCols.tripId: tripId,
          BookingPassengersCols.savedPassengerId: 'sp-fk-1',
          BookingPassengersCols.passengerGroupIndex: 1,
          BookingPassengersCols.passengerName: 'Tariq Ahmed',
          BookingPassengersCols.passengerMobile: '01611000077',
          BookingPassengersCols.passengerEmail: 'tariq@example.com',
          BookingPassengersCols.seatId: seat[TripSeatsCols.id]! as String,
          BookingPassengersCols.seatNumberSnapshot:
              seat[TripSeatsCols.seatNumber]! as String,
        });

        // Deleting saved_passengers sets booking_passengers.saved_passenger_id = NULL
        // while keeping passenger snapshot columns intact.
        await db.delete(
          DbTables.savedPassengers,
          where: '${SavedPassengersCols.id} = ?',
          whereArgs: <Object?>['sp-fk-1'],
        );

        final bpRows = await db.query(
          DbTables.bookingPassengers,
          where: '${BookingPassengersCols.id} = ?',
          whereArgs: <Object?>['bp-fk-1'],
        );
        expect(bpRows.length, 1);
        expect(bpRows.first[BookingPassengersCols.savedPassengerId], isNull);
        expect(
          bpRows.first[BookingPassengersCols.passengerName],
          'Tariq Ahmed',
        );
        expect(
          bpRows.first[BookingPassengersCols.passengerMobile],
          '01611000077',
        );
        expect(
          bpRows.first[BookingPassengersCols.passengerEmail],
          'tariq@example.com',
        );

        // Deleting user cascades to saved_passengers owned by that user.
        await db.insert(DbTables.users, <String, Object?>{
          UsersCols.id: 'user-cascade',
          UsersCols.fullName: 'Cascade User',
          UsersCols.mobile: '01511000088',
          UsersCols.email: 'cascade@example.com',
          UsersCols.credentialHash: 'demo_hash',
          UsersCols.createdAt: nowMs,
          UsersCols.updatedAt: nowMs,
        });
        await insertSavedPassengerRow(
          db,
          id: 'sp-cascade',
          userId: 'user-cascade',
          displayName: 'Parent',
          fullName: 'Parent Name',
          mobile: '01511000099',
        );

        await db.delete(
          DbTables.users,
          where: '${UsersCols.id} = ?',
          whereArgs: <Object?>['user-cascade'],
        );
        final remaining = await db.query(
          DbTables.savedPassengers,
          where: '${SavedPassengersCols.userId} = ?',
          whereArgs: <Object?>['user-cascade'],
        );
        expect(remaining, isEmpty);
      },
    );
  });
}
