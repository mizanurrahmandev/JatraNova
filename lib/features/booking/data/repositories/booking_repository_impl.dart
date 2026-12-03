import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/data/datasources/booking_local_datasource.dart';
import 'package:jatra_nova/features/booking/data/models/trip_seat_model.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/repositories/i_booking_repository.dart';
import 'package:sqflite/sqflite.dart';

@LazySingleton(as: IBookingRepository)
class BookingRepositoryImpl implements IBookingRepository {
  BookingRepositoryImpl(this._localDataSource);

  final IBookingLocalDataSource _localDataSource;

  TripSeatMapEntity _toSeatMapEntity({
    required String tripId,
    required List<TripSeatModel> models,
    required int nowUtcMs,
    SeatHoldOwner? callerOwner,
  }) {
    final entities = models
        .map(
          (TripSeatModel m) =>
              m.toEntity(nowUtcMs: nowUtcMs, callerOwner: callerOwner),
        )
        .toList(growable: false);

    DateTime? activeHoldExpiry;
    for (final seat in entities) {
      if (seat.status == SeatAvailabilityStatus.heldBySelf &&
          seat.holdExpiry != null) {
        if (activeHoldExpiry == null ||
            seat.holdExpiry!.isBefore(activeHoldExpiry)) {
          activeHoldExpiry = seat.holdExpiry;
        }
      }
    }

    return TripSeatMapEntity(
      tripId: tripId,
      seats: List<TripSeatEntity>.unmodifiable(entities),
      activeHoldExpiry: activeHoldExpiry,
    );
  }

  Failure _mapException(Object error, {required String fallbackCode}) {
    if (error is BookingLocalException) {
      return error.failure;
    }
    if (error is DatabaseException) {
      if (error.isUniqueConstraintError()) {
        return const Failure(
          type: FailureType.conflict,
          code: 'seat_unavailable',
        );
      }
      return const Failure(
        type: FailureType.database,
        code: 'database_transaction_failed',
      );
    }
    return Failure(type: FailureType.unknown, code: fallbackCode);
  }

  @override
  Future<Either<Failure, TripDetailsEntity>> getTripDetails({
    required String tripId,
    required String languageCode,
  }) async {
    try {
      final model = await _localDataSource.fetchTripDetails(tripId: tripId);
      return Right<Failure, TripDetailsEntity>(
        model.toEntity(languageCode: languageCode),
      );
    } catch (error) {
      return Left<Failure, TripDetailsEntity>(
        _mapException(error, fallbackCode: 'trip_details_load_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, ConnectionDetailsEntity>> getConnectionDetails({
    required String leg1TripId,
    required String leg2TripId,
    required String languageCode,
  }) async {
    try {
      final record = await _localDataSource.fetchConnectionDetails(
        leg1TripId: leg1TripId,
        leg2TripId: leg2TripId,
      );
      final leg1Entity = record.leg1.toEntity(languageCode: languageCode);
      final leg2Entity = record.leg2.toEntity(languageCode: languageCode);
      return Right<Failure, ConnectionDetailsEntity>(
        ConnectionDetailsEntity(
          operator: leg1Entity.operator,
          leg1: leg1Entity,
          leg2: leg2Entity,
          hubStopId: leg1Entity.destination.stopId,
          hubStopName: leg1Entity.destination.cityName,
          transferInstructions: record.rule.localizedInstructions(languageCode),
          minBufferMinutes: record.rule.minBufferMinutes,
          maxBufferMinutes: record.rule.maxBufferMinutes,
          bufferMinutes: record.bufferMinutes,
          totalFareMinor: leg1Entity.fareMinor + leg2Entity.fareMinor,
          minAvailableSeats: record.minAvailableSeats,
        ),
      );
    } catch (error) {
      return Left<Failure, ConnectionDetailsEntity>(
        _mapException(error, fallbackCode: 'connection_details_load_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, TripSeatMapEntity>> getTripSeatMap({
    required String tripId,
    SeatHoldOwner? callerOwner,
  }) async {
    try {
      final record = await _localDataSource.getTripSeatMap(tripId: tripId);
      return Right<Failure, TripSeatMapEntity>(
        _toSeatMapEntity(
          tripId: tripId,
          models: record.seats,
          nowUtcMs: record.readTimestampUtcMs,
          callerOwner: callerOwner,
        ),
      );
    } catch (error) {
      return Left<Failure, TripSeatMapEntity>(
        _mapException(error, fallbackCode: 'seat_map_load_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, TripSeatMapEntity>> acquireDirectSeatHolds({
    required String tripId,
    required List<String> seatIds,
    required SeatHoldOwner owner,
  }) async {
    try {
      final record = await _localDataSource.acquireDirectSeatHolds(
        tripId: tripId,
        seatIds: seatIds,
        owner: owner,
      );
      return Right<Failure, TripSeatMapEntity>(
        _toSeatMapEntity(
          tripId: tripId,
          models: record.seats,
          nowUtcMs: record.readTimestampUtcMs,
          callerOwner: owner,
        ),
      );
    } catch (error) {
      return Left<Failure, TripSeatMapEntity>(
        _mapException(error, fallbackCode: 'seat_hold_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, ConnectingSeatHoldResultEntity>>
  acquireConnectingSeatHolds({
    required String leg1TripId,
    required List<String> leg1SeatIds,
    required String leg2TripId,
    required List<String> leg2SeatIds,
    required SeatHoldOwner owner,
  }) async {
    try {
      final record = await _localDataSource.acquireConnectingSeatHolds(
        leg1TripId: leg1TripId,
        leg1SeatIds: leg1SeatIds,
        leg2TripId: leg2TripId,
        leg2SeatIds: leg2SeatIds,
        owner: owner,
      );
      return Right<Failure, ConnectingSeatHoldResultEntity>(
        ConnectingSeatHoldResultEntity(
          leg1SeatMap: _toSeatMapEntity(
            tripId: leg1TripId,
            models: record.leg1Seats,
            nowUtcMs: record.readTimestampUtcMs,
            callerOwner: owner,
          ),
          leg2SeatMap: _toSeatMapEntity(
            tripId: leg2TripId,
            models: record.leg2Seats,
            nowUtcMs: record.readTimestampUtcMs,
            callerOwner: owner,
          ),
          sharedHoldExpiry: DateTime.fromMillisecondsSinceEpoch(
            record.sharedHoldExpiryUtcMs,
            isUtc: true,
          ).toLocal(),
        ),
      );
    } catch (error) {
      return Left<Failure, ConnectingSeatHoldResultEntity>(
        _mapException(error, fallbackCode: 'connecting_seat_hold_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, Unit>> releaseSeatHolds({
    required List<SeatHoldReleaseTarget> targets,
    SeatHoldOwner? callerOwner,
  }) async {
    try {
      await _localDataSource.releaseSeatHolds(
        targets: targets,
        callerOwner: callerOwner,
      );
      return const Right<Failure, Unit>(unit);
    } catch (error) {
      return Left<Failure, Unit>(
        _mapException(error, fallbackCode: 'seat_release_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, DateTime>> verifyActiveSeatHolds({
    required Map<String, List<String>> seatsByTrip,
    required SeatHoldOwner owner,
  }) async {
    try {
      final expiryUtcMs = await _localDataSource.verifyActiveSeatHolds(
        seatsByTrip: seatsByTrip,
        owner: owner,
      );
      return Right<Failure, DateTime>(
        DateTime.fromMillisecondsSinceEpoch(expiryUtcMs, isUtc: true).toLocal(),
      );
    } catch (error) {
      return Left<Failure, DateTime>(
        _mapException(error, fallbackCode: 'seat_hold_verify_failed'),
      );
    }
  }
}
