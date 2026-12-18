import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/connecting_journey/domain/entities/transit_discovery_entities.dart';
import 'package:jatra_nova/features/connecting_journey/domain/usecases/i_load_transit_overview_usecase.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/bloc/transit_overview_bloc.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/bloc/transit_overview_event.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/bloc/transit_overview_state.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:mocktail/mocktail.dart';

class _MockLoadTransitOverviewUsecase extends Mock
    implements ILoadTransitOverviewUsecase {}

class _FixedClock implements IBookingClock {
  _FixedClock(this._utcMs);
  final int _utcMs;

  @override
  int nowUtcMs() => _utcMs;
}

void main() {
  late _MockLoadTransitOverviewUsecase mockUsecase;
  late TransitOverviewBloc bloc;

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

  final defaultCriteria = SearchCriteria(
    originStop: stopDhaka,
    destinationStop: stopBogura,
    journeyDate: DateTime(2026, 12, 18),
  );

  final transitItem = SearchResultItem(
    id: 'leg1_leg2',
    operatorId: 'op_demo_jatranova',
    operatorName: 'JatraNova Demo Coach',
    busType: 'ac_business',
    totalFareMinor: 135000,
    minAvailableSeats: 15,
    hubStopName: 'Rangpur',
    bufferMinutes: 60,
    legs: <SearchTripLegEntity>[
      SearchTripLegEntity(
        tripId: 'leg1',
        operatorId: 'op_demo_jatranova',
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Northbound Leg 1',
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
        operatorId: 'op_demo_jatranova',
        operatorName: 'JatraNova Demo Coach',
        busName: 'Demo Hub Shuttle Leg 2',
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

  setUp(() {
    mockUsecase = _MockLoadTransitOverviewUsecase();
    final nowUtc = DateTime(
      2026,
      12,
      17,
      10,
      0,
    ).toUtc().millisecondsSinceEpoch;
    bloc = TransitOverviewBloc(mockUsecase, _FixedClock(nowUtc));
  });

  tearDown(() async {
    await bloc.close();
  });

  test(
    'loads stops and Transit discovery schedules on TransitOverviewStarted and supports retry',
    () async {
      var calls = 0;
      when(
        () => mockUsecase(languageCode: 'en', criteria: any(named: 'criteria')),
      ).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          return const Left<Failure, TransitDiscoveryResult>(
            Failure(type: FailureType.database, code: 'db_error'),
          );
        }
        return Right<Failure, TransitDiscoveryResult>(
          TransitDiscoveryResult(
            stops: const <StopEntity>[stopDhaka, stopBogura],
            criteria: defaultCriteria,
            connectingJourneys: <SearchResultItem>[transitItem],
          ),
        );
      });

      final expectation = expectLater(
        bloc.stream,
        emitsInOrder(<TransitOverviewState>[
          const TransitOverviewState(
            status: TransitOverviewStatus.loading,
            languageCode: 'en',
          ),
          const TransitOverviewState(
            status: TransitOverviewStatus.failure,
            languageCode: 'en',
            failure: Failure(type: FailureType.database, code: 'db_error'),
          ),
          const TransitOverviewState(
            status: TransitOverviewStatus.loading,
            languageCode: 'en',
          ),
          TransitOverviewState(
            status: TransitOverviewStatus.loaded,
            languageCode: 'en',
            stops: const <StopEntity>[stopDhaka, stopBogura],
            criteria: defaultCriteria,
            connectingJourneys: <SearchResultItem>[transitItem],
          ),
        ]),
      );

      bloc.add(const TransitOverviewStarted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const TransitOverviewRetried(languageCode: 'en'));
      await expectation;
    },
  );

  test(
    'emits SearchResultsArgs with SearchJourneyMode.connecting on search request',
    () async {
      when(
        () => mockUsecase(languageCode: 'en', criteria: null),
      ).thenAnswer(
        (_) async => Right<Failure, TransitDiscoveryResult>(
          TransitDiscoveryResult(
            stops: const <StopEntity>[stopDhaka, stopBogura],
            criteria: defaultCriteria,
            connectingJourneys: <SearchResultItem>[transitItem],
          ),
        ),
      );

      bloc.add(const TransitOverviewStarted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      bloc.add(const TransitOverviewSearchRequested());
      await Future<void>.delayed(Duration.zero);

      expect(
        bloc.state.submittedArgs,
        SearchResultsArgs(
          criteria: defaultCriteria,
          initialFilter: const SearchFilterOptions(
            journeyMode: SearchJourneyMode.connecting,
          ),
        ),
      );
    },
  );

  test(
    'validates same origin and destination, past date, and invalid passengers',
    () async {
      when(
        () => mockUsecase(languageCode: 'en', criteria: any(named: 'criteria')),
      ).thenAnswer((Invocation inv) async {
        final passedCriteria =
            inv.namedArguments[#criteria] as SearchCriteria? ?? defaultCriteria;
        return Right<Failure, TransitDiscoveryResult>(
          TransitDiscoveryResult(
            stops: const <StopEntity>[stopDhaka, stopBogura],
            criteria: passedCriteria,
            connectingJourneys: const <SearchResultItem>[],
          ),
        );
      });

      bloc.add(const TransitOverviewStarted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      bloc.add(const TransitOverviewDestinationUpdated(stopDhaka));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const TransitOverviewSearchRequested());
      await Future<void>.delayed(Duration.zero);
      expect(
        bloc.state.validationError,
        TransitValidationError.sameOriginDestination,
      );
      expect(bloc.state.submittedArgs, isNull);

      bloc.add(const TransitOverviewDestinationUpdated(stopBogura));
      await Future<void>.delayed(Duration.zero);
      bloc.add(TransitOverviewDateUpdated(DateTime(2026, 12, 16)));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const TransitOverviewSearchRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.validationError, TransitValidationError.pastDate);

      bloc.add(TransitOverviewDateUpdated(DateTime(2026, 12, 18)));
      await Future<void>.delayed(Duration.zero);
      bloc.add(
        const TransitOverviewPassengersUpdated(
          PassengerBreakdown(adults: 0, children: 1, infants: 0),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      bloc.add(const TransitOverviewSearchRequested());
      await Future<void>.delayed(Duration.zero);
      expect(
        bloc.state.validationError,
        TransitValidationError.invalidPassengers,
      );
    },
  );

  test(
    'forwards initialCriteria directly to usecase on TransitOverviewStarted',
    () async {
      final customCriteria = SearchCriteria(
        originStop: stopDhaka,
        destinationStop: stopBogura,
        journeyDate: DateTime(2026, 12, 24),
        passengers: const PassengerBreakdown(adults: 2, children: 1, infants: 2),
      );
      when(
        () => mockUsecase(languageCode: 'en', criteria: customCriteria),
      ).thenAnswer(
        (_) async => Right<Failure, TransitDiscoveryResult>(
          TransitDiscoveryResult(
            stops: const <StopEntity>[stopDhaka, stopBogura],
            criteria: customCriteria,
            connectingJourneys: <SearchResultItem>[transitItem],
          ),
        ),
      );

      bloc.add(
        TransitOverviewStarted(
          languageCode: 'en',
          initialCriteria: customCriteria,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, TransitOverviewStatus.loaded);
      expect(bloc.state.criteria, customCriteria);
      verify(
        () => mockUsecase(languageCode: 'en', criteria: customCriteria),
      ).called(1);
    },
  );
}
