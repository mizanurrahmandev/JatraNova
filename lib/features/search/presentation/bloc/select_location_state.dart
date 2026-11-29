import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';

enum SelectLocationStatus { initial, loading, loaded, failure }

class SelectLocationState extends Equatable {
  const SelectLocationState({
    this.status = SelectLocationStatus.initial,
    this.allStops = const <StopEntity>[],
    this.popularCities = const <StopEntity>[],
    this.otherCities = const <StopEntity>[],
    this.query = '',
    this.failure,
  });

  final SelectLocationStatus status;
  final List<StopEntity> allStops;
  final List<StopEntity> popularCities;
  final List<StopEntity> otherCities;
  final String query;
  final Failure? failure;

  bool get isEmpty =>
      status == SelectLocationStatus.loaded &&
      popularCities.isEmpty &&
      otherCities.isEmpty;

  SelectLocationState copyWith({
    SelectLocationStatus? status,
    List<StopEntity>? allStops,
    List<StopEntity>? popularCities,
    List<StopEntity>? otherCities,
    String? query,
    Failure? Function()? failure,
  }) {
    return SelectLocationState(
      status: status ?? this.status,
      allStops: allStops ?? this.allStops,
      popularCities: popularCities ?? this.popularCities,
      otherCities: otherCities ?? this.otherCities,
      query: query ?? this.query,
      failure: failure != null ? failure() : this.failure,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    allStops,
    popularCities,
    otherCities,
    query,
    failure,
  ];
}
