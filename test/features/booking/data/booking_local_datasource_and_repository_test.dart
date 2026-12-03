import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/data/datasources/booking_local_datasource.dart';
import 'package:jatra_nova/features/booking/data/repositories/booking_repository_impl.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeBookingClock implements IBookingClock {
  _FakeBookingClock(this.currentUtcMs);

  int currentUtcMs;

  @override
  int nowUtcMs() => currentUtcMs;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late Database db;
  late _FakeBookingClock clock;
  late BookingLocalDataSourceImpl dataSource;
  late BookingRepositoryImpl repository;

  const rahim = SeatHoldOwner.authenticated('user_rahim');
  const karim = SeatHoldOwner.authenticated('user_karim');
  const guestA = SeatHoldOwner.guest('guest-session-aaa');
  const guestB = SeatHoldOwner.guest('guest-session-bbb');

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    db = await AppDatabase.instance.database;
    clock = _FakeBookingClock(
      DateTime.utc(2026, 12, 2, 12, 0).millisecondsSinceEpoch,
    );
    dataSource = BookingLocalDataSourceImpl(db, clock);
    repository = BookingRepositoryImpl(dataSource);
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  Future<void> insertConfirmedBookingForSeat({
    required String tripId,
    required String seatId,
    String bookingId = 'booking_test_1',
  }) async {
    final now = clock.nowUtcMs();
    await db.insert(DbTables.bookings, <String, Object?>{
      BookingsCols.id: bookingId,
      BookingsCols.bookingNumber: 'JN-TEST-$bookingId',
      BookingsCols.userId: 'user_rahim',
      BookingsCols.bookingType: 'direct',
      BookingsCols.bookingStatus: 'confirmed',
      BookingsCols.paymentStatus: 'paid',
      BookingsCols.totalAmountMinor: 100000,
      BookingsCols.createdAt: now,
      BookingsCols.updatedAt: now,
    });
    await db.update(
      DbTables.tripSeats,
      <String, Object?>{
        TripSeatsCols.status: 'booked',
        TripSeatsCols.holdUserId: null,
        TripSeatsCols.holdSessionId: null,
        TripSeatsCols.holdExpiry: null,
        TripSeatsCols.bookingId: bookingId,
      },
      where: '${TripSeatsCols.id} = ?',
      whereArgs: <Object?>[seatId],
    );
  }

  group('Trip Details & Connecting Details', () {
    test(
      'loads valid direct trip details in EN & BN with integer poisha fare and policies',
      () async {
        final enResult = await repository.getTripDetails(
          tripId: 'trip_dac_rjh_d0',
          languageCode: 'en',
        );
        expect(enResult.isRight(), isTrue);
        final enTrip = enResult.getOrElse(() => throw StateError('fail'));
        expect(enTrip.tripId, 'trip_dac_rjh_d0');
        expect(enTrip.operator.name, 'JatraNova Demo Coach');
        expect(enTrip.operator.allowsExchange, isTrue);
        expect(enTrip.operator.exchangeCutoffMinutes, 120);
        expect(enTrip.operator.cancellationPolicy.gte24HoursPercent, 100);
        expect(enTrip.operator.cancellationPolicy.gte6HoursPercent, 75);
        expect(enTrip.operator.cancellationPolicy.lt6HoursPercent, 0);
        expect(enTrip.origin.cityName, 'Dhaka');
        expect(enTrip.origin.terminalPoint, 'Gabtoli Demo Counter');
        expect(enTrip.destination.cityName, 'Rajshahi');
        expect(enTrip.fareMinor, 100000);
        expect(enTrip.fareMinor, isA<int>());
        expect(enTrip.totalSeats, 16);
        expect(enTrip.availableSeats, 15);
        expect(enTrip.facilities, containsAll(<String>['ac', 'water']));

        final bnResult = await repository.getTripDetails(
          tripId: 'trip_dac_rjh_d0',
          languageCode: 'bn',
        );
        final bnTrip = bnResult.getOrElse(() => throw StateError('fail'));
        expect(bnTrip.origin.cityName, 'ঢাকা');
        expect(bnTrip.operator.name, 'যাত্রানোভা ডেমো কোচ');
      },
    );

    test(
      'loads valid connecting journey details with same operator, hub, buffer, and combined poisha fare',
      () async {
        final result = await repository.getConnectionDetails(
          leg1TripId: 'trip_dac_rnp_d0',
          leg2TripId: 'trip_rnp_bgr_d0',
          languageCode: 'en',
        );
        expect(result.isRight(), isTrue);
        final conn = result.getOrElse(() => throw StateError('fail'));
        expect(conn.operator.id, 'op_demo_jatranova');
        expect(conn.hubStopId, 'stop_rnp');
        expect(conn.hubStopName, 'Rangpur');
        expect(conn.bufferMinutes, 60);
        expect(conn.minBufferMinutes, 30);
        expect(conn.maxBufferMinutes, 240);
        expect(conn.totalFareMinor, 135000);
        expect(conn.minAvailableSeats, 15);
        expect(conn.transferInstructions, contains('Rangpur'));
      },
    );

    test('returns FailureType.notFound for missing or inactive trip', () async {
      final missingResult = await repository.getTripDetails(
        tripId: 'trip_missing',
        languageCode: 'en',
      );
      missingResult.fold((Failure f) {
        expect(f.type, FailureType.notFound);
        expect(f.code, 'trip_not_found');
      }, (_) => fail('Expected failure for missing trip'));

      await db.update(
        DbTables.trips,
        <String, Object?>{TripsCols.isActive: 0},
        where: '${TripsCols.id} = ?',
        whereArgs: <Object?>['trip_dac_rjh_d0'],
      );
      final inactiveResult = await repository.getTripDetails(
        tripId: 'trip_dac_rjh_d0',
        languageCode: 'en',
      );
      inactiveResult.fold(
        (Failure f) => expect(f.type, FailureType.notFound),
        (_) => fail('Expected failure for inactive trip'),
      );
    });

    test(
      'returns FailureType.notFound (operator_not_found) when joined operator/related record is missing',
      () async {
        await db.execute('PRAGMA foreign_keys = OFF');
        addTearDown(() async {
          if (db.isOpen) {
            await db.execute('PRAGMA foreign_keys = ON');
          }
        });
        await db.update(
          DbTables.trips,
          <String, Object?>{TripsCols.operatorId: 'op_deleted'},
          where: '${TripsCols.id} = ?',
          whereArgs: <Object?>['trip_dac_rjh_d0'],
        );

        final result = await repository.getTripDetails(
          tripId: 'trip_dac_rjh_d0',
          languageCode: 'en',
        );
        result.fold((Failure f) {
          expect(f.type, FailureType.notFound);
          expect(f.code, 'operator_not_found');
        }, (_) => fail('Expected operator_not_found failure'));
      },
    );

    test(
      'rejects invalid connecting journeys (different operator, hub mismatch, buffer violation)',
      () async {
        // Different operator (Padma Demo Line vs JatraNova Demo Coach)
        final diffOp = await repository.getConnectionDetails(
          leg1TripId: 'trip_dac_zyl_d0',
          leg2TripId: 'trip_rnp_bgr_d0',
          languageCode: 'en',
        );
        diffOp.fold(
          (Failure f) {
            expect(f.type, FailureType.notEligible);
            expect(f.code, 'invalid_connecting_journey');
          },
          (_) => fail('Expected invalid_connecting_journey for diff operator'),
        );

        // Buffer too short (reduce rule or shift leg2 departure inside window)
        await db.update(
          DbTables.trips,
          <String, Object?>{
            TripsCols.departureAt: DateTime.utc(
              2026,
              12,
              2,
              13,
              0,
            ).millisecondsSinceEpoch,
          },
          where: '${TripsCols.id} = ?',
          whereArgs: <Object?>['trip_rnp_bgr_d0'],
        );
        // Set leg2 departure only 10 min after leg1 arrival
        final leg1Rows = await db.query(
          DbTables.trips,
          columns: <String>[TripsCols.arrivalAt],
          where: '${TripsCols.id} = ?',
          whereArgs: <Object?>['trip_dac_rnp_d0'],
        );
        final leg1Arrival = leg1Rows.first[TripsCols.arrivalAt]! as int;
        await db.update(
          DbTables.trips,
          <String, Object?>{
            TripsCols.departureAt: leg1Arrival + 10 * 60000,
            TripsCols.arrivalAt: leg1Arrival + 180 * 60000,
          },
          where: '${TripsCols.id} = ?',
          whereArgs: <Object?>['trip_rnp_bgr_d0'],
        );

        final badBuffer = await repository.getConnectionDetails(
          leg1TripId: 'trip_dac_rnp_d0',
          leg2TripId: 'trip_rnp_bgr_d0',
          languageCode: 'en',
        );
        badBuffer.fold(
          (Failure f) => expect(f.type, FailureType.notEligible),
          (_) => fail('Expected invalid buffer rejection'),
        );
      },
    );
  });

  group('Seat Availability & Lazy Expiry', () {
    test(
      'maps available, blocked, booked, active foreign hold, active self hold, and reclaims expired holds',
      () async {
        const tripId = 'trip_dac_rjh_d0';
        const blockedSeatId = '${tripId}_seat_A1';
        const bookedSeatId = '${tripId}_seat_B1';
        const foreignSeatId = '${tripId}_seat_C1';
        const selfSeatId = '${tripId}_seat_D1';
        const expiredSeatId = '${tripId}_seat_A2';

        await insertConfirmedBookingForSeat(
          tripId: tripId,
          seatId: bookedSeatId,
        );

        // Karim holds C1 (active) and A2 (expired at exact clock boundary)
        await db.update(
          DbTables.tripSeats,
          <String, Object?>{
            TripSeatsCols.status: 'held',
            TripSeatsCols.holdUserId: 'user_karim',
            TripSeatsCols.holdSessionId: null,
            TripSeatsCols.holdExpiry: clock.nowUtcMs() + 60000,
          },
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>[foreignSeatId],
        );
        await db.update(
          DbTables.tripSeats,
          <String, Object?>{
            TripSeatsCols.status: 'held',
            TripSeatsCols.holdUserId: 'user_karim',
            TripSeatsCols.holdSessionId: null,
            TripSeatsCols.holdExpiry: clock.nowUtcMs(),
          },
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>[expiredSeatId],
        );
        // Rahim holds D1 (active)
        await db.update(
          DbTables.tripSeats,
          <String, Object?>{
            TripSeatsCols.status: 'held',
            TripSeatsCols.holdUserId: 'user_rahim',
            TripSeatsCols.holdSessionId: null,
            TripSeatsCols.holdExpiry: clock.nowUtcMs() + 120000,
          },
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>[selfSeatId],
        );

        final mapResult = await repository.getTripSeatMap(
          tripId: tripId,
          callerOwner: rahim,
        );
        expect(mapResult.isRight(), isTrue);
        final seatMap = mapResult.getOrElse(() => throw StateError('fail'));
        final byId = <String, TripSeatEntity>{
          for (final s in seatMap.seats) s.id: s,
        };

        expect(byId[blockedSeatId]!.status, SeatAvailabilityStatus.blocked);
        expect(byId[bookedSeatId]!.status, SeatAvailabilityStatus.booked);
        expect(byId[foreignSeatId]!.status, SeatAvailabilityStatus.heldByOther);
        // Never expose foreign hold expiry or owner IDs on entity
        expect(byId[foreignSeatId]!.holdExpiry, isNull);
        expect(byId[selfSeatId]!.status, SeatAvailabilityStatus.heldBySelf);
        expect(byId[selfSeatId]!.holdExpiry, isNotNull);
        expect(byId[expiredSeatId]!.status, SeatAvailabilityStatus.available);

        // Verify expired hold was actually reclaimed in SQLite
        final expiredDbRow = await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>[expiredSeatId],
        );
        expect(expiredDbRow.first[TripSeatsCols.status], 'available');
        expect(expiredDbRow.first[TripSeatsCols.holdUserId], isNull);
        expect(expiredDbRow.first[TripSeatsCols.holdExpiry], isNull);
      },
    );

    test(
      'rejects seat belonging to a different trip with invalid_seat',
      () async {
        const otherTripSeat = 'trip_dac_zyl_d0_seat_A2';
        final result = await repository.acquireDirectSeatHolds(
          tripId: 'trip_dac_rjh_d0',
          seatIds: const <String>[otherTripSeat],
          owner: rahim,
        );
        result.fold((Failure f) {
          expect(f.type, FailureType.validation);
          expect(f.code, 'invalid_seat');
        }, (_) => fail('Expected invalid_seat for foreign trip seat'));
      },
    );
  });

  group('Authenticated & Guest Direct Seat Holds', () {
    test(
      'authenticated user acquires one/multiple holds, preserves countdown on back-nav, releases own holds, and cannot release another user hold',
      () async {
        const tripId = 'trip_dac_rjh_d0';
        final t0 = clock.nowUtcMs();
        final expectedExpiry = t0 + IBookingRepository.holdDurationMs;

        // Acquire single seat
        final single = await repository.acquireDirectSeatHolds(
          tripId: tripId,
          seatIds: const <String>['${tripId}_seat_B1'],
          owner: rahim,
        );
        expect(single.isRight(), isTrue);

        // Advance clock 90 seconds (simulate back-nav / adding another seat) -> expiry must NOT reset
        clock.currentUtcMs = t0 + 90000;
        final backNavMulti = await repository.acquireDirectSeatHolds(
          tripId: tripId,
          seatIds: const <String>['${tripId}_seat_B1', '${tripId}_seat_C1'],
          owner: rahim,
        );
        expect(backNavMulti.isRight(), isTrue);
        final map = backNavMulti.getOrElse(() => throw StateError('fail'));
        expect(map.heldBySelfCount, 2);
        expect(
          map.activeHoldExpiry!.toUtc().millisecondsSinceEpoch,
          expectedExpiry,
        );

        // Karim cannot release Rahim's hold
        final karimRelease = await repository.releaseSeatHolds(
          targets: const <SeatHoldReleaseTarget>[
            SeatHoldReleaseTarget(
              tripId: tripId,
              seatIds: <String>['${tripId}_seat_B1'],
            ),
          ],
          callerOwner: karim,
        );
        karimRelease.fold((Failure f) {
          expect(f.type, FailureType.unauthorized);
          expect(f.code, 'hold_ownership_conflict');
        }, (_) => fail('Karim must not release Rahim hold'));

        // Rahim releases his own holds
        final rahimRelease = await repository.releaseSeatHolds(
          targets: const <SeatHoldReleaseTarget>[
            SeatHoldReleaseTarget(tripId: tripId),
          ],
          callerOwner: rahim,
        );
        expect(rahimRelease.isRight(), isTrue);

        final afterRelease = await repository.getTripSeatMap(
          tripId: tripId,
          callerOwner: rahim,
        );
        expect(
          afterRelease
              .getOrElse(() => throw StateError('fail'))
              .heldBySelfCount,
          0,
        );
      },
    );

    test(
      'guest acquires and releases guest hold without populating hold_user_id, and cannot release another guest hold',
      () async {
        const tripId = 'trip_dac_rjh_d0';
        const seatId = '${tripId}_seat_D2';

        final acquired = await repository.acquireDirectSeatHolds(
          tripId: tripId,
          seatIds: const <String>[seatId],
          owner: guestA,
        );
        expect(acquired.isRight(), isTrue);

        final dbRow = (await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>[seatId],
        )).first;
        expect(dbRow[TripSeatsCols.status], 'held');
        expect(dbRow[TripSeatsCols.holdUserId], isNull);
        expect(dbRow[TripSeatsCols.holdSessionId], guestA.guestSessionId);
        expect(
          dbRow[TripSeatsCols.holdExpiry],
          clock.nowUtcMs() + IBookingRepository.holdDurationMs,
        );

        // Guest B cannot release Guest A's hold
        final foreignRelease = await repository.releaseSeatHolds(
          targets: const <SeatHoldReleaseTarget>[
            SeatHoldReleaseTarget(tripId: tripId, seatIds: <String>[seatId]),
          ],
          callerOwner: guestB,
        );
        foreignRelease.fold(
          (Failure f) => expect(f.type, FailureType.unauthorized),
          (_) => fail('Guest B must not release Guest A hold'),
        );

        // Guest A releases own hold
        final ownRelease = await repository.releaseSeatHolds(
          targets: const <SeatHoldReleaseTarget>[
            SeatHoldReleaseTarget(tripId: tripId, seatIds: <String>[seatId]),
          ],
          callerOwner: guestA,
        );
        expect(ownRelease.isRight(), isTrue);
      },
    );
  });

  group('Connecting Journey Holds, Rollback & Competing Concurrency', () {
    test(
      'acquires holds on both legs with same owner and shared expiry, rolls back all if any seat unavailable, and releases safely',
      () async {
        const leg1Trip = 'trip_dac_rnp_d0';
        const leg2Trip = 'trip_rnp_bgr_d0';

        // Block leg2 seat C2 via Karim hold
        await repository.acquireDirectSeatHolds(
          tripId: leg2Trip,
          seatIds: const <String>['${leg2Trip}_seat_C2'],
          owner: karim,
        );

        // Rahim attempts connecting hold where Leg 1 B2,C2 are free, Leg 2 B2 is free, Leg 2 C2 is held by Karim -> MUST roll back Leg 1 B2,C2 and Leg 2 B2!
        final failedAttempt = await repository.acquireConnectingSeatHolds(
          leg1TripId: leg1Trip,
          leg1SeatIds: const <String>[
            '${leg1Trip}_seat_B2',
            '${leg1Trip}_seat_C2',
          ],
          leg2TripId: leg2Trip,
          leg2SeatIds: const <String>[
            '${leg2Trip}_seat_B2',
            '${leg2Trip}_seat_C2',
          ],
          owner: rahim,
        );
        failedAttempt.fold(
          (Failure f) => expect(f.type, FailureType.conflict),
          (_) => fail('Expected full rollback on conflicting leg2 seat'),
        );

        final leg1AfterRollback = await repository.getTripSeatMap(
          tripId: leg1Trip,
          callerOwner: rahim,
        );
        expect(
          leg1AfterRollback
              .getOrElse(() => throw StateError('fail'))
              .heldBySelfCount,
          0,
        );

        // Acquire connecting holds on free seats B2 & D2 on both legs
        final t0 = clock.nowUtcMs();
        final successAttempt = await repository.acquireConnectingSeatHolds(
          leg1TripId: leg1Trip,
          leg1SeatIds: const <String>[
            '${leg1Trip}_seat_B2',
            '${leg1Trip}_seat_D2',
          ],
          leg2TripId: leg2Trip,
          leg2SeatIds: const <String>[
            '${leg2Trip}_seat_B2',
            '${leg2Trip}_seat_D2',
          ],
          owner: rahim,
        );
        expect(successAttempt.isRight(), isTrue);
        final connHold = successAttempt.getOrElse(
          () => throw StateError('fail'),
        );
        final expectedUtcMs = t0 + IBookingRepository.holdDurationMs;
        expect(
          connHold.sharedHoldExpiry.toUtc().millisecondsSinceEpoch,
          expectedUtcMs,
        );
        expect(
          connHold.leg1SeatMap.activeHoldExpiry!.toUtc().millisecondsSinceEpoch,
          expectedUtcMs,
        );
        expect(
          connHold.leg2SeatMap.activeHoldExpiry!.toUtc().millisecondsSinceEpoch,
          expectedUtcMs,
        );

        // Verify rows on both legs share exact hold_user_id and hold_expiry
        final leg1Rows = await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.status} = ?',
          whereArgs: <Object?>[leg1Trip, 'held'],
        );
        expect(leg1Rows.length, 2);
        for (final r in leg1Rows) {
          expect(r[TripSeatsCols.holdUserId], 'user_rahim');
          expect(r[TripSeatsCols.holdExpiry], expectedUtcMs);
        }

        // Karim cannot release both legs' holds (only Karim's own seat untouched; Rahim's seats preserved)
        final karimReleaseBoth = await repository.releaseSeatHolds(
          targets: const <SeatHoldReleaseTarget>[
            SeatHoldReleaseTarget(
              tripId: leg1Trip,
              seatIds: <String>['${leg1Trip}_seat_B2'],
            ),
            SeatHoldReleaseTarget(
              tripId: leg2Trip,
              seatIds: <String>['${leg2Trip}_seat_C2'],
            ),
          ],
          callerOwner: karim,
        );
        expect(karimReleaseBoth.isLeft(), isTrue);

        // Rahim safely releases only Rahim's holds on both legs (leaving Karim's C2 intact)
        final rahimReleaseBoth = await repository.releaseSeatHolds(
          targets: const <SeatHoldReleaseTarget>[
            SeatHoldReleaseTarget(tripId: leg1Trip),
            SeatHoldReleaseTarget(tripId: leg2Trip),
          ],
          callerOwner: rahim,
        );
        expect(rahimReleaseBoth.isRight(), isTrue);

        final karimSeatRow = (await db.query(
          DbTables.tripSeats,
          where: '${TripSeatsCols.id} = ?',
          whereArgs: <Object?>['${leg2Trip}_seat_C2'],
        )).first;
        expect(karimSeatRow[TripSeatsCols.holdUserId], 'user_karim');
      },
    );

    test(
      'two competing acquisitions cannot both own same seat and expired hold reclaims atomically',
      () async {
        const tripId = 'trip_dac_rjh_d0';
        const contestedSeat = '${tripId}_seat_B3';
        const rahimOnlySeat = '${tripId}_seat_C3';
        const karimOnlySeat = '${tripId}_seat_D3';

        final results = await Future.wait([
          repository.acquireDirectSeatHolds(
            tripId: tripId,
            seatIds: const <String>[rahimOnlySeat, contestedSeat],
            owner: rahim,
          ),
          repository.acquireDirectSeatHolds(
            tripId: tripId,
            seatIds: const <String>[karimOnlySeat, contestedSeat],
            owner: karim,
          ),
        ]);

        final successCount = results.where((r) => r.isRight()).length;
        final conflictCount = results
            .where(
              (r) =>
                  r.fold((f) => f.type == FailureType.conflict, (_) => false),
            )
            .length;
        expect(successCount, 1);
        expect(conflictCount, 1);

        // Advance 300,000 ms -> winner's hold expires! Verify returns holdExpired and challenger reclaims atomically.
        clock.currentUtcMs += IBookingRepository.holdDurationMs;
        final winner = results.first.isRight() ? rahim : karim;
        final loser = results.first.isRight() ? karim : rahim;

        final verifyExpired = await repository.verifyActiveSeatHolds(
          seatsByTrip: const <String, List<String>>{
            tripId: <String>[contestedSeat],
          },
          owner: winner,
        );
        verifyExpired.fold(
          (Failure f) => expect(f.type, FailureType.holdExpired),
          (_) => fail('Expected holdExpired once 300,000 ms elapsed'),
        );

        final reclaimedByLoser = await repository.acquireDirectSeatHolds(
          tripId: tripId,
          seatIds: const <String>[contestedSeat],
          owner: loser,
        );
        expect(reclaimedByLoser.isRight(), isTrue);
      },
    );
  });
}
