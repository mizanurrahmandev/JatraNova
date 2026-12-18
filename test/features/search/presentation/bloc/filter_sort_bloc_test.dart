import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/features/search/presentation/bloc/filter_sort_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/filter_sort_event.dart';

void main() {
  final itemAcEarly = SearchResultItem(
    id: 't1',
    operatorId: 'op_green',
    operatorName: 'Green Line',
    busType: 'ac',
    totalFareMinor: 120000,
    minAvailableSeats: 10,
    legs: <SearchTripLegEntity>[
      SearchTripLegEntity(
        tripId: 't1',
        operatorId: 'op_green',
        operatorName: 'Green Line',
        busName: 'Coach 1',
        busType: 'ac',
        originStopId: 'stop_dac',
        originName: 'Dhaka',
        destinationStopId: 'stop_cgp',
        destinationName: 'Chattogram',
        departureAt: DateTime(2026, 12, 1, 7, 0),
        arrivalAt: DateTime(2026, 12, 1, 12, 0),
        fareMinor: 120000,
        availableSeats: 10,
      ),
    ],
  );

  final itemNonAcAfternoon = SearchResultItem(
    id: 't2',
    operatorId: 'op_shohagh',
    operatorName: 'Shohagh',
    busType: 'non_ac',
    totalFareMinor: 60000,
    minAvailableSeats: 15,
    legs: <SearchTripLegEntity>[
      SearchTripLegEntity(
        tripId: 't2',
        operatorId: 'op_shohagh',
        operatorName: 'Shohagh',
        busName: 'Coach 2',
        busType: 'non_ac',
        originStopId: 'stop_dac',
        originName: 'Dhaka',
        destinationStopId: 'stop_cgp',
        destinationName: 'Chattogram',
        departureAt: DateTime(2026, 12, 1, 14, 0),
        arrivalAt: DateTime(2026, 12, 1, 20, 0),
        fareMinor: 60000,
        availableSeats: 15,
      ),
    ],
  );

  final itemConnecting = SearchResultItem(
    id: 't3_t4',
    operatorId: 'op_shohagh',
    operatorName: 'Shohagh',
    busType: 'non_ac',
    totalFareMinor: 90000,
    minAvailableSeats: 8,
    hubStopName: 'Rangpur',
    bufferMinutes: 40,
    legs: <SearchTripLegEntity>[
      SearchTripLegEntity(
        tripId: 't3',
        operatorId: 'op_shohagh',
        operatorName: 'Shohagh',
        busName: 'Leg 1',
        busType: 'non_ac',
        originStopId: 'stop_dac',
        originName: 'Dhaka',
        destinationStopId: 'stop_rnp',
        destinationName: 'Rangpur',
        departureAt: DateTime(2026, 12, 1, 18, 0),
        arrivalAt: DateTime(2026, 12, 1, 21, 0),
        fareMinor: 50000,
        availableSeats: 8,
      ),
      SearchTripLegEntity(
        tripId: 't4',
        operatorId: 'op_shohagh',
        operatorName: 'Shohagh',
        busName: 'Leg 2',
        busType: 'non_ac',
        originStopId: 'stop_rnp',
        originName: 'Rangpur',
        destinationStopId: 'stop_bgr',
        destinationName: 'Bogura',
        departureAt: DateTime(2026, 12, 1, 21, 40),
        arrivalAt: DateTime(2026, 12, 1, 23, 30),
        fareMinor: 40000,
        availableSeats: 8,
      ),
    ],
  );

  final allItems = <SearchResultItem>[
    itemAcEarly,
    itemNonAcAfternoon,
    itemConnecting,
  ];

  group('applySearchFiltersAndSort', () {
    test(
      'filters by journey type, bus type, price, time slot, and operator without mutating source',
      () {
        final originalSnapshot = List<SearchResultItem>.from(allItems);

        expect(
          applySearchFiltersAndSort(
            items: allItems,
            journeyMode: SearchJourneyMode.connecting,
            options: const SearchFilterOptions(),
          ),
          <SearchResultItem>[itemConnecting],
        );

        expect(
          applySearchFiltersAndSort(
            items: allItems,
            journeyMode: SearchJourneyMode.all,
            options: const SearchFilterOptions(busTypes: <String>{'ac'}),
          ),
          <SearchResultItem>[itemAcEarly],
        );

        expect(
          applySearchFiltersAndSort(
            items: allItems,
            journeyMode: SearchJourneyMode.all,
            options: const SearchFilterOptions(
              minFareMinor: 70000,
              maxFareMinor: 100000,
            ),
          ),
          <SearchResultItem>[itemConnecting],
        );

        expect(
          applySearchFiltersAndSort(
            items: allItems,
            journeyMode: SearchJourneyMode.all,
            options: const SearchFilterOptions(
              timeSlots: <SearchTimeSlot>{SearchTimeSlot.afternoon},
            ),
          ),
          <SearchResultItem>[itemNonAcAfternoon],
        );

        expect(
          applySearchFiltersAndSort(
            items: allItems,
            journeyMode: SearchJourneyMode.all,
            options: const SearchFilterOptions(
              operatorIds: <String>{'op_shohagh'},
              busTypes: <String>{'non_ac'},
              minFareMinor: 50000,
              maxFareMinor: 70000,
            ),
          ),
          <SearchResultItem>[itemNonAcAfternoon],
        );

        // Empty when impossible combination is applied.
        expect(
          applySearchFiltersAndSort(
            items: allItems,
            journeyMode: SearchJourneyMode.connecting,
            options: const SearchFilterOptions(busTypes: <String>{'ac'}),
          ),
          isEmpty,
        );

        // Source list remains unmodified.
        expect(allItems, originalSnapshot);
      },
    );

    test('sorts by all supported SearchSortBy modes', () {
      expect(
        applySearchFiltersAndSort(
          items: allItems,
          journeyMode: SearchJourneyMode.all,
          options: const SearchFilterOptions(sortBy: SearchSortBy.lowestFare),
        ),
        <SearchResultItem>[itemNonAcAfternoon, itemConnecting, itemAcEarly],
      );

      expect(
        applySearchFiltersAndSort(
          items: allItems,
          journeyMode: SearchJourneyMode.all,
          options: const SearchFilterOptions(sortBy: SearchSortBy.highestFare),
        ),
        <SearchResultItem>[itemAcEarly, itemConnecting, itemNonAcAfternoon],
      );

      expect(
        applySearchFiltersAndSort(
          items: allItems,
          journeyMode: SearchJourneyMode.all,
          options: const SearchFilterOptions(sortBy: SearchSortBy.arrivalTime),
        ),
        <SearchResultItem>[itemAcEarly, itemNonAcAfternoon, itemConnecting],
      );

      expect(
        applySearchFiltersAndSort(
          items: allItems,
          journeyMode: SearchJourneyMode.all,
          options: const SearchFilterOptions(
            sortBy: SearchSortBy.departureTime,
          ),
        ),
        <SearchResultItem>[itemAcEarly, itemNonAcAfternoon, itemConnecting],
      );
    });
  });

  group('FilterSortBloc', () {
    test(
      'initializes bounds, enforces min<=max fare, toggles options, and resets',
      () async {
        final bloc = FilterSortBloc();
        addTearDown(bloc.close);

        bloc.add(
          FilterSortStarted(
            initialOptions: const SearchFilterOptions(),
            results: allItems,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.minFareBoundMinor, 60000);
        expect(bloc.state.maxFareBoundMinor, 120000);
        expect(bloc.state.availableOperators.length, 2);

        bloc
          ..add(const FilterSortJourneyModeChanged(SearchJourneyMode.direct))
          ..add(const FilterSortSortByChanged(SearchSortBy.lowestFare))
          ..add(const FilterSortBusTypeToggled('ac'))
          ..add(const FilterSortTimeSlotChanged(SearchTimeSlot.morning))
          ..add(
            const FilterSortFareRangeChanged(
              minFareMinor: 110000,
              maxFareMinor: 80000,
            ),
          )
          ..add(const FilterSortOperatorChanged('op_green'));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.options.journeyMode, SearchJourneyMode.direct);
        expect(bloc.state.options.sortBy, SearchSortBy.lowestFare);
        expect(bloc.state.options.busTypes, <String>{'ac'});
        expect(bloc.state.options.timeSlots, <SearchTimeSlot>{
          SearchTimeSlot.morning,
        });
        // Clamped so max >= min.
        expect(bloc.state.options.minFareMinor, 110000);
        expect(bloc.state.options.maxFareMinor, 110000);
        expect(bloc.state.options.operatorIds, <String>{'op_green'});

        bloc.add(const FilterSortResetRequested());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.options, const SearchFilterOptions());
      },
    );

    test(
      'preserves locked journeyMode on reset when showJourneyModeFilter is false',
      () async {
        final bloc = FilterSortBloc();
        addTearDown(bloc.close);

        bloc.add(
          FilterSortStarted(
            initialOptions: const SearchFilterOptions(
              journeyMode: SearchJourneyMode.direct,
              sortBy: SearchSortBy.lowestFare,
              busTypes: <String>{'ac'},
            ),
            results: allItems,
            showJourneyModeFilter: false,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.showJourneyModeFilter, isFalse);

        bloc.add(const FilterSortResetRequested());
        await Future<void>.delayed(Duration.zero);

        expect(
          bloc.state.options,
          const SearchFilterOptions(journeyMode: SearchJourneyMode.direct),
        );
      },
    );
  });
}
