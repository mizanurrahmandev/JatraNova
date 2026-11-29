import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';

enum HomeStatus { initial, loading, loaded, failure }

class HomeState extends Equatable {
  const HomeState({
    this.status = HomeStatus.initial,
    this.popularRoutes = const <PopularRouteEntity>[],
    this.popularBuses = const <PopularBusEntity>[],
    this.passengerName,
    this.failure,
  });

  final HomeStatus status;
  final List<PopularRouteEntity> popularRoutes;
  final List<PopularBusEntity> popularBuses;
  final String? passengerName;
  final Failure? failure;

  HomeState copyWith({
    HomeStatus? status,
    List<PopularRouteEntity>? popularRoutes,
    List<PopularBusEntity>? popularBuses,
    String? Function()? passengerName,
    Failure? Function()? failure,
  }) {
    return HomeState(
      status: status ?? this.status,
      popularRoutes: popularRoutes ?? this.popularRoutes,
      popularBuses: popularBuses ?? this.popularBuses,
      passengerName: passengerName != null
          ? passengerName()
          : this.passengerName,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    popularRoutes,
    popularBuses,
    passengerName,
    failure,
  ];
}
