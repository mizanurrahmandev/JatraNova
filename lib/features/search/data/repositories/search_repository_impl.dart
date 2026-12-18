import 'dart:math' as math;

import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/data/datasources/search_local_datasource.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/features/search/domain/repositories/i_search_repository.dart';

@Injectable(as: ISearchRepository)
class SearchRepositoryImpl implements ISearchRepository {
  SearchRepositoryImpl(this._localDataSource);

  final ISearchLocalDataSource _localDataSource;

  String _pickLocalized(
    Map<String, Object?> row,
    String enKey,
    String bnKey,
    String languageCode,
  ) {
    final preferBn = languageCode == 'bn';
    final primary = row[preferBn ? bnKey : enKey] as String?;
    final fallback = row[preferBn ? enKey : bnKey] as String?;
    return (primary != null && primary.isNotEmpty) ? primary : (fallback ?? '');
  }

  @override
  Future<Either<Failure, List<StopEntity>>> getStops({
    required String languageCode,
  }) async {
    try {
      final rows = await _localDataSource.fetchStops();
      final stops = rows
          .map(
            (row) => StopEntity(
              id: row[StopsCols.id]! as String,
              cityCode: row[StopsCols.cityCode]! as String,
              name: _pickLocalized(
                row,
                StopsCols.nameEn,
                StopsCols.nameBn,
                languageCode,
              ),
              isPopular: (row[StopsCols.isPopular] as int? ?? 0) == 1,
              isTransferHub: (row[StopsCols.isTransferHub] as int? ?? 0) == 1,
              nameEn: row[StopsCols.nameEn] as String? ?? '',
              nameBn: row[StopsCols.nameBn] as String? ?? '',
            ),
          )
          .toList(growable: false);
      return Right<Failure, List<StopEntity>>(stops);
    } on Exception catch (error) {
      return Left<Failure, List<StopEntity>>(
        Failure(type: FailureType.database, debugMessage: error.toString()),
      );
    }
  }

  @override
  Future<Either<Failure, List<SearchResultItem>>> searchTrips({
    required SearchCriteria criteria,
    required String languageCode,
    SearchJourneyMode journeyMode = SearchJourneyMode.all,
  }) async {
    if (!criteria.passengers.isValid ||
        criteria.originStop.id == criteria.destinationStop.id) {
      return const Right<Failure, List<SearchResultItem>>(<SearchResultItem>[]);
    }

    try {
      final localDayStart = DateTime(
        criteria.journeyDate.year,
        criteria.journeyDate.month,
        criteria.journeyDate.day,
      );
      final localDayEnd = localDayStart.add(const Duration(days: 1));
      final dayStartUtcMs = localDayStart.toUtc().millisecondsSinceEpoch;
      final dayEndUtcMs = localDayEnd.toUtc().millisecondsSinceEpoch;
      final requiredSeats = criteria.requiredSeats;

      final directRows = journeyMode == SearchJourneyMode.connecting
          ? const <Map<String, Object?>>[]
          : await _localDataSource.searchDirectTrips(
              originStopId: criteria.originStop.id,
              destinationStopId: criteria.destinationStop.id,
              dayStartUtcMs: dayStartUtcMs,
              dayEndUtcMs: dayEndUtcMs,
              requiredSeats: requiredSeats,
            );

      final connectingRows = journeyMode == SearchJourneyMode.direct
          ? const <Map<String, Object?>>[]
          : await _localDataSource.searchConnectingTrips(
              originStopId: criteria.originStop.id,
              destinationStopId: criteria.destinationStop.id,
              dayStartUtcMs: dayStartUtcMs,
              dayEndUtcMs: dayEndUtcMs,
              requiredSeats: requiredSeats,
            );

      final results = <SearchResultItem>[];

      for (final row in directRows) {
        final tripId = row['trip_id']! as String;
        final operatorId = row['operator_id']! as String;
        final operatorName = _pickLocalized(
          row,
          'operator_name_en',
          'operator_name_bn',
          languageCode,
        );
        final busType = row['bus_type']! as String;
        final fareMinor = row['fare_minor']! as int;
        final availableSeats = (row['available_seats'] as num).toInt();

        final leg = SearchTripLegEntity(
          tripId: tripId,
          operatorId: operatorId,
          operatorName: operatorName,
          busName: _pickLocalized(
            row,
            'bus_name_en',
            'bus_name_bn',
            languageCode,
          ),
          busType: busType,
          originStopId: row['origin_stop_id']! as String,
          originName: _pickLocalized(
            row,
            'origin_name_en',
            'origin_name_bn',
            languageCode,
          ),
          destinationStopId: row['destination_stop_id']! as String,
          destinationName: _pickLocalized(
            row,
            'destination_name_en',
            'destination_name_bn',
            languageCode,
          ),
          departureAt: DateTime.fromMillisecondsSinceEpoch(
            row['departure_at']! as int,
            isUtc: true,
          ).toLocal(),
          arrivalAt: DateTime.fromMillisecondsSinceEpoch(
            row['arrival_at']! as int,
            isUtc: true,
          ).toLocal(),
          fareMinor: fareMinor,
          availableSeats: availableSeats,
        );

        results.add(
          SearchResultItem(
            id: tripId,
            operatorId: operatorId,
            operatorName: operatorName,
            busType: busType,
            legs: <SearchTripLegEntity>[leg],
            totalFareMinor: fareMinor,
            minAvailableSeats: availableSeats,
          ),
        );
      }

      for (final row in connectingRows) {
        final operatorId = row['operator_id']! as String;
        final operatorName = _pickLocalized(
          row,
          'operator_name_en',
          'operator_name_bn',
          languageCode,
        );
        final hubStopId = row['hub_stop_id']! as String;
        final hubName = _pickLocalized(
          row,
          'hub_name_en',
          'hub_name_bn',
          languageCode,
        );
        final leg1TripId = row['leg1_trip_id']! as String;
        final leg2TripId = row['leg2_trip_id']! as String;
        final leg1ArrivalMs = row['leg1_arrival_at']! as int;
        final leg2DepartureMs = row['leg2_departure_at']! as int;
        final leg1Fare = row['leg1_fare_minor']! as int;
        final leg2Fare = row['leg2_fare_minor']! as int;
        final leg1Seats = (row['leg1_available_seats'] as num).toInt();
        final leg2Seats = (row['leg2_available_seats'] as num).toInt();
        final leg1BusType = row['leg1_bus_type']! as String;

        final leg1 = SearchTripLegEntity(
          tripId: leg1TripId,
          operatorId: operatorId,
          operatorName: operatorName,
          busName: _pickLocalized(
            row,
            'leg1_bus_name_en',
            'leg1_bus_name_bn',
            languageCode,
          ),
          busType: leg1BusType,
          originStopId: row['leg1_origin_stop_id']! as String,
          originName: _pickLocalized(
            row,
            'leg1_origin_name_en',
            'leg1_origin_name_bn',
            languageCode,
          ),
          destinationStopId: hubStopId,
          destinationName: hubName,
          departureAt: DateTime.fromMillisecondsSinceEpoch(
            row['leg1_departure_at']! as int,
            isUtc: true,
          ).toLocal(),
          arrivalAt: DateTime.fromMillisecondsSinceEpoch(
            leg1ArrivalMs,
            isUtc: true,
          ).toLocal(),
          fareMinor: leg1Fare,
          availableSeats: leg1Seats,
        );

        final leg2 = SearchTripLegEntity(
          tripId: leg2TripId,
          operatorId: operatorId,
          operatorName: operatorName,
          busName: _pickLocalized(
            row,
            'leg2_bus_name_en',
            'leg2_bus_name_bn',
            languageCode,
          ),
          busType: row['leg2_bus_type']! as String,
          originStopId: hubStopId,
          originName: hubName,
          destinationStopId: row['leg2_destination_stop_id']! as String,
          destinationName: _pickLocalized(
            row,
            'leg2_destination_name_en',
            'leg2_destination_name_bn',
            languageCode,
          ),
          departureAt: DateTime.fromMillisecondsSinceEpoch(
            leg2DepartureMs,
            isUtc: true,
          ).toLocal(),
          arrivalAt: DateTime.fromMillisecondsSinceEpoch(
            row['leg2_arrival_at']! as int,
            isUtc: true,
          ).toLocal(),
          fareMinor: leg2Fare,
          availableSeats: leg2Seats,
        );

        results.add(
          SearchResultItem(
            id: '${leg1TripId}_$leg2TripId',
            operatorId: operatorId,
            operatorName: operatorName,
            busType: leg1BusType,
            legs: <SearchTripLegEntity>[leg1, leg2],
            totalFareMinor: leg1Fare + leg2Fare,
            minAvailableSeats: math.min(leg1Seats, leg2Seats),
            hubStopName: hubName,
            bufferMinutes: (leg2DepartureMs - leg1ArrivalMs) ~/ 60000,
          ),
        );
      }

      return Right<Failure, List<SearchResultItem>>(results);
    } on Exception catch (error) {
      return Left<Failure, List<SearchResultItem>>(
        Failure(type: FailureType.database, debugMessage: error.toString()),
      );
    }
  }
}
