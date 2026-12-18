import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/connecting_journey/domain/entities/transit_discovery_entities.dart';
import 'package:jatra_nova/features/connecting_journey/domain/usecases/i_load_transit_overview_usecase.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_get_search_stops_usecase.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_search_buses_usecase.dart';

@Injectable(as: ILoadTransitOverviewUsecase)
class LoadTransitOverviewUsecaseImpl implements ILoadTransitOverviewUsecase {
  LoadTransitOverviewUsecaseImpl(
    this._getSearchStopsUsecase,
    this._searchBusesUsecase,
    this._clock,
  );

  final IGetSearchStopsUsecase _getSearchStopsUsecase;
  final ISearchBusesUsecase _searchBusesUsecase;
  final IBookingClock _clock;

  static const String _defaultOriginId = 'stop_dac';
  static const String _defaultDestinationId = 'stop_bgr';

  @override
  Future<Either<Failure, TransitDiscoveryResult>> call({
    required String languageCode,
    SearchCriteria? criteria,
  }) async {
    final stopsResult = await _getSearchStopsUsecase(
      languageCode: languageCode,
    );
    return stopsResult.fold(
      (Failure failure) async =>
          Left<Failure, TransitDiscoveryResult>(failure),
      (List<StopEntity> stops) async {
        if (stops.isEmpty) {
          return const Left<Failure, TransitDiscoveryResult>(
            Failure(type: FailureType.notFound, code: 'transit_stops_missing'),
          );
        }

        final defaultOrigin = _pickStop(
          stops,
          preferredId: criteria?.originStop.id ?? _defaultOriginId,
          fallbackIndex: 0,
        );
        final defaultDestination = _pickDestination(
          stops,
          preferredId: criteria?.destinationStop.id ?? _defaultDestinationId,
          originId: defaultOrigin.id,
        );

        final localNow = DateTime.fromMillisecondsSinceEpoch(
          _clock.nowUtcMs(),
          isUtc: true,
        ).toLocal();
        final defaultDate = DateTime(
          localNow.year,
          localNow.month,
          localNow.day + 1,
        );

        final effectiveDate = criteria != null
            ? DateTime(
                criteria.journeyDate.year,
                criteria.journeyDate.month,
                criteria.journeyDate.day,
              )
            : defaultDate;

        final effectiveCriteria = SearchCriteria(
          originStop: defaultOrigin,
          destinationStop: defaultDestination,
          journeyDate: effectiveDate,
          passengers: criteria?.passengers ?? const PassengerBreakdown(),
        );

        if (effectiveCriteria.originStop.id ==
                effectiveCriteria.destinationStop.id ||
            !effectiveCriteria.passengers.isValid) {
          return Right<Failure, TransitDiscoveryResult>(
            TransitDiscoveryResult(
              stops: stops,
              criteria: effectiveCriteria,
              connectingJourneys: const <SearchResultItem>[],
            ),
          );
        }

        final searchResult = await _searchBusesUsecase(
          criteria: effectiveCriteria,
          languageCode: languageCode,
          journeyMode: SearchJourneyMode.connecting,
        );
        return searchResult.fold(
          (Failure failure) => Left<Failure, TransitDiscoveryResult>(failure),
          (List<SearchResultItem> items) =>
              Right<Failure, TransitDiscoveryResult>(
                TransitDiscoveryResult(
                  stops: stops,
                  criteria: effectiveCriteria,
                  connectingJourneys: items
                      .where((SearchResultItem item) => item.isConnecting)
                      .toList(growable: false),
                ),
              ),
        );
      },
    );
  }

  StopEntity _pickStop(
    List<StopEntity> stops, {
    required String preferredId,
    required int fallbackIndex,
  }) {
    for (final stop in stops) {
      if (stop.id == preferredId) {
        return stop;
      }
    }
    final safeIndex = fallbackIndex.clamp(0, stops.length - 1);
    return stops[safeIndex];
  }

  StopEntity _pickDestination(
    List<StopEntity> stops, {
    required String preferredId,
    required String originId,
  }) {
    for (final stop in stops) {
      if (stop.id == preferredId) {
        return stop;
      }
    }
    for (final stop in stops) {
      if (stop.id != originId) {
        return stop;
      }
    }
    return stops.first;
  }
}
