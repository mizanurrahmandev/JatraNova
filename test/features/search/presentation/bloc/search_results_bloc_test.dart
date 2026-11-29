import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_search_buses_usecase.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_results_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_results_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_results_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockSearchBusesUsecase extends Mock implements ISearchBusesUsecase {}

void main() {
  late _MockSearchBusesUsecase mockUsecase;

  const origin = StopEntity(
    id: 'stop_dac',
    cityCode: 'DAC',
    name: 'Dhaka',
    isPopular: true,
    isTransferHub: false,
  );
  const destination = StopEntity(
    id: 'stop_bgr',
    cityCode: 'BGR',
    name: 'Bogura',
    isPopular: false,
    isTransferHub: false,
  );
  final criteria = SearchCriteria(
    originStop: origin,
    destinationStop: destination,
    journeyDate: DateTime(2026, 12, 1),
    passengers: const PassengerBreakdown(adults: 2, children: 0, infants: 1),
  );

  final directItem = SearchResultItem(
    id: 'trip_direct_1',
    operatorId: 'op_1',
    operatorName: 'Green Line',
    busType: 'AC',
    totalFareMinor: 80000,
    minAvailableSeats: 12,
    legs: <SearchTripLegEntity>[
      SearchTripLegEntity(
        tripId: 'trip_direct_1',
        operatorId: 'op_1',
        operatorName: 'Green Line',
        busName: 'Coach 101',
        busType: 'AC',
        originStopId: 'stop_dac',
        originName: 'Dhaka',
        destinationStopId: 'stop_bgr',
        destinationName: 'Bogura',
        departureAt: DateTime(2026, 12, 1, 8, 0),
        arrivalAt: DateTime(2026, 12, 1, 13, 0),
        fareMinor: 80000,
        availableSeats: 12,
      ),
    ],
  );

  final connectingItem = SearchResultItem(
    id: 'trip_leg1_trip_leg2',
    operatorId: 'op_2',
    operatorName: 'JatraNova Express',
    busType: 'Non-AC',
    totalFareMinor: 65000,
    minAvailableSeats: 8,
    hubStopName: 'Rangpur',
    bufferMinutes: 45,
    legs: <SearchTripLegEntity>[
      SearchTripLegEntity(
        tripId: 'trip_leg1',
        operatorId: 'op_2',
        operatorName: 'JatraNova Express',
        busName: 'Northbound 1',
        busType: 'Non-AC',
        originStopId: 'stop_dac',
        originName: 'Dhaka',
        destinationStopId: 'stop_rnp',
        destinationName: 'Rangpur',
        departureAt: DateTime(2026, 12, 1, 7, 0),
        arrivalAt: DateTime(2026, 12, 1, 12, 0),
        fareMinor: 45000,
        availableSeats: 10,
      ),
      SearchTripLegEntity(
        tripId: 'trip_leg2',
        operatorId: 'op_2',
        operatorName: 'JatraNova Express',
        busName: 'Hub Shuttle 2',
        busType: 'Non-AC',
        originStopId: 'stop_rnp',
        originName: 'Rangpur',
        destinationStopId: 'stop_bgr',
        destinationName: 'Bogura',
        departureAt: DateTime(2026, 12, 1, 12, 45),
        arrivalAt: DateTime(2026, 12, 1, 15, 0),
        fareMinor: 20000,
        availableSeats: 8,
      ),
    ],
  );

  setUpAll(() {
    registerFallbackValue(criteria);
  });

  setUp(() {
    mockUsecase = _MockSearchBusesUsecase();
  });

  test(
    'emits loading then loaded with direct and connecting results',
    () async {
      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
        ),
      ).thenAnswer(
        (_) async => Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
          directItem,
          connectingItem,
        ]),
      );

      final bloc = SearchResultsBloc(mockUsecase);
      addTearDown(bloc.close);

      final expectation = expectLater(
        bloc.stream,
        emitsInOrder(<SearchResultsState>[
          SearchResultsState(
            status: SearchResultsStatus.loading,
            criteria: criteria,
          ),
          SearchResultsState(
            status: SearchResultsStatus.loaded,
            criteria: criteria,
            allResults: <SearchResultItem>[directItem, connectingItem],
            filteredResults: <SearchResultItem>[directItem, connectingItem],
          ),
        ]),
      );

      bloc.add(SearchResultsStarted(criteria: criteria, languageCode: 'en'));
      await expectation;
    },
  );

  test('emits failure then retries successfully', () async {
    var calls = 0;
    when(
      () => mockUsecase(
        criteria: any(named: 'criteria'),
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer((_) async {
      calls++;
      if (calls == 1) {
        return const Left<Failure, List<SearchResultItem>>(
          Failure(type: FailureType.database, debugMessage: 'db error'),
        );
      }
      return Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
        directItem,
      ]);
    });

    final bloc = SearchResultsBloc(mockUsecase);
    addTearDown(bloc.close);

    final expectation = expectLater(
      bloc.stream,
      emitsInOrder(<SearchResultsState>[
        SearchResultsState(
          status: SearchResultsStatus.loading,
          criteria: criteria,
        ),
        SearchResultsState(
          status: SearchResultsStatus.failure,
          criteria: criteria,
          failure: const Failure(
            type: FailureType.database,
            debugMessage: 'db error',
          ),
        ),
        SearchResultsState(
          status: SearchResultsStatus.loading,
          criteria: criteria,
        ),
        SearchResultsState(
          status: SearchResultsStatus.loaded,
          criteria: criteria,
          allResults: <SearchResultItem>[directItem],
          filteredResults: <SearchResultItem>[directItem],
        ),
      ]),
    );

    bloc.add(SearchResultsStarted(criteria: criteria, languageCode: 'en'));
    await Future<void>.delayed(Duration.zero);
    bloc.add(const SearchResultsRetried(languageCode: 'en'));
    await expectation;
  });

  test('filters by journey mode and applies SearchFilterOptions', () async {
    when(
      () => mockUsecase(
        criteria: any(named: 'criteria'),
        languageCode: any(named: 'languageCode'),
      ),
    ).thenAnswer(
      (_) async => Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
        directItem,
        connectingItem,
      ]),
    );

    final bloc = SearchResultsBloc(mockUsecase);
    addTearDown(bloc.close);

    bloc.add(SearchResultsStarted(criteria: criteria, languageCode: 'en'));
    await Future<void>.delayed(Duration.zero);

    bloc.add(const SearchResultsModeChanged(SearchJourneyMode.connecting));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.filteredResults, <SearchResultItem>[connectingItem]);

    bloc.add(const SearchResultsModeChanged(SearchJourneyMode.all));
    bloc.add(
      const SearchResultsFilterUpdated(
        SearchFilterOptions(
          sortBy: SearchSortBy.lowestFare,
          busTypes: <String>{'Non-AC'},
        ),
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.filteredResults, <SearchResultItem>[connectingItem]);
    expect(bloc.state.filterOptions.sortBy, SearchSortBy.lowestFare);
    expect(bloc.state.allResults.length, 2);
  });
}
