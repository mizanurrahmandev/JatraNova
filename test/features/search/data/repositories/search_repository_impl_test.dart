import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/database/seed/seed_data.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/search/data/datasources/search_local_datasource.dart';
import 'package:jatra_nova/features/search/data/repositories/search_repository_impl.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FixedSearchClock implements IBookingClock {
  const _FixedSearchClock(this._nowUtcMs);

  final int _nowUtcMs;

  @override
  int nowUtcMs() => _nowUtcMs;
}

void main() {
  late SearchRepositoryImpl repository;

  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    final db = await AppDatabase.instance.database;
    repository = SearchRepositoryImpl(SearchLocalDataSourceImpl(db));
  });

  tearDown(() async {
    await AppDatabase.resetConfiguration();
  });

  test(
    'getStops returns localized English and Bangla stops with popular first',
    () async {
      final enResult = await repository.getStops(languageCode: 'en');
      final bnResult = await repository.getStops(languageCode: 'bn');

      final enStops = enResult.getOrElse(
        () => throw StateError('Expected Right'),
      );
      final bnStops = bnResult.getOrElse(
        () => throw StateError('Expected Right'),
      );

      expect(enStops, isNotEmpty);
      expect(enStops.first.isPopular, isTrue);
      expect(enStops.any((s) => s.name == 'Dhaka'), isTrue);
      expect(bnStops.any((s) => s.name == 'ঢাকা'), isTrue);
    },
  );

  test(
    'searchTrips returns direct and same-operator connecting trips respecting seatCount',
    () async {
      final stops = (await repository.getStops(
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right'));
      final dhaka = stops.firstWhere((s) => s.id == 'stop_dac');
      final cgp = stops.firstWhere((s) => s.id == 'stop_cgp');
      final bogura = stops.firstWhere((s) => s.id == 'stop_bgr');

      final tomorrow = DateTime.now().add(const Duration(days: 1));

      // Direct Dhaka -> Chattogram with 2 adults + 1 child (3 seats) + 1 infant (0 seats).
      final directRes = await repository.searchTrips(
        criteria: SearchCriteria(
          originStop: dhaka,
          destinationStop: cgp,
          journeyDate: tomorrow,
          passengers: const PassengerBreakdown(
            adults: 2,
            children: 1,
            infants: 1,
          ),
        ),
        languageCode: 'en',
      );
      final directItems = directRes.getOrElse(
        () => throw StateError('Expected Right'),
      );
      expect(directItems, isNotEmpty);
      expect(directItems.every((r) => !r.isConnecting), isTrue);
      expect(directItems.every((r) => r.minAvailableSeats >= 3), isTrue);

      // Connecting Dhaka -> Rangpur -> Bogura on same operator.
      final connRes = await repository.searchTrips(
        criteria: SearchCriteria(
          originStop: dhaka,
          destinationStop: bogura,
          journeyDate: tomorrow,
          passengers: const PassengerBreakdown(adults: 1, children: 1),
        ),
        languageCode: 'en',
      );
      final connItems = connRes.getOrElse(
        () => throw StateError('Expected Right'),
      );
      expect(connItems.any((r) => r.isConnecting), isTrue);
      final connecting = connItems.firstWhere((r) => r.isConnecting);
      expect(connecting.legs.length, 2);
      expect(connecting.legs[0].operatorId, connecting.legs[1].operatorId);
      expect(connecting.bufferMinutes, inInclusiveRange(30, 240));
    },
  );

  test(
    'expired seat holds are treated as available and invalid passenger breakdowns return empty',
    () async {
      final db = await AppDatabase.instance.database;
      final stops = (await repository.getStops(
        languageCode: 'en',
      )).getOrElse(() => throw StateError('Expected Right'));
      final dhaka = stops.firstWhere((s) => s.id == 'stop_dac');
      final cgp = stops.firstWhere((s) => s.id == 'stop_cgp');
      final tomorrow = DateTime.now().add(const Duration(days: 1));

      final baseRes = await repository.searchTrips(
        criteria: SearchCriteria(
          originStop: dhaka,
          destinationStop: cgp,
          journeyDate: tomorrow,
        ),
        languageCode: 'en',
      );
      final baseItems = baseRes.getOrElse(
        () => throw StateError('Expected Right'),
      );
      expect(baseItems, isNotEmpty);
      final targetTrip = baseItems.first;
      final initialSeats = targetTrip.minAvailableSeats;

      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final tripSeats = await db.query(
        DbTables.tripSeats,
        where: '${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.status} = ?',
        whereArgs: <Object?>[targetTrip.id, 'available'],
        limit: 2,
      );
      expect(tripSeats.length, 2);

      // 1 active hold (future expiry) and 1 expired hold (past expiry).
      await db.update(
        DbTables.tripSeats,
        <String, Object?>{
          TripSeatsCols.status: 'held',
          TripSeatsCols.holdSessionId: 'guest_active',
          TripSeatsCols.holdExpiry: nowMs + 600000,
        },
        where: '${TripSeatsCols.id} = ?',
        whereArgs: <Object?>[tripSeats[0][TripSeatsCols.id]],
      );
      await db.update(
        DbTables.tripSeats,
        <String, Object?>{
          TripSeatsCols.status: 'held',
          TripSeatsCols.holdSessionId: 'guest_expired',
          TripSeatsCols.holdExpiry: nowMs - 60000,
        },
        where: '${TripSeatsCols.id} = ?',
        whereArgs: <Object?>[tripSeats[1][TripSeatsCols.id]],
      );

      final afterRes = await repository.searchTrips(
        criteria: SearchCriteria(
          originStop: dhaka,
          destinationStop: cgp,
          journeyDate: tomorrow,
        ),
        languageCode: 'en',
      );
      final updatedTrip = afterRes
          .getOrElse(() => throw StateError('Expected Right'))
          .firstWhere((t) => t.id == targetTrip.id);
      // Only the active hold reduces availability by 1; the expired hold remains available.
      expect(updatedTrip.minAvailableSeats, initialSeats - 1);

      // Invalid passenger combinations (5 seats, 0 adults, or infants > adults) return empty.
      for (final invalid in const <PassengerBreakdown>[
        PassengerBreakdown(adults: 2, children: 3, infants: 0),
        PassengerBreakdown(adults: 0, children: 1, infants: 0),
        PassengerBreakdown(adults: 1, children: 0, infants: 2),
      ]) {
        final invalidRes = await repository.searchTrips(
          criteria: SearchCriteria(
            originStop: dhaka,
            destinationStop: cgp,
            journeyDate: tomorrow,
            passengers: invalid,
          ),
          languageCode: 'en',
        );
        expect(
          invalidRes.getOrElse(() => throw StateError('Expected Right')),
          isEmpty,
        );
      }
    },
  );

  group('Date-time boundary & Bangladesh UTC+6 anchoring', () {
    test(
      'SeedData.computeNextLocalDayStartUtcMs handles Bangladesh UTC+6 midnight boundary cleanly even when UTC date differs from local date',
      () {
        const bdOffset = Duration(hours: 6);

        // 2026-12-10 23:59:59 +06:00 == 2026-12-10 17:59:59Z (same UTC & BD day Dec 10)
        // Next BD local day start: 2026-12-11 00:00:00 +06:00 == 2026-12-10 18:00:00Z.
        final beforeBdMidnightUtcMs = DateTime.utc(
          2026,
          12,
          10,
          17,
          59,
          59,
        ).millisecondsSinceEpoch;
        expect(
          SeedData.computeNextLocalDayStartUtcMs(
            beforeBdMidnightUtcMs,
            timeZoneOffset: bdOffset,
          ),
          DateTime.utc(2026, 12, 10, 18, 0, 0).millisecondsSinceEpoch,
        );

        // 2026-12-11 00:00:00 +06:00 == 2026-12-10 18:00:00Z (UTC date is 10, BD date is 11)
        // Next BD local day start: 2026-12-12 00:00:00 +06:00 == 2026-12-11 18:00:00Z.
        final atBdMidnightUtcMs = DateTime.utc(
          2026,
          12,
          10,
          18,
          0,
          0,
        ).millisecondsSinceEpoch;
        expect(
          SeedData.computeNextLocalDayStartUtcMs(
            atBdMidnightUtcMs,
            timeZoneOffset: bdOffset,
          ),
          DateTime.utc(2026, 12, 11, 18, 0, 0).millisecondsSinceEpoch,
        );

        // 2026-12-11 00:30:00 +06:00 == 2026-12-10 18:30:00Z (window that previously failed)
        final postMidnightBdUtcMs = DateTime.utc(
          2026,
          12,
          10,
          18,
          30,
          0,
        ).millisecondsSinceEpoch;
        expect(
          SeedData.computeNextLocalDayStartUtcMs(
            postMidnightBdUtcMs,
            timeZoneOffset: bdOffset,
          ),
          DateTime.utc(2026, 12, 11, 18, 0, 0).millisecondsSinceEpoch,
        );
      },
    );

    test(
      'fixed post-midnight anchor returns _d0 direct, connecting, and sleeper trips for local tomorrow and respects local day boundaries',
      () async {
        final fixedLocalAnchor = DateTime(2026, 12, 11, 0, 30);
        final fixedAnchorUtcMs = fixedLocalAnchor
            .toUtc()
            .millisecondsSinceEpoch;
        final targetLocalDate = DateTime(2026, 12, 12);

        await AppDatabase.configureForTesting(
          databaseFactory: databaseFactoryFfi,
          databasePath: inMemoryDatabasePath,
          seedNowUtcMs: fixedAnchorUtcMs,
        );
        final fixedDb = await AppDatabase.instance.database;
        final fixedRepo = SearchRepositoryImpl(
          SearchLocalDataSourceImpl(
            fixedDb,
            _FixedSearchClock(fixedAnchorUtcMs),
          ),
        );

        final stops = (await fixedRepo.getStops(
          languageCode: 'en',
        )).getOrElse(() => throw StateError('Expected Right'));
        final dhaka = stops.firstWhere((s) => s.id == 'stop_dac');
        final cgp = stops.firstWhere((s) => s.id == 'stop_cgp');
        final bogura = stops.firstWhere((s) => s.id == 'stop_bgr');
        final sylhet = stops.firstWhere((s) => s.id == 'stop_zyl');

        final directRes = (await fixedRepo.searchTrips(
          criteria: SearchCriteria(
            originStop: dhaka,
            destinationStop: cgp,
            journeyDate: targetLocalDate,
          ),
          languageCode: 'en',
        )).getOrElse(() => throw StateError('Expected Right'));
        expect(directRes.any((r) => r.id == 'trip_dac_cgp_d0'), isTrue);

        final connRes = (await fixedRepo.searchTrips(
          criteria: SearchCriteria(
            originStop: dhaka,
            destinationStop: bogura,
            journeyDate: targetLocalDate,
          ),
          languageCode: 'en',
        )).getOrElse(() => throw StateError('Expected Right'));
        expect(
          connRes.any((r) => r.id == 'trip_dac_rnp_d0_trip_rnp_bgr_d0'),
          isTrue,
        );

        final sleeperRes = (await fixedRepo.searchTrips(
          criteria: SearchCriteria(
            originStop: dhaka,
            destinationStop: sylhet,
            journeyDate: targetLocalDate,
          ),
          languageCode: 'en',
        )).getOrElse(() => throw StateError('Expected Right'));
        expect(sleeperRes.any((r) => r.id == 'trip_dac_zyl_d0'), isTrue);

        // Dec 11 (local today) must NOT include any Dec 12 _d0 trips.
        final todayRes = (await fixedRepo.searchTrips(
          criteria: SearchCriteria(
            originStop: dhaka,
            destinationStop: cgp,
            journeyDate: DateTime(2026, 12, 11),
          ),
          languageCode: 'en',
        )).getOrElse(() => throw StateError('Expected Right'));
        expect(todayRes.any((r) => r.id == 'trip_dac_cgp_d0'), isFalse);

        // Dec 13 (local day + 2) must return _d1, not _d0.
        final dayAfterRes = (await fixedRepo.searchTrips(
          criteria: SearchCriteria(
            originStop: dhaka,
            destinationStop: cgp,
            journeyDate: DateTime(2026, 12, 13),
          ),
          languageCode: 'en',
        )).getOrElse(() => throw StateError('Expected Right'));
        expect(dayAfterRes.any((r) => r.id == 'trip_dac_cgp_d0'), isFalse);
        expect(dayAfterRes.any((r) => r.id == 'trip_dac_cgp_d1'), isTrue);
      },
    );
  });
}
