import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_get_search_stops_usecase.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetSearchStopsUsecase extends Mock
    implements IGetSearchStopsUsecase {}

void main() {
  late _MockGetSearchStopsUsecase getStopsUsecase;
  late SearchBloc bloc;

  const dhaka = StopEntity(
    id: 'stop_dac',
    cityCode: 'DAC',
    name: 'Dhaka',
    isPopular: true,
    isTransferHub: false,
  );
  const cgp = StopEntity(
    id: 'stop_cgp',
    cityCode: 'CGP',
    name: 'Chattogram',
    isPopular: true,
    isTransferHub: false,
  );

  setUp(() {
    getStopsUsecase = _MockGetSearchStopsUsecase();
    when(
      () => getStopsUsecase(languageCode: any(named: 'languageCode')),
    ).thenAnswer(
      (_) async =>
          const Right<Failure, List<StopEntity>>(<StopEntity>[dhaka, cgp]),
    );
    bloc = SearchBloc(getStopsUsecase);
  });

  tearDown(() async {
    await bloc.close();
  });

  test(
    'loads stops with default Dhaka -> Chattogram and 1 passenger',
    () async {
      bloc.add(const SearchStarted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, SearchStatus.loaded);
      expect(bloc.state.originStop, dhaka);
      expect(bloc.state.destinationStop, cgp);
      expect(bloc.state.passengers, const PassengerBreakdown());
    },
  );

  test('validates same origin and destination on submit', () async {
    bloc.add(const SearchStarted(languageCode: 'en'));
    await Future<void>.delayed(Duration.zero);

    bloc
      ..add(const SearchDestinationUpdated(dhaka))
      ..add(const SearchSubmitted());
    await Future<void>.delayed(Duration.zero);

    expect(
      bloc.state.validationError,
      SearchValidationError.sameOriginDestination,
    );
    expect(bloc.state.submittedCriteria, isNull);
  });

  test('validates past date and invalid passengers', () async {
    bloc.add(const SearchStarted(languageCode: 'en'));
    await Future<void>.delayed(Duration.zero);

    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    bloc.add(SearchDateUpdated(yesterday));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.validationError, SearchValidationError.pastDate);

    bloc.add(
      const SearchPassengersUpdated(PassengerBreakdown(adults: 2, children: 3)),
    );
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.validationError, SearchValidationError.invalidPassengers);
  });

  test('emits submittedCriteria on valid SearchSubmitted', () async {
    bloc.add(const SearchStarted(languageCode: 'en'));
    await Future<void>.delayed(Duration.zero);

    bloc.add(const SearchSubmitted());
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.submittedCriteria, isNotNull);
    expect(bloc.state.submittedCriteria!.originStop, dhaka);
    expect(bloc.state.submittedCriteria!.destinationStop, cgp);
  });

  test('updates origin and destination on SearchRouteSelected', () async {
    bloc.add(const SearchStarted(languageCode: 'en'));
    await Future<void>.delayed(Duration.zero);

    bloc.add(
      const SearchRouteSelected(originStop: cgp, destinationStop: dhaka),
    );
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.originStop, cgp);
    expect(bloc.state.destinationStop, dhaka);
    expect(bloc.state.validationError, isNull);
  });

  test(
    'skips duplicate SearchStarted for same language and preserves selections on locale switch',
    () async {
      bloc.add(const SearchStarted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      bloc.add(
        const SearchPassengersUpdated(
          PassengerBreakdown(adults: 2, children: 1),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      // Same language with no initialCriteria should not re-fetch.
      bloc.add(const SearchStarted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);
      verify(() => getStopsUsecase(languageCode: 'en')).called(1);

      // Switching language reloads stops while preserving passengers.
      const dhakaBn = StopEntity(
        id: 'stop_dac',
        cityCode: 'DAC',
        name: 'ঢাকা',
        isPopular: true,
        isTransferHub: false,
      );
      const cgpBn = StopEntity(
        id: 'stop_cgp',
        cityCode: 'CGP',
        name: 'চট্টগ্রাম',
        isPopular: true,
        isTransferHub: false,
      );
      when(() => getStopsUsecase(languageCode: 'bn')).thenAnswer(
        (_) async => const Right<Failure, List<StopEntity>>(<StopEntity>[
          dhakaBn,
          cgpBn,
        ]),
      );

      bloc.add(const SearchStarted(languageCode: 'bn'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.originStop, dhakaBn);
      expect(bloc.state.destinationStop, cgpBn);
      expect(
        bloc.state.passengers,
        const PassengerBreakdown(adults: 2, children: 1),
      );
    },
  );
}
