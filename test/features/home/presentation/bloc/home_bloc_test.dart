import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/home/domain/usecases/i_get_home_data_usecase.dart';
import 'package:jatra_nova/features/home/presentation/bloc/home_bloc.dart';
import 'package:jatra_nova/features/home/presentation/bloc/home_event.dart';
import 'package:jatra_nova/features/home/presentation/bloc/home_state.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetHomeDataUsecase extends Mock implements IGetHomeDataUsecase {}

void main() {
  late _MockGetHomeDataUsecase mockUsecase;
  late HomeBloc homeBloc;

  const stopDac = StopEntity(
    id: 'stop_dac',
    cityCode: 'DAC',
    name: 'Dhaka',
    isPopular: true,
    isTransferHub: false,
  );
  const stopZyl = StopEntity(
    id: 'stop_zyl',
    cityCode: 'ZYL',
    name: 'Sylhet',
    isPopular: true,
    isTransferHub: false,
  );

  final sampleData = HomeDataEntity(
    stops: const <StopEntity>[stopDac, stopZyl],
    popularRoutes: const <PopularRouteEntity>[
      PopularRouteEntity(
        id: 'route_dac_zyl',
        originStop: stopDac,
        destinationStop: stopZyl,
        name: 'Dhaka - Sylhet',
        minFareMinor: 120000,
      ),
    ],
    popularBuses: <PopularBusEntity>[
      PopularBusEntity(
        tripId: 'trip_1',
        busName: 'Demo Express AC',
        operatorName: 'JatraNova Demo Coach',
        originName: 'Dhaka',
        destinationName: 'Chattogram',
        departureAt: DateTime(2026, 12, 1, 8, 0),
        fareMinor: 100000,
        availableSeats: 15,
        busType: 'ac_business',
      ),
    ],
    passengerName: 'Rahim',
  );

  setUp(() {
    mockUsecase = _MockGetHomeDataUsecase();
    homeBloc = HomeBloc(mockUsecase);
  });

  tearDown(() async {
    await homeBloc.close();
  });

  group('HomeBloc', () {
    test(
      'loads popular routes, popular buses, and passengerName on HomeStarted',
      () async {
        when(
          () => mockUsecase(languageCode: 'en', userId: 'u1'),
        ).thenAnswer((_) async => Right<Failure, HomeDataEntity>(sampleData));

        homeBloc.add(const HomeStarted(languageCode: 'en', userId: 'u1'));

        await expectLater(
          homeBloc.stream,
          emitsInOrder(<Matcher>[
            isA<HomeState>().having(
              (s) => s.status,
              'status',
              HomeStatus.loading,
            ),
            isA<HomeState>()
                .having((s) => s.status, 'status', HomeStatus.loaded)
                .having((s) => s.passengerName, 'passengerName', 'Rahim')
                .having((s) => s.popularRoutes.length, 'popularRoutes', 1)
                .having((s) => s.popularBuses.length, 'popularBuses', 1),
          ]),
        );
      },
    );

    test('emits failure state when usecase returns Left(Failure)', () async {
      when(() => mockUsecase(languageCode: 'en', userId: null)).thenAnswer(
        (_) async => const Left<Failure, HomeDataEntity>(
          Failure(type: FailureType.database),
        ),
      );

      homeBloc.add(const HomeStarted(languageCode: 'en'));

      await expectLater(
        homeBloc.stream,
        emitsInOrder(<Matcher>[
          isA<HomeState>().having(
            (s) => s.status,
            'status',
            HomeStatus.loading,
          ),
          isA<HomeState>().having(
            (s) => s.status,
            'status',
            HomeStatus.failure,
          ),
        ]),
      );
    });
  });
}
