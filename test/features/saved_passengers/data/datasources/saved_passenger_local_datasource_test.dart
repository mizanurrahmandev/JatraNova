import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/saved_passengers/data/datasources/saved_passenger_local_datasource.dart';
import 'package:jatra_nova/features/saved_passengers/data/models/saved_passenger_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Database db;
  late ISavedPassengerLocalDataSource dataSource;

  const int baseNowMs = 1796200000000;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    db = await AppDatabase.instance.database;
    dataSource = SavedPassengerLocalDataSourceImpl(db);
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  SavedPassengerModel buildModel({
    required String id,
    String userId = 'user_rahim',
    String displayName = 'Karim Bhai',
    String fullName = 'Md Karim Uddin',
    String mobile = '01911000011',
    String? email = 'friend@example.com',
    String? relationshipLabel = 'friend',
    int createdAtUtcMs = baseNowMs,
    int updatedAtUtcMs = baseNowMs,
  }) {
    return SavedPassengerModel(
      id: id,
      userId: userId,
      displayName: displayName,
      fullName: fullName,
      mobile: mobile,
      email: email,
      relationshipLabel: relationshipLabel,
      createdAtUtcMs: createdAtUtcMs,
      updatedAtUtcMs: updatedAtUtcMs,
    );
  }

  group('SavedPassengerLocalDataSourceImpl', () {
    test(
      'creates and retrieves passenger with UTC epoch ms timestamps and local DateTime mapping',
      () async {
        final inserted = await dataSource.insertSavedPassenger(
          buildModel(id: 'sp-1'),
        );

        final found = await dataSource.getByIdAndUserId(
          id: 'sp-1',
          userId: 'user_rahim',
        );
        expect(found, isNotNull);
        expect(found!.id, inserted.id);
        expect(found.fullName, 'Md Karim Uddin');
        expect(found.displayName, 'Karim Bhai');
        expect(found.mobile, '01911000011');
        expect(found.email, 'friend@example.com');
        expect(found.relationshipLabel, 'friend');
        expect(found.createdAtUtcMs, baseNowMs);
        expect(found.updatedAtUtcMs, baseNowMs);

        final entity = found.toEntity();
        expect(
          entity.createdAt.toUtc(),
          DateTime.fromMillisecondsSinceEpoch(baseNowMs, isUtc: true),
        );
        expect(
          entity.updatedAt.toUtc(),
          DateTime.fromMillisecondsSinceEpoch(baseNowMs, isUtc: true),
        );
      },
    );

    test(
      'enforces owner isolation on getAll, getById, update, and delete',
      () async {
        await dataSource.insertSavedPassenger(
          buildModel(id: 'sp-r1', userId: 'user_rahim', mobile: '01911000011'),
        );
        await dataSource.insertSavedPassenger(
          buildModel(
            id: 'sp-k1',
            userId: 'user_karim',
            fullName: 'Karim Relative',
            displayName: 'Karim Relative',
            mobile: '01911000022',
          ),
        );

        final rahimList = await dataSource.getAllByUserId('user_rahim');
        expect(rahimList.map((e) => e.id), <String>['sp-r1']);

        // Cross-user getById returns null.
        expect(
          await dataSource.getByIdAndUserId(id: 'sp-r1', userId: 'user_karim'),
          isNull,
        );

        // Cross-user update returns null and leaves original intact.
        final failedUpdate = await dataSource.updateSavedPassenger(
          id: 'sp-r1',
          userId: 'user_karim',
          fullName: 'Hacked Name',
          displayName: 'Hacked',
          mobile: '01911000099',
          email: null,
          relationshipLabel: null,
          updatedAtUtcMs: baseNowMs + 5000,
        );
        expect(failedUpdate, isNull);
        final untouched = await dataSource.getByIdAndUserId(
          id: 'sp-r1',
          userId: 'user_rahim',
        );
        expect(untouched!.fullName, 'Md Karim Uddin');

        // Cross-user delete returns false and leaves original intact.
        expect(
          await dataSource.deleteSavedPassenger(
            id: 'sp-r1',
            userId: 'user_karim',
          ),
          isFalse,
        );
        expect(
          await dataSource.getByIdAndUserId(id: 'sp-r1', userId: 'user_rahim'),
          isNotNull,
        );

        // Owner update preserves id, userId, and createdAt while updating updatedAt.
        final ownerUpdated = await dataSource.updateSavedPassenger(
          id: 'sp-r1',
          userId: 'user_rahim',
          fullName: 'Updated Full Name',
          displayName: 'Updated Nick',
          mobile: '01911000033',
          email: null,
          relationshipLabel: 'sibling',
          updatedAtUtcMs: baseNowMs + 9000,
        );
        expect(ownerUpdated, isNotNull);
        expect(ownerUpdated!.id, 'sp-r1');
        expect(ownerUpdated.userId, 'user_rahim');
        expect(ownerUpdated.createdAtUtcMs, baseNowMs);
        expect(ownerUpdated.updatedAtUtcMs, baseNowMs + 9000);
        expect(ownerUpdated.fullName, 'Updated Full Name');
        expect(ownerUpdated.displayName, 'Updated Nick');

        // Owner delete returns true and removes row.
        expect(
          await dataSource.deleteSavedPassenger(
            id: 'sp-r1',
            userId: 'user_rahim',
          ),
          isTrue,
        );
        expect(await dataSource.getAllByUserId('user_rahim'), isEmpty);
        expect((await dataSource.getAllByUserId('user_karim')).length, 1);
      },
    );

    test(
      'rejects duplicate canonical mobile and formatting-different duplicate for same user, but allows same mobile for different users',
      () async {
        await dataSource.insertSavedPassenger(
          buildModel(id: 'sp-1', userId: 'user_rahim', mobile: '01911000011'),
        );

        // Exact duplicate throws DatabaseException (uidx_saved_passengers_user_mobile).
        await expectLater(
          dataSource.insertSavedPassenger(
            buildModel(id: 'sp-2', userId: 'user_rahim', mobile: '01911000011'),
          ),
          throwsA(isA<DatabaseException>()),
        );

        // Formatting-different duplicate normalized (+880) throws DatabaseException.
        await expectLater(
          dataSource.insertSavedPassenger(
            buildModel(
              id: 'sp-3',
              userId: 'user_rahim',
              mobile: '+8801911000011',
            ),
          ),
          throwsA(isA<DatabaseException>()),
        );

        // Another user saving the exact same canonical mobile succeeds.
        final otherUserCopy = await dataSource.insertSavedPassenger(
          buildModel(
            id: 'sp-karim-copy',
            userId: 'user_karim',
            mobile: '8801911000011',
          ),
        );
        expect(otherUserCopy.mobile, '01911000011');
      },
    );

    test(
      'never persists empty display_name and supports unlimited passengers per user',
      () async {
        final blankDisplay = await dataSource.insertSavedPassenger(
          buildModel(
            id: 'sp-blank',
            fullName: '  Nusrat Jahan  ',
            displayName: '   ',
            mobile: '01611000001',
          ),
        );
        expect(blankDisplay.displayName, 'Nusrat Jahan');

        final rawRows = await db.query(
          DbTables.savedPassengers,
          where: '${SavedPassengersCols.id} = ?',
          whereArgs: <Object?>['sp-blank'],
        );
        expect(rawRows.first[SavedPassengersCols.displayName], 'Nusrat Jahan');

        // Insert 24 more passengers for the same user (no count limit).
        for (var i = 2; i <= 25; i++) {
          await dataSource.insertSavedPassenger(
            buildModel(
              id: 'sp-$i',
              fullName: 'Friend $i',
              displayName: '',
              mobile: '016110000${i.toString().padLeft(2, '0')}',
              createdAtUtcMs: baseNowMs + i,
              updatedAtUtcMs: baseNowMs + i,
            ),
          );
        }
        final all = await dataSource.getAllByUserId('user_rahim');
        expect(all.length, 25);
      },
    );

    test(
      'preserves booking_passengers snapshots after saved passenger update/delete and preserves user cascade FK',
      () async {
        await dataSource.insertSavedPassenger(
          buildModel(
            id: 'sp-bk',
            userId: 'user_rahim',
            displayName: 'Sister',
            fullName: 'Farhana Yasmin',
            mobile: '01511000044',
            email: 'farhana@example.com',
            relationshipLabel: 'sibling',
          ),
        );

        final tripRow = (await db.query(DbTables.trips, limit: 1)).first;
        final tripId = tripRow[TripsCols.id]! as String;
        final seatRow = (await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.status} = ?',
          whereArgs: <Object?>[tripId, 'available'],
          limit: 1,
        )).first;

        await db.insert(DbTables.bookings, <String, Object?>{
          BookingsCols.id: 'bk-snap-1',
          BookingsCols.bookingNumber: 'JN-SNAP-1',
          BookingsCols.userId: 'user_rahim',
          BookingsCols.bookingType: 'direct',
          BookingsCols.bookingStatus: 'confirmed',
          BookingsCols.paymentStatus: 'paid',
          BookingsCols.totalAmountMinor: 100000,
          BookingsCols.createdAt: baseNowMs,
          BookingsCols.updatedAt: baseNowMs,
        });
        await db.insert(DbTables.bookingLegs, <String, Object?>{
          BookingLegsCols.id: 'leg-snap-1',
          BookingLegsCols.bookingId: 'bk-snap-1',
          BookingLegsCols.tripId: tripId,
          BookingLegsCols.legOrder: 1,
        });
        await db.insert(DbTables.bookingPassengers, <String, Object?>{
          BookingPassengersCols.id: 'bp-snap-1',
          BookingPassengersCols.bookingId: 'bk-snap-1',
          BookingPassengersCols.bookingLegId: 'leg-snap-1',
          BookingPassengersCols.tripId: tripId,
          BookingPassengersCols.savedPassengerId: 'sp-bk',
          BookingPassengersCols.passengerGroupIndex: 1,
          BookingPassengersCols.passengerName: 'Farhana Yasmin',
          BookingPassengersCols.passengerMobile: '01511000044',
          BookingPassengersCols.passengerEmail: 'farhana@example.com',
          BookingPassengersCols.seatId: seatRow[TripSeatsCols.id]! as String,
          BookingPassengersCols.seatNumberSnapshot:
              seatRow[TripSeatsCols.seatNumber]! as String,
        });

        // Update saved passenger: snapshot must remain unchanged.
        await dataSource.updateSavedPassenger(
          id: 'sp-bk',
          userId: 'user_rahim',
          fullName: 'Farhana Changed',
          displayName: 'Sister New',
          mobile: '01511000055',
          email: 'new@example.com',
          relationshipLabel: 'spouse',
          updatedAtUtcMs: baseNowMs + 1000,
        );
        var bp = (await db.query(
          DbTables.bookingPassengers,
          where: '${BookingPassengersCols.id} = ?',
          whereArgs: <Object?>['bp-snap-1'],
        )).first;
        expect(bp[BookingPassengersCols.passengerName], 'Farhana Yasmin');
        expect(bp[BookingPassengersCols.passengerMobile], '01511000044');
        expect(bp[BookingPassengersCols.passengerEmail], 'farhana@example.com');
        expect(bp[BookingPassengersCols.savedPassengerId], 'sp-bk');

        // Delete saved passenger: ON DELETE SET NULL clears FK, keeps snapshot.
        await dataSource.deleteSavedPassenger(
          id: 'sp-bk',
          userId: 'user_rahim',
        );
        bp = (await db.query(
          DbTables.bookingPassengers,
          where: '${BookingPassengersCols.id} = ?',
          whereArgs: <Object?>['bp-snap-1'],
        )).first;
        expect(bp[BookingPassengersCols.savedPassengerId], isNull);
        expect(bp[BookingPassengersCols.passengerName], 'Farhana Yasmin');
        expect(bp[BookingPassengersCols.passengerMobile], '01511000044');

        // Foreign key rejects unknown user_id.
        await expectLater(
          dataSource.insertSavedPassenger(
            buildModel(id: 'sp-bad-user', userId: 'nonexistent-user'),
          ),
          throwsA(isA<DatabaseException>()),
        );
      },
    );
  });
}
