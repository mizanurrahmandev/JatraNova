import 'dart:async';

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
    registerFallbackValue(SearchJourneyMode.direct);
  });

  setUp(() {
    mockUsecase = _MockSearchBusesUsecase();
  });

  test(
    'emits loading then loaded with direct results and keeps Transit CTA hidden',
    () async {
      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
          journeyMode: SearchJourneyMode.direct,
        ),
      ).thenAnswer(
        (_) async => Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
          directItem,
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
            allResults: <SearchResultItem>[directItem],
            filteredResults: <SearchResultItem>[directItem],
          ),
        ]),
      );

      bloc.add(SearchResultsStarted(criteria: criteria, languageCode: 'en'));
      await expectation;
      expect(bloc.state.canShowTransitDiscovery, isFalse);
      verify(
        () => mockUsecase(
          criteria: criteria,
          languageCode: 'en',
          journeyMode: SearchJourneyMode.direct,
        ),
      ).called(1);
    },
  );

  test(
    'emits failure then retries successfully and hides Transit CTA on loading/failure',
    () async {
      var calls = 0;
      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
          journeyMode: SearchJourneyMode.direct,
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
      expect(bloc.state.canShowTransitDiscovery, isFalse);
      bloc.add(const SearchResultsRetried(languageCode: 'en'));
      await expectation;
      expect(bloc.state.canShowTransitDiscovery, isFalse);
    },
  );

  test(
    'enables Transit CTA only when valid direct search completes with zero direct results, and clears on subsequent direct search',
    () async {
      var calls = 0;
      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
          journeyMode: SearchJourneyMode.direct,
        ),
      ).thenAnswer((_) async {
        calls++;
        if (calls == 1) {
          return const Right<Failure, List<SearchResultItem>>(
            <SearchResultItem>[],
          );
        }
        return Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
          directItem,
        ]);
      });

      final bloc = SearchResultsBloc(mockUsecase);
      addTearDown(bloc.close);

      bloc.add(SearchResultsStarted(criteria: criteria, languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, SearchResultsStatus.loaded);
      expect(bloc.state.canShowTransitDiscovery, isTrue);

      // New search returning direct results clears CTA immediately.
      final newCriteria = criteria.copyWith(
        destinationStop: const StopEntity(
          id: 'stop_cgp',
          cityCode: 'CGP',
          name: 'Chattogram',
          isPopular: true,
          isTransferHub: false,
        ),
      );
      bloc.add(SearchResultsStarted(criteria: newCriteria, languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, SearchResultsStatus.loaded);
      expect(bloc.state.filteredResults, <SearchResultItem>[directItem]);
      expect(bloc.state.canShowTransitDiscovery, isFalse);
    },
  );

  test(
    'rejects invalid search criteria and keeps Transit CTA hidden',
    () async {
      final bloc = SearchResultsBloc(mockUsecase);
      addTearDown(bloc.close);

      final invalidSameStops = criteria.copyWith(destinationStop: origin);
      bloc.add(
        SearchResultsStarted(criteria: invalidSameStops, languageCode: 'en'),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, SearchResultsStatus.failure);
      expect(bloc.state.failure?.type, FailureType.validation);
      expect(bloc.state.canShowTransitDiscovery, isFalse);

      final invalidPassengers = criteria.copyWith(
        passengers: const PassengerBreakdown(adults: 0, children: 1),
      );
      bloc.add(
        SearchResultsStarted(criteria: invalidPassengers, languageCode: 'en'),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, SearchResultsStatus.failure);
      expect(bloc.state.failure?.type, FailureType.validation);
      expect(bloc.state.canShowTransitDiscovery, isFalse);

      verifyNever(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
          journeyMode: any(named: 'journeyMode'),
        ),
      );
    },
  );

  test(
    'keeps Transit CTA hidden when direct results exist in allResults but active filter produces zero filtered results',
    () async {
      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
          journeyMode: SearchJourneyMode.direct,
        ),
      ).thenAnswer(
        (_) async => Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
          directItem,
        ]),
      );

      final bloc = SearchResultsBloc(mockUsecase);
      addTearDown(bloc.close);

      bloc.add(SearchResultsStarted(criteria: criteria, languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      bloc.add(
        const SearchResultsFilterUpdated(
          SearchFilterOptions(
            journeyMode: SearchJourneyMode.direct,
            busTypes: <String>{'non_ac'},
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.allResults, isNotEmpty);
      expect(bloc.state.filteredResults, isEmpty);
      expect(bloc.state.canShowTransitDiscovery, isFalse);
    },
  );

  test('filters by journey mode and applies SearchFilterOptions', () async {
    when(
      () => mockUsecase(
        criteria: any(named: 'criteria'),
        languageCode: any(named: 'languageCode'),
        journeyMode: any(named: 'journeyMode'),
      ),
    ).thenAnswer(
      (_) async => Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
        directItem,
        connectingItem,
      ]),
    );

    final bloc = SearchResultsBloc(mockUsecase);
    addTearDown(bloc.close);

    bloc.add(
      SearchResultsStarted(
        criteria: criteria,
        languageCode: 'en',
        initialFilter: const SearchFilterOptions(
          journeyMode: SearchJourneyMode.all,
        ),
      ),
    );
    await Future<void>.delayed(Duration.zero);

    bloc.add(const SearchResultsModeChanged(SearchJourneyMode.connecting));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.filteredResults, <SearchResultItem>[connectingItem]);
    expect(bloc.state.canShowTransitDiscovery, isFalse);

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

  test(
    'applies initialFilter journeyMode immediately on SearchResultsStarted',
    () async {
      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
          journeyMode: SearchJourneyMode.connecting,
        ),
      ).thenAnswer(
        (_) async => Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
          connectingItem,
        ]),
      );

      final bloc = SearchResultsBloc(mockUsecase);
      addTearDown(bloc.close);

      bloc.add(
        SearchResultsStarted(
          criteria: criteria,
          languageCode: 'en',
          initialFilter: const SearchFilterOptions(
            journeyMode: SearchJourneyMode.connecting,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, SearchResultsStatus.loaded);
      expect(bloc.state.journeyMode, SearchJourneyMode.connecting);
      expect(
        bloc.state.filterOptions.journeyMode,
        SearchJourneyMode.connecting,
      );
      expect(bloc.state.allResults, hasLength(1));
      expect(bloc.state.filteredResults, <SearchResultItem>[connectingItem]);
      expect(bloc.state.canShowTransitDiscovery, isFalse);
    },
  );

  test(
    'transitions from direct results to zero direct results (CTA visible), and hides CTA while a subsequent search is loading or fails',
    () async {
      final thirdCompleter =
          Completer<Either<Failure, List<SearchResultItem>>>();
      var calls = 0;
      when(
        () => mockUsecase(
          criteria: any(named: 'criteria'),
          languageCode: any(named: 'languageCode'),
          journeyMode: SearchJourneyMode.direct,
        ),
      ).thenAnswer((_) {
        calls++;
        if (calls == 1) {
          return Future<Either<Failure, List<SearchResultItem>>>.value(
            Right<Failure, List<SearchResultItem>>(<SearchResultItem>[
              directItem,
            ]),
          );
        }
        if (calls == 2) {
          return Future<Either<Failure, List<SearchResultItem>>>.value(
            const Right<Failure, List<SearchResultItem>>(<SearchResultItem>[]),
          );
        }
        return thirdCompleter.future;
      });

      final bloc = SearchResultsBloc(mockUsecase);
      addTearDown(bloc.close);

      // 1. Direct results -> CTA hidden
      bloc.add(SearchResultsStarted(criteria: criteria, languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.canShowTransitDiscovery, isFalse);

      // 2. New search with zero direct results -> CTA visible
      bloc.add(SearchResultsStarted(criteria: criteria, languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, SearchResultsStatus.loaded);
      expect(bloc.state.canShowTransitDiscovery, isTrue);

      // 3. New search in progress (stale results cleared) -> CTA hidden during loading
      bloc.add(SearchResultsStarted(criteria: criteria, languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, SearchResultsStatus.loading);
      expect(bloc.state.canShowTransitDiscovery, isFalse);

      // 4. Search fails -> CTA remains hidden
      thirdCompleter.complete(
        const Left<Failure, List<SearchResultItem>>(
          Failure(type: FailureType.database, debugMessage: 'failed'),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.status, SearchResultsStatus.failure);
      expect(bloc.state.canShowTransitDiscovery, isFalse);
    },
  );
}
