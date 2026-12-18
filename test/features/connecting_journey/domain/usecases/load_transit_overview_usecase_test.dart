import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/connecting_journey/domain/usecases/load_transit_overview_usecase_impl.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_get_search_stops_usecase.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_search_buses_usecase.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetSearchStopsUsecase extends Mock
    implements IGetSearchStopsUsecase {}

class _MockSearchBusesUsecase extends Mock implements ISearchBusesUsecase {}

class _FixedClock implements IBookingClock {
  _FixedClock(this._utcMs);
  final int _utcMs;

  @override
  int nowUtcMs() => _utcMs;
}

void main() {
  late _MockGetSearchStopsUsecase mockStopsUsecase;
  late _MockSearchBusesUsecase mockSearchUsecase;
  late LoadTransitOverviewUsecaseImpl usecase;

  const stopDhaka = StopEntity(
    id: 'stop_dac',
    cityCode: 'DAC',
    name: 'Dhaka',
    isPopular: true,
    isTransferHub: false,
  );
  const stopBogura = StopEntity(
    id: 'stop_bgr',
    cityCode: 'BGR',
    name: 'Bogura',
    isPopular: false,
    isTransferHub: false,
  );

  final directItem = SearchResultItem(
    id: 'direct_1',
    operatorId: 'op_1',
    operatorName: 'Demo Coach',
    busType: 'non_ac',
    totalFareMinor: 75000,
    minAvailableSeats: 12,
    legs: <SearchTripLegEntity>[
      SearchTripLegEntity(
        tripId: 'direct_1',
        operatorId: 'op_1',
        operatorName: 'Demo Coach',
        busName: 'Direct Bus',
        busType: 'non_ac',
        originStopId: 'stop_dac',
        originName: 'Dhaka',
        destinationStopId: 'stop_bgr',
        destinationName: 'Bogura',
        departureAt: DateTime(2026, 12, 18, 8, 0),
        arrivalAt: DateTime(2026, 12, 18, 13, 0),
        fareMinor: 75000,
        availableSeats: 12,
      ),
    ],
  );

  final transitItem = SearchResultItem(
    id: 'leg1_leg2',
    operatorId: 'op_1',
    operatorName: 'Demo Coach',
    busType: 'ac_business',
    totalFareMinor: 135000,
    minAvailableSeats: 15,
    hubStopName: 'Rangpur',
    bufferMinutes: 60,
    legs: <SearchTripLegEntity>[
      SearchTripLegEntity(
        tripId: 'leg1',
        operatorId: 'op_1',
        operatorName: 'Demo Coach',
        busName: 'Leg 1 Coach',
        busType: 'ac_business',
        originStopId: 'stop_dac',
        originName: 'Dhaka',
        destinationStopId: 'stop_rnp',
        destinationName: 'Rangpur',
        departureAt: DateTime(2026, 12, 18, 7, 0),
        arrivalAt: DateTime(2026, 12, 18, 13, 0),
        fareMinor: 95000,
        availableSeats: 15,
      ),
      SearchTripLegEntity(
        tripId: 'leg2',
        operatorId: 'op_1',
        operatorName: 'Demo Coach',
        busName: 'Leg 2 Shuttle',
        busType: 'ac_business',
        originStopId: 'stop_rnp',
        originName: 'Rangpur',
        destinationStopId: 'stop_bgr',
        destinationName: 'Bogura',
        departureAt: DateTime(2026, 12, 18, 14, 0),
        arrivalAt: DateTime(2026, 12, 18, 16, 30),
        fareMinor: 40000,
        availableSeats: 15,
      ),
    ],
  );

  setUpAll(() {
    registerFallbackValue(
      SearchCriteria(
        originStop: stopDhaka,
        destinationStop: stopBogura,
        journeyDate: DateTime(2026, 12, 18),
      ),
    );
  });

  setUp(() {
    mockStopsUsecase = _MockGetSearchStopsUsecase();
    mockSearchUsecase = _MockSearchBusesUsecase();
    final fixedNowUtc = DateTime(2026, 12, 17, 10, 0).toUtc().millisecondsSinceEpoch;
    usecase = LoadTransitOverviewUsecaseImpl(
      mockStopsUsecase,
      mockSearchUsecase,
      _FixedClock(fixedNowUtc),
    );
  });

  test(
    'defaults to Dhaka -> Bogura tomorrow and filters strictly to connecting results',
    () async {
      when(
        () => mockStopsUsecase(languageCode: 'en'),
      ).thenAnswer(
        (_) async => const Right<Failure, List<StopEntity>>(<StopEntity>[
          stopDhaka,
          stopBogura,
        ]),
      );
      when(
        () => mockSearchUsecase(
          criteria: any(named: 'criteria'),
          languageCode: 'en',
          journeyMode: SearchJourneyMode.connecting,
        ),
      ).thenAnswer(
        (_) async => Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
          directItem,
          transitItem,
        ]),
      );

      final result = await usecase(languageCode: 'en');
      expect(result.isRight(), isTrue);
      final discovery = result.getOrElse(() => throw StateError('Right'));
      expect(discovery.criteria.originStop.id, 'stop_dac');
      expect(discovery.criteria.destinationStop.id, 'stop_bgr');
      expect(discovery.criteria.journeyDate, DateTime(2026, 12, 18));
      expect(discovery.connectingJourneys, <SearchResultItem>[transitItem]);
    },
  );

  test(
    'preserves custom criteria date and adult/child/infant breakdown without substituting defaults',
    () async {
      when(
        () => mockStopsUsecase(languageCode: 'en'),
      ).thenAnswer(
        (_) async => const Right<Failure, List<StopEntity>>(<StopEntity>[
          stopDhaka,
          stopBogura,
        ]),
      );
      when(
        () => mockSearchUsecase(
          criteria: any(named: 'criteria'),
          languageCode: 'en',
          journeyMode: SearchJourneyMode.connecting,
        ),
      ).thenAnswer(
        (_) async => Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
          transitItem,
        ]),
      );

      final customCriteria = SearchCriteria(
        originStop: stopDhaka,
        destinationStop: stopBogura,
        journeyDate: DateTime(2026, 12, 22),
        passengers: const PassengerBreakdown(adults: 2, children: 1, infants: 1),
      );

      final result = await usecase(
        languageCode: 'en',
        criteria: customCriteria,
      );
      expect(result.isRight(), isTrue);
      final discovery = result.getOrElse(() => throw StateError('Right'));
      expect(discovery.criteria.originStop.id, 'stop_dac');
      expect(discovery.criteria.destinationStop.id, 'stop_bgr');
      expect(discovery.criteria.journeyDate, DateTime(2026, 12, 22));
      expect(
        discovery.criteria.passengers,
        const PassengerBreakdown(adults: 2, children: 1, infants: 1),
      );
    },
  );

  test('propagates stops failure cleanly', () async {
    when(() => mockStopsUsecase(languageCode: 'en')).thenAnswer(
      (_) async => const Left<Failure, List<StopEntity>>(
        Failure(type: FailureType.database, code: 'db_error'),
      ),
    );

    final result = await usecase(languageCode: 'en');
    expect(result.isLeft(), isTrue);
    result.fold(
      (Failure f) => expect(f.type, FailureType.database),
      (_) => fail('Expected Left'),
    );
  });
}
