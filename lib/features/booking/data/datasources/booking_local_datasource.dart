import 'dart:math' as math;

import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/data/models/trip_details_model.dart';
import 'package:jatra_nova/features/booking/data/models/trip_seat_model.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:sqflite/sqflite.dart';

/// Internal typed exception thrown inside SQLite transactions to trigger clean
/// atomic rollbacks and preserve structured [Failure] semantics.
class BookingLocalException implements Exception {
  const BookingLocalException(this.failure);

  final Failure failure;
}

/// Raw connection details tuple returned by [IBookingLocalDataSource].
class ConnectionDetailsRecord {
  const ConnectionDetailsRecord({
    required this.leg1,
    required this.leg2,
    required this.rule,
    required this.bufferMinutes,
    required this.minAvailableSeats,
  });

  final TripDetailsModel leg1;
  final TripDetailsModel leg2;
  final ConnectionRuleModel rule;
  final int bufferMinutes;
  final int minAvailableSeats;
}

/// Raw connecting hold acquisition payload returned by [IBookingLocalDataSource].
class ConnectingHoldRecord {
  const ConnectingHoldRecord({
    required this.leg1Seats,
    required this.leg2Seats,
    required this.sharedHoldExpiryUtcMs,
    required this.readTimestampUtcMs,
  });

  final List<TripSeatModel> leg1Seats;
  final List<TripSeatModel> leg2Seats;
  final int sharedHoldExpiryUtcMs;
  final int readTimestampUtcMs;
}

/// Raw seat map payload returned by [IBookingLocalDataSource].
class TripSeatMapRecord {
  const TripSeatMapRecord({
    required this.seats,
    required this.readTimestampUtcMs,
  });

  final List<TripSeatModel> seats;
  final int readTimestampUtcMs;
}

abstract class IBookingLocalDataSource {
  Future<TripDetailsModel> fetchTripDetails({required String tripId});

  Future<ConnectionDetailsRecord> fetchConnectionDetails({
    required String leg1TripId,
    required String leg2TripId,
  });

  Future<TripSeatMapRecord> getTripSeatMap({required String tripId});

  Future<TripSeatMapRecord> acquireDirectSeatHolds({
    required String tripId,
    required List<String> seatIds,
    required SeatHoldOwner owner,
  });

  Future<ConnectingHoldRecord> acquireConnectingSeatHolds({
    required String leg1TripId,
    required List<String> leg1SeatIds,
    required String leg2TripId,
    required List<String> leg2SeatIds,
    required SeatHoldOwner owner,
  });

  Future<void> releaseSeatHolds({
    required List<SeatHoldReleaseTarget> targets,
    SeatHoldOwner? callerOwner,
  });

  Future<int> verifyActiveSeatHolds({
    required Map<String, List<String>> seatsByTrip,
    required SeatHoldOwner owner,
  });
}

@LazySingleton(as: IBookingLocalDataSource)
class BookingLocalDataSourceImpl implements IBookingLocalDataSource {
  BookingLocalDataSourceImpl(this._database, this._clock);

  final Database _database;
  final IBookingClock _clock;

  static const List<String> _seatColumns = <String>[
    TripSeatsCols.id,
    TripSeatsCols.tripId,
    TripSeatsCols.seatNumber,
    TripSeatsCols.seatClass,
    TripSeatsCols.status,
    TripSeatsCols.holdUserId,
    TripSeatsCols.holdSessionId,
    TripSeatsCols.holdExpiry,
    TripSeatsCols.bookingId,
  ];

  @override
  Future<TripDetailsModel> fetchTripDetails({required String tripId}) {
    final nowUtcMs = _clock.nowUtcMs();
    return _fetchTripDetailsInExecutor(
      executor: _database,
      tripId: tripId,
      nowUtcMs: nowUtcMs,
    );
  }

  @override
  Future<ConnectionDetailsRecord> fetchConnectionDetails({
    required String leg1TripId,
    required String leg2TripId,
  }) {
    final nowUtcMs = _clock.nowUtcMs();
    return _fetchAndValidateConnectionInExecutor(
      executor: _database,
      leg1TripId: leg1TripId,
      leg2TripId: leg2TripId,
      nowUtcMs: nowUtcMs,
    );
  }

  @override
  Future<TripSeatMapRecord> getTripSeatMap({required String tripId}) {
    final nowUtcMs = _clock.nowUtcMs();
    return _database.transaction((Transaction txn) async {
      await _requireActiveTrip(txn, tripId);
      await _reclaimExpiredHolds(txn, tripId: tripId, nowUtcMs: nowUtcMs);
      final seats = await _fetchSeatsForTrip(txn, tripId);
      return TripSeatMapRecord(seats: seats, readTimestampUtcMs: nowUtcMs);
    });
  }

  @override
  Future<TripSeatMapRecord> acquireDirectSeatHolds({
    required String tripId,
    required List<String> seatIds,
    required SeatHoldOwner owner,
  }) {
    final nowUtcMs = _clock.nowUtcMs();
    return _database.transaction((Transaction txn) async {
      await _requireActiveTrip(txn, tripId);
      await _reclaimExpiredHolds(txn, tripId: tripId, nowUtcMs: nowUtcMs);

      final allSeats = await _fetchSeatsForTrip(txn, tripId);
      _validateSeatsEligibleForHold(
        tripSeats: allSeats,
        requestedSeatIds: seatIds,
        owner: owner,
        nowUtcMs: nowUtcMs,
      );

      final existingExpiry = _findEarliestActiveOwnerExpiry(
        seatLists: <List<TripSeatModel>>[allSeats],
        owner: owner,
        nowUtcMs: nowUtcMs,
      );
      final targetHoldExpiry =
          existingExpiry ?? (nowUtcMs + IBookingRepository.holdDurationMs);

      await _applySeatHoldsInTxn(
        txn: txn,
        tripId: tripId,
        seatIds: seatIds,
        owner: owner,
        targetHoldExpiryUtcMs: targetHoldExpiry,
        nowUtcMs: nowUtcMs,
      );

      final updatedSeats = await _fetchSeatsForTrip(txn, tripId);
      return TripSeatMapRecord(
        seats: updatedSeats,
        readTimestampUtcMs: nowUtcMs,
      );
    });
  }

  @override
  Future<ConnectingHoldRecord> acquireConnectingSeatHolds({
    required String leg1TripId,
    required List<String> leg1SeatIds,
    required String leg2TripId,
    required List<String> leg2SeatIds,
    required SeatHoldOwner owner,
  }) {
    final nowUtcMs = _clock.nowUtcMs();
    return _database.transaction((Transaction txn) async {
      await _fetchAndValidateConnectionInExecutor(
        executor: txn,
        leg1TripId: leg1TripId,
        leg2TripId: leg2TripId,
        nowUtcMs: nowUtcMs,
      );

      await _reclaimExpiredHolds(txn, tripId: leg1TripId, nowUtcMs: nowUtcMs);
      await _reclaimExpiredHolds(txn, tripId: leg2TripId, nowUtcMs: nowUtcMs);

      final leg1Seats = await _fetchSeatsForTrip(txn, leg1TripId);
      final leg2Seats = await _fetchSeatsForTrip(txn, leg2TripId);

      _validateSeatsEligibleForHold(
        tripSeats: leg1Seats,
        requestedSeatIds: leg1SeatIds,
        owner: owner,
        nowUtcMs: nowUtcMs,
      );
      _validateSeatsEligibleForHold(
        tripSeats: leg2Seats,
        requestedSeatIds: leg2SeatIds,
        owner: owner,
        nowUtcMs: nowUtcMs,
      );

      final existingExpiry = _findEarliestActiveOwnerExpiry(
        seatLists: <List<TripSeatModel>>[leg1Seats, leg2Seats],
        owner: owner,
        nowUtcMs: nowUtcMs,
      );
      final sharedHoldExpiry =
          existingExpiry ?? (nowUtcMs + IBookingRepository.holdDurationMs);

      await _applySeatHoldsInTxn(
        txn: txn,
        tripId: leg1TripId,
        seatIds: leg1SeatIds,
        owner: owner,
        targetHoldExpiryUtcMs: sharedHoldExpiry,
        nowUtcMs: nowUtcMs,
      );
      await _applySeatHoldsInTxn(
        txn: txn,
        tripId: leg2TripId,
        seatIds: leg2SeatIds,
        owner: owner,
        targetHoldExpiryUtcMs: sharedHoldExpiry,
        nowUtcMs: nowUtcMs,
      );

      final updatedLeg1 = await _fetchSeatsForTrip(txn, leg1TripId);
      final updatedLeg2 = await _fetchSeatsForTrip(txn, leg2TripId);
      return ConnectingHoldRecord(
        leg1Seats: updatedLeg1,
        leg2Seats: updatedLeg2,
        sharedHoldExpiryUtcMs: sharedHoldExpiry,
        readTimestampUtcMs: nowUtcMs,
      );
    });
  }

  @override
  Future<void> releaseSeatHolds({
    required List<SeatHoldReleaseTarget> targets,
    SeatHoldOwner? callerOwner,
  }) {
    final nowUtcMs = _clock.nowUtcMs();
    return _database.transaction((Transaction txn) async {
      for (final target in targets) {
        await _requireActiveTrip(txn, target.tripId);
        await _reclaimExpiredHolds(
          txn,
          tripId: target.tripId,
          nowUtcMs: nowUtcMs,
        );

        final requestedSeatIds = target.seatIds;
        if (requestedSeatIds == null) {
          if (callerOwner == null) {
            continue;
          }
          await _releaseAllOwnedHoldsOnTrip(
            txn: txn,
            tripId: target.tripId,
            owner: callerOwner,
          );
          continue;
        }

        final seats = await _fetchSeatsForTrip(txn, target.tripId);
        final byId = <String, TripSeatModel>{
          for (final seat in seats) seat.id: seat,
        };

        for (final seatId in requestedSeatIds) {
          final seat = byId[seatId];
          if (seat == null) {
            throw const BookingLocalException(
              Failure(type: FailureType.validation, code: 'invalid_seat'),
            );
          }
          if (seat.isActivelyHeldAt(nowUtcMs)) {
            if (callerOwner == null || !seat.isOwnedBy(callerOwner)) {
              throw const BookingLocalException(
                Failure(
                  type: FailureType.unauthorized,
                  code: 'hold_ownership_conflict',
                ),
              );
            }
            await _releaseSingleOwnedSeat(
              txn: txn,
              tripId: target.tripId,
              seatId: seatId,
              owner: callerOwner,
            );
          }
        }
      }
    });
  }

  @override
  Future<int> verifyActiveSeatHolds({
    required Map<String, List<String>> seatsByTrip,
    required SeatHoldOwner owner,
  }) {
    final nowUtcMs = _clock.nowUtcMs();
    return _database.transaction((Transaction txn) async {
      int? earliestExpiry;
      for (final entry in seatsByTrip.entries) {
        final tripId = entry.key;
        final requestedSeatIds = entry.value;

        await _requireActiveTrip(txn, tripId);
        await _reclaimExpiredHolds(txn, tripId: tripId, nowUtcMs: nowUtcMs);

        final seats = await _fetchSeatsForTrip(txn, tripId);
        final byId = <String, TripSeatModel>{
          for (final seat in seats) seat.id: seat,
        };

        for (final seatId in requestedSeatIds) {
          final seat = byId[seatId];
          if (seat == null) {
            throw const BookingLocalException(
              Failure(type: FailureType.validation, code: 'invalid_seat'),
            );
          }
          if (seat.rawStatus == 'available') {
            throw const BookingLocalException(
              Failure(type: FailureType.holdExpired, code: 'hold_expired'),
            );
          }
          if (seat.rawStatus == 'blocked' || seat.rawStatus == 'booked') {
            throw const BookingLocalException(
              Failure(type: FailureType.conflict, code: 'seat_unavailable'),
            );
          }
          if (!seat.isActivelyHeldAt(nowUtcMs)) {
            throw const BookingLocalException(
              Failure(type: FailureType.holdExpired, code: 'hold_expired'),
            );
          }
          if (!seat.isOwnedBy(owner)) {
            throw const BookingLocalException(
              Failure(
                type: FailureType.conflict,
                code: 'hold_ownership_conflict',
              ),
            );
          }
          final expiry = seat.holdExpiryUtcMs!;
          if (earliestExpiry == null || expiry < earliestExpiry) {
            earliestExpiry = expiry;
          }
        }
      }

      if (earliestExpiry == null) {
        throw const BookingLocalException(
          Failure(type: FailureType.holdExpired, code: 'hold_expired'),
        );
      }
      return earliestExpiry;
    });
  }

  Future<void> _requireActiveTrip(
    DatabaseExecutor executor,
    String tripId,
  ) async {
    final rows = await executor.query(
      DbTables.trips,
      columns: <String>[TripsCols.id],
      where: '${TripsCols.id} = ? AND ${TripsCols.isActive} = 1',
      whereArgs: <Object?>[tripId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const BookingLocalException(
        Failure(type: FailureType.notFound, code: 'trip_not_found'),
      );
    }
  }

  Future<TripDetailsModel> _fetchTripDetailsInExecutor({
    required DatabaseExecutor executor,
    required String tripId,
    required int nowUtcMs,
  }) async {
    final rows = await executor.rawQuery(
      '''
      SELECT
        t.${TripsCols.id} AS trip_id,
        t.${TripsCols.routeId} AS route_id,
        t.${TripsCols.operatorId} AS operator_id,
        o.${BusOperatorsCols.nameEn} AS operator_name_en,
        o.${BusOperatorsCols.nameBn} AS operator_name_bn,
        o.${BusOperatorsCols.logoPath} AS operator_logo_path,
        o.${BusOperatorsCols.isVerified} AS operator_is_verified,
        o.${BusOperatorsCols.allowsExchange} AS operator_allows_exchange,
        o.${BusOperatorsCols.exchangeCutoffMinutes} AS operator_exchange_cutoff_minutes,
        o.${BusOperatorsCols.cancellationPolicyJson} AS operator_cancellation_policy_json,
        t.${TripsCols.busNameEn} AS bus_name_en,
        t.${TripsCols.busNameBn} AS bus_name_bn,
        t.${TripsCols.busType} AS bus_type,
        t.${TripsCols.originStopId} AS origin_stop_id,
        orig.${StopsCols.cityCode} AS origin_city_code,
        orig.${StopsCols.nameEn} AS origin_name_en,
        orig.${StopsCols.nameBn} AS origin_name_bn,
        t.${TripsCols.boardingPointEn} AS boarding_point_en,
        t.${TripsCols.boardingPointBn} AS boarding_point_bn,
        t.${TripsCols.destinationStopId} AS destination_stop_id,
        dest.${StopsCols.cityCode} AS destination_city_code,
        dest.${StopsCols.nameEn} AS destination_name_en,
        dest.${StopsCols.nameBn} AS destination_name_bn,
        t.${TripsCols.dropOffPointEn} AS drop_off_point_en,
        t.${TripsCols.dropOffPointBn} AS drop_off_point_bn,
        t.${TripsCols.departureAt} AS departure_at,
        t.${TripsCols.arrivalAt} AS arrival_at,
        t.${TripsCols.facilitiesJson} AS facilities_json,
        t.${TripsCols.fareMinor} AS fare_minor,
        t.${TripsCols.totalSeats} AS total_seats,
        (
          SELECT COUNT(*)
          FROM ${DbTables.tripSeats} ts
          WHERE ts.${TripSeatsCols.tripId} = t.${TripsCols.id}
            AND (
              ts.${TripSeatsCols.status} = 'available'
              OR (ts.${TripSeatsCols.status} = 'held' AND ts.${TripSeatsCols.holdExpiry} <= ?)
            )
        ) AS available_seats
      FROM ${DbTables.trips} t
      INNER JOIN ${DbTables.busOperators} o
        ON o.${BusOperatorsCols.id} = t.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = t.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = t.${TripsCols.destinationStopId}
      WHERE t.${TripsCols.id} = ?
        AND t.${TripsCols.isActive} = 1
      LIMIT 1
      ''',
      <Object?>[nowUtcMs, tripId],
    );

    if (rows.isNotEmpty) {
      return TripDetailsModel.fromMap(rows.first);
    }

    await _requireActiveTrip(executor, tripId);
    // Trip row exists and is active, meaning joined operator/stop data is missing.
    throw const BookingLocalException(
      Failure(type: FailureType.notFound, code: 'operator_not_found'),
    );
  }

  Future<ConnectionDetailsRecord> _fetchAndValidateConnectionInExecutor({
    required DatabaseExecutor executor,
    required String leg1TripId,
    required String leg2TripId,
    required int nowUtcMs,
  }) async {
    if (leg1TripId == leg2TripId) {
      throw const BookingLocalException(
        Failure(
          type: FailureType.validation,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    final leg1 = await _fetchTripDetailsInExecutor(
      executor: executor,
      tripId: leg1TripId,
      nowUtcMs: nowUtcMs,
    );
    final leg2 = await _fetchTripDetailsInExecutor(
      executor: executor,
      tripId: leg2TripId,
      nowUtcMs: nowUtcMs,
    );

    if (leg1.operatorId != leg2.operatorId) {
      throw const BookingLocalException(
        Failure(
          type: FailureType.notEligible,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    if (leg1.destinationStopId != leg2.originStopId) {
      throw const BookingLocalException(
        Failure(
          type: FailureType.notEligible,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    if (leg1.arrivalAtUtcMs >= leg2.departureAtUtcMs) {
      throw const BookingLocalException(
        Failure(
          type: FailureType.notEligible,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    final ruleRows = await executor.query(
      DbTables.connectionRules,
      columns: <String>[
        ConnectionRulesCols.id,
        ConnectionRulesCols.hubStopId,
        ConnectionRulesCols.operatorId,
        ConnectionRulesCols.minBufferMinutes,
        ConnectionRulesCols.maxBufferMinutes,
        ConnectionRulesCols.transferInstructionsEn,
        ConnectionRulesCols.transferInstructionsBn,
      ],
      where:
          '${ConnectionRulesCols.hubStopId} = ? '
          'AND ${ConnectionRulesCols.isActive} = 1 '
          'AND (${ConnectionRulesCols.operatorId} IS NULL OR ${ConnectionRulesCols.operatorId} = ?)',
      whereArgs: <Object?>[leg1.destinationStopId, leg1.operatorId],
      orderBy:
          'CASE WHEN ${ConnectionRulesCols.operatorId} IS NOT NULL THEN 0 ELSE 1 END ASC',
      limit: 1,
    );

    if (ruleRows.isEmpty) {
      throw const BookingLocalException(
        Failure(
          type: FailureType.notEligible,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    final rule = ConnectionRuleModel.fromMap(ruleRows.first);
    final diffMs = leg2.departureAtUtcMs - leg1.arrivalAtUtcMs;
    final minMs = rule.minBufferMinutes * 60000;
    final maxMs = rule.maxBufferMinutes * 60000;
    if (diffMs < minMs || diffMs > maxMs) {
      throw const BookingLocalException(
        Failure(
          type: FailureType.notEligible,
          code: 'invalid_connecting_journey',
        ),
      );
    }

    return ConnectionDetailsRecord(
      leg1: leg1,
      leg2: leg2,
      rule: rule,
      bufferMinutes: diffMs ~/ 60000,
      minAvailableSeats: math.min(leg1.availableSeats, leg2.availableSeats),
    );
  }

  Future<void> _reclaimExpiredHolds(
    DatabaseExecutor executor, {
    required String tripId,
    required int nowUtcMs,
  }) async {
    await executor.update(
      DbTables.tripSeats,
      <String, Object?>{
        TripSeatsCols.status: 'available',
        TripSeatsCols.holdUserId: null,
        TripSeatsCols.holdSessionId: null,
        TripSeatsCols.holdExpiry: null,
      },
      where:
          '${TripSeatsCols.tripId} = ? '
          'AND ${TripSeatsCols.status} = ? '
          'AND ${TripSeatsCols.holdExpiry} <= ?',
      whereArgs: <Object?>[tripId, 'held', nowUtcMs],
    );
  }

  Future<List<TripSeatModel>> _fetchSeatsForTrip(
    DatabaseExecutor executor,
    String tripId,
  ) async {
    final rows = await executor.query(
      DbTables.tripSeats,
      columns: _seatColumns,
      where: '${TripSeatsCols.tripId} = ?',
      whereArgs: <Object?>[tripId],
    );
    final models = rows.map(TripSeatModel.fromMap).toList(growable: false);
    models.sort(TripSeatModel.compareSeatNumbers);
    return List<TripSeatModel>.unmodifiable(models);
  }

  void _validateSeatsEligibleForHold({
    required List<TripSeatModel> tripSeats,
    required List<String> requestedSeatIds,
    required SeatHoldOwner owner,
    required int nowUtcMs,
  }) {
    final byId = <String, TripSeatModel>{
      for (final seat in tripSeats) seat.id: seat,
    };

    for (final seatId in requestedSeatIds) {
      final seat = byId[seatId];
      if (seat == null) {
        throw const BookingLocalException(
          Failure(type: FailureType.validation, code: 'invalid_seat'),
        );
      }

      if (seat.rawStatus == 'available' || seat.isHoldExpiredAt(nowUtcMs)) {
        continue;
      }

      if (seat.rawStatus == 'blocked' || seat.rawStatus == 'booked') {
        throw const BookingLocalException(
          Failure(type: FailureType.conflict, code: 'seat_unavailable'),
        );
      }

      if (seat.rawStatus == 'held' && !seat.isOwnedBy(owner)) {
        throw const BookingLocalException(
          Failure(type: FailureType.conflict, code: 'hold_ownership_conflict'),
        );
      }
    }
  }

  int? _findEarliestActiveOwnerExpiry({
    required List<List<TripSeatModel>> seatLists,
    required SeatHoldOwner owner,
    required int nowUtcMs,
  }) {
    int? earliestExpiry;
    for (final list in seatLists) {
      for (final seat in list) {
        if (seat.isActivelyHeldAt(nowUtcMs) && seat.isOwnedBy(owner)) {
          final expiry = seat.holdExpiryUtcMs!;
          if (earliestExpiry == null || expiry < earliestExpiry) {
            earliestExpiry = expiry;
          }
        }
      }
    }
    return earliestExpiry;
  }

  Future<void> _applySeatHoldsInTxn({
    required Transaction txn,
    required String tripId,
    required List<String> seatIds,
    required SeatHoldOwner owner,
    required int targetHoldExpiryUtcMs,
    required int nowUtcMs,
  }) async {
    for (final seatId in seatIds) {
      final affected = await txn.rawUpdate(
        '''
        UPDATE ${DbTables.tripSeats}
        SET ${TripSeatsCols.status} = ?,
            ${TripSeatsCols.holdUserId} = ?,
            ${TripSeatsCols.holdSessionId} = ?,
            ${TripSeatsCols.holdExpiry} = ?
        WHERE ${TripSeatsCols.id} = ?
          AND ${TripSeatsCols.tripId} = ?
          AND (
            ${TripSeatsCols.status} = ?
            OR (
              ${TripSeatsCols.status} = ?
              AND ${TripSeatsCols.holdExpiry} > ?
              AND (
                (? IS NOT NULL AND ${TripSeatsCols.holdUserId} = ? AND ${TripSeatsCols.holdSessionId} IS NULL)
                OR (? IS NULL AND ${TripSeatsCols.holdSessionId} = ? AND ${TripSeatsCols.holdUserId} IS NULL)
              )
            )
          )
        ''',
        <Object?>[
          'held',
          owner.userId,
          owner.guestSessionId,
          targetHoldExpiryUtcMs,
          seatId,
          tripId,
          'available',
          'held',
          nowUtcMs,
          owner.userId,
          owner.userId,
          owner.userId,
          owner.guestSessionId,
        ],
      );
      if (affected != 1) {
        throw const BookingLocalException(
          Failure(type: FailureType.conflict, code: 'seat_unavailable'),
        );
      }
    }
  }

  Future<void> _releaseAllOwnedHoldsOnTrip({
    required Transaction txn,
    required String tripId,
    required SeatHoldOwner owner,
  }) async {
    final ownerWhere = owner.isAuthenticated
        ? '${TripSeatsCols.holdUserId} = ? AND ${TripSeatsCols.holdSessionId} IS NULL'
        : '${TripSeatsCols.holdSessionId} = ? AND ${TripSeatsCols.holdUserId} IS NULL';
    final ownerArg = owner.isAuthenticated
        ? owner.userId
        : owner.guestSessionId;

    await txn.update(
      DbTables.tripSeats,
      <String, Object?>{
        TripSeatsCols.status: 'available',
        TripSeatsCols.holdUserId: null,
        TripSeatsCols.holdSessionId: null,
        TripSeatsCols.holdExpiry: null,
      },
      where:
          '${TripSeatsCols.tripId} = ? AND ${TripSeatsCols.status} = ? AND $ownerWhere',
      whereArgs: <Object?>[tripId, 'held', ownerArg],
    );
  }

  Future<void> _releaseSingleOwnedSeat({
    required Transaction txn,
    required String tripId,
    required String seatId,
    required SeatHoldOwner owner,
  }) async {
    final ownerWhere = owner.isAuthenticated
        ? '${TripSeatsCols.holdUserId} = ? AND ${TripSeatsCols.holdSessionId} IS NULL'
        : '${TripSeatsCols.holdSessionId} = ? AND ${TripSeatsCols.holdUserId} IS NULL';
    final ownerArg = owner.isAuthenticated
        ? owner.userId
        : owner.guestSessionId;

    await txn.update(
      DbTables.tripSeats,
      <String, Object?>{
        TripSeatsCols.status: 'available',
        TripSeatsCols.holdUserId: null,
        TripSeatsCols.holdSessionId: null,
        TripSeatsCols.holdExpiry: null,
      },
      where:
          '${TripSeatsCols.id} = ? '
          'AND ${TripSeatsCols.tripId} = ? '
          'AND ${TripSeatsCols.status} = ? '
          'AND $ownerWhere',
      whereArgs: <Object?>[seatId, tripId, 'held', ownerArg],
    );
  }
}
