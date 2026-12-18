import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:sqflite/sqflite.dart';

abstract class ISearchLocalDataSource {
  Future<List<Map<String, Object?>>> fetchStops();

  Future<List<Map<String, Object?>>> searchDirectTrips({
    required String originStopId,
    required String destinationStopId,
    required int dayStartUtcMs,
    required int dayEndUtcMs,
    required int requiredSeats,
  });

  Future<List<Map<String, Object?>>> searchConnectingTrips({
    required String originStopId,
    required String destinationStopId,
    required int dayStartUtcMs,
    required int dayEndUtcMs,
    required int requiredSeats,
  });
}

@Injectable(as: ISearchLocalDataSource)
class SearchLocalDataSourceImpl implements ISearchLocalDataSource {
  SearchLocalDataSourceImpl(this._database, [this._clock]);

  final Database _database;
  final IBookingClock? _clock;

  int _nowUtcMs() =>
      _clock?.nowUtcMs() ?? DateTime.now().toUtc().millisecondsSinceEpoch;

  @override
  Future<List<Map<String, Object?>>> fetchStops() {
    return _database.query(
      DbTables.stops,
      orderBy: '${StopsCols.isPopular} DESC, ${StopsCols.nameEn} ASC',
    );
  }

  @override
  Future<List<Map<String, Object?>>> searchDirectTrips({
    required String originStopId,
    required String destinationStopId,
    required int dayStartUtcMs,
    required int dayEndUtcMs,
    required int requiredSeats,
  }) async {
    final nowUtcMs = _nowUtcMs();
    final minDepartureMs = dayStartUtcMs > nowUtcMs ? dayStartUtcMs : nowUtcMs;

    return _database.rawQuery(
      '''
      SELECT
        t.${TripsCols.id} AS trip_id,
        t.${TripsCols.operatorId} AS operator_id,
        o.${BusOperatorsCols.nameEn} AS operator_name_en,
        o.${BusOperatorsCols.nameBn} AS operator_name_bn,
        t.${TripsCols.busNameEn} AS bus_name_en,
        t.${TripsCols.busNameBn} AS bus_name_bn,
        t.${TripsCols.busType} AS bus_type,
        t.${TripsCols.originStopId} AS origin_stop_id,
        orig.${StopsCols.nameEn} AS origin_name_en,
        orig.${StopsCols.nameBn} AS origin_name_bn,
        t.${TripsCols.destinationStopId} AS destination_stop_id,
        dest.${StopsCols.nameEn} AS destination_name_en,
        dest.${StopsCols.nameBn} AS destination_name_bn,
        t.${TripsCols.departureAt} AS departure_at,
        t.${TripsCols.arrivalAt} AS arrival_at,
        t.${TripsCols.fareMinor} AS fare_minor,
        COUNT(
          CASE
            WHEN ts.${TripSeatsCols.status} = 'available'
              OR (ts.${TripSeatsCols.status} = 'held' AND ts.${TripSeatsCols.holdExpiry} < ?)
            THEN 1
          END
        ) AS available_seats
      FROM ${DbTables.trips} t
      INNER JOIN ${DbTables.busOperators} o
        ON o.${BusOperatorsCols.id} = t.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = t.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = t.${TripsCols.destinationStopId}
      LEFT JOIN ${DbTables.tripSeats} ts
        ON ts.${TripSeatsCols.tripId} = t.${TripsCols.id}
      WHERE t.${TripsCols.isActive} = 1
        AND t.${TripsCols.originStopId} = ?
        AND t.${TripsCols.destinationStopId} = ?
        AND t.${TripsCols.departureAt} >= ?
        AND t.${TripsCols.departureAt} < ?
      GROUP BY t.${TripsCols.id}
      HAVING available_seats >= ?
      ORDER BY t.${TripsCols.departureAt} ASC
      ''',
      <Object?>[
        nowUtcMs,
        originStopId,
        destinationStopId,
        minDepartureMs,
        dayEndUtcMs,
        requiredSeats,
      ],
    );
  }

  @override
  Future<List<Map<String, Object?>>> searchConnectingTrips({
    required String originStopId,
    required String destinationStopId,
    required int dayStartUtcMs,
    required int dayEndUtcMs,
    required int requiredSeats,
  }) async {
    final nowUtcMs = _nowUtcMs();
    final minDepartureMs = dayStartUtcMs > nowUtcMs ? dayStartUtcMs : nowUtcMs;

    return _database.rawQuery(
      '''
      SELECT
        t1.${TripsCols.id} AS leg1_trip_id,
        t1.${TripsCols.operatorId} AS operator_id,
        o.${BusOperatorsCols.nameEn} AS operator_name_en,
        o.${BusOperatorsCols.nameBn} AS operator_name_bn,
        t1.${TripsCols.busNameEn} AS leg1_bus_name_en,
        t1.${TripsCols.busNameBn} AS leg1_bus_name_bn,
        t1.${TripsCols.busType} AS leg1_bus_type,
        t1.${TripsCols.originStopId} AS leg1_origin_stop_id,
        orig.${StopsCols.nameEn} AS leg1_origin_name_en,
        orig.${StopsCols.nameBn} AS leg1_origin_name_bn,
        t1.${TripsCols.destinationStopId} AS hub_stop_id,
        hub.${StopsCols.nameEn} AS hub_name_en,
        hub.${StopsCols.nameBn} AS hub_name_bn,
        t1.${TripsCols.departureAt} AS leg1_departure_at,
        t1.${TripsCols.arrivalAt} AS leg1_arrival_at,
        t1.${TripsCols.fareMinor} AS leg1_fare_minor,
        (
          SELECT COUNT(*)
          FROM ${DbTables.tripSeats} ts1
          WHERE ts1.${TripSeatsCols.tripId} = t1.${TripsCols.id}
            AND (
              ts1.${TripSeatsCols.status} = 'available'
              OR (ts1.${TripSeatsCols.status} = 'held' AND ts1.${TripSeatsCols.holdExpiry} < ?)
            )
        ) AS leg1_available_seats,
        t2.${TripsCols.id} AS leg2_trip_id,
        t2.${TripsCols.busNameEn} AS leg2_bus_name_en,
        t2.${TripsCols.busNameBn} AS leg2_bus_name_bn,
        t2.${TripsCols.busType} AS leg2_bus_type,
        t2.${TripsCols.destinationStopId} AS leg2_destination_stop_id,
        dest.${StopsCols.nameEn} AS leg2_destination_name_en,
        dest.${StopsCols.nameBn} AS leg2_destination_name_bn,
        t2.${TripsCols.departureAt} AS leg2_departure_at,
        t2.${TripsCols.arrivalAt} AS leg2_arrival_at,
        t2.${TripsCols.fareMinor} AS leg2_fare_minor,
        (
          SELECT COUNT(*)
          FROM ${DbTables.tripSeats} ts2
          WHERE ts2.${TripSeatsCols.tripId} = t2.${TripsCols.id}
            AND (
              ts2.${TripSeatsCols.status} = 'available'
              OR (ts2.${TripSeatsCols.status} = 'held' AND ts2.${TripSeatsCols.holdExpiry} < ?)
            )
        ) AS leg2_available_seats
      FROM ${DbTables.trips} t1
      INNER JOIN ${DbTables.connectionRules} cr
        ON (cr.${ConnectionRulesCols.operatorId} IS NULL OR cr.${ConnectionRulesCols.operatorId} = t1.${TripsCols.operatorId})
        AND cr.${ConnectionRulesCols.hubStopId} = t1.${TripsCols.destinationStopId}
        AND cr.${ConnectionRulesCols.isActive} = 1
      INNER JOIN ${DbTables.trips} t2
        ON t2.${TripsCols.operatorId} = t1.${TripsCols.operatorId}
        AND t2.${TripsCols.originStopId} = cr.${ConnectionRulesCols.hubStopId}
        AND t2.${TripsCols.destinationStopId} = ?
        AND t2.${TripsCols.isActive} = 1
      INNER JOIN ${DbTables.busOperators} o
        ON o.${BusOperatorsCols.id} = t1.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = t1.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} hub
        ON hub.${StopsCols.id} = cr.${ConnectionRulesCols.hubStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = t2.${TripsCols.destinationStopId}
      WHERE t1.${TripsCols.isActive} = 1
        AND t1.${TripsCols.originStopId} = ?
        AND t1.${TripsCols.departureAt} >= ?
        AND t1.${TripsCols.departureAt} < ?
        AND cr.${ConnectionRulesCols.id} = (
          SELECT cr2.${ConnectionRulesCols.id}
          FROM ${DbTables.connectionRules} cr2
          WHERE cr2.${ConnectionRulesCols.hubStopId} = t1.${TripsCols.destinationStopId}
            AND cr2.${ConnectionRulesCols.isActive} = 1
            AND (cr2.${ConnectionRulesCols.operatorId} IS NULL OR cr2.${ConnectionRulesCols.operatorId} = t1.${TripsCols.operatorId})
          ORDER BY CASE WHEN cr2.${ConnectionRulesCols.operatorId} IS NOT NULL THEN 0 ELSE 1 END ASC,
                   cr2.${ConnectionRulesCols.id} ASC
          LIMIT 1
        )
        AND (t2.${TripsCols.departureAt} - t1.${TripsCols.arrivalAt}) >= (cr.${ConnectionRulesCols.minBufferMinutes} * 60000)
        AND (t2.${TripsCols.departureAt} - t1.${TripsCols.arrivalAt}) <= (cr.${ConnectionRulesCols.maxBufferMinutes} * 60000)
        AND leg1_available_seats >= ?
        AND leg2_available_seats >= ?
      ORDER BY t1.${TripsCols.departureAt} ASC, t2.${TripsCols.departureAt} ASC
      ''',
      <Object?>[
        nowUtcMs,
        nowUtcMs,
        destinationStopId,
        originStopId,
        minDepartureMs,
        dayEndUtcMs,
        requiredSeats,
        requiredSeats,
      ],
    );
  }
}
