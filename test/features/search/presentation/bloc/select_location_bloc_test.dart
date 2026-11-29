import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_get_search_stops_usecase.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_location_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_location_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_location_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetSearchStopsUsecase extends Mock
    implements IGetSearchStopsUsecase {}

void main() {
  late _MockGetSearchStopsUsecase getStopsUsecase;
  late SelectLocationBloc bloc;

  const stops = <StopEntity>[
    StopEntity(
      id: 'stop_dac',
      cityCode: 'DAC',
      name: 'Dhaka',
      nameEn: 'Dhaka',
      nameBn: 'ঢাকা',
      isPopular: true,
      isTransferHub: false,
    ),
    StopEntity(
      id: 'stop_cgp',
      cityCode: 'CGP',
      name: 'Chattogram',
      nameEn: 'Chattogram',
      nameBn: 'চট্টগ্রাম',
      isPopular: true,
      isTransferHub: false,
    ),
    StopEntity(
      id: 'stop_rnp',
      cityCode: 'RNP',
      name: 'Rangpur',
      nameEn: 'Rangpur',
      nameBn: 'রংপুর',
      isPopular: false,
      isTransferHub: true,
    ),
  ];

  setUp(() {
    getStopsUsecase = _MockGetSearchStopsUsecase();
    when(
      () => getStopsUsecase(languageCode: any(named: 'languageCode')),
    ).thenAnswer((_) async => const Right<Failure, List<StopEntity>>(stops));
    bloc = SelectLocationBloc(getStopsUsecase);
  });

  tearDown(() async {
    await bloc.close();
  });

  test(
    'partitions stops into popularCities and otherCities without duplicates',
    () async {
      bloc.add(const SelectLocationStarted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.status, SelectLocationStatus.loaded);
      expect(bloc.state.popularCities.map((s) => s.id), <String>[
        'stop_dac',
        'stop_cgp',
      ]);
      expect(bloc.state.otherCities.map((s) => s.id), <String>['stop_rnp']);
    },
  );

  test(
    'filters by English and Bangla names and clears query cleanly',
    () async {
      bloc.add(const SelectLocationStarted(languageCode: 'en'));
      await Future<void>.delayed(Duration.zero);

      // Search English
      bloc.add(const SelectLocationQueryChanged('ran'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.popularCities, isEmpty);
      expect(bloc.state.otherCities.map((s) => s.id), <String>['stop_rnp']);

      // Search Bangla
      bloc.add(const SelectLocationQueryChanged('ঢাকা'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.popularCities.map((s) => s.id), <String>['stop_dac']);
      expect(bloc.state.otherCities, isEmpty);

      // No matches
      bloc.add(const SelectLocationQueryChanged('zzzz'));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.isEmpty, isTrue);

      // Clear query
      bloc.add(const SelectLocationQueryChanged(''));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.popularCities.length, 2);
      expect(bloc.state.otherCities.length, 1);
    },
  );
}
