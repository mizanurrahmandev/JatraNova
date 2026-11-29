import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/usecases/i_get_search_stops_usecase.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_location_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_location_state.dart';

/// Manages city loading and bilingual (English + Bangla) search filtering
/// for the Select Location screen.
@injectable
class SelectLocationBloc
    extends Bloc<SelectLocationEvent, SelectLocationState> {
  SelectLocationBloc(this._getSearchStopsUsecase)
    : super(const SelectLocationState()) {
    on<SelectLocationStarted>(_onStarted);
    on<SelectLocationQueryChanged>(_onQueryChanged);
  }

  final IGetSearchStopsUsecase _getSearchStopsUsecase;

  Future<void> _onStarted(
    SelectLocationStarted event,
    Emitter<SelectLocationState> emit,
  ) async {
    emit(
      state.copyWith(status: SelectLocationStatus.loading, failure: () => null),
    );

    final result = await _getSearchStopsUsecase(
      languageCode: event.languageCode,
    );

    result.fold(
      (failure) => emit(
        state.copyWith(
          status: SelectLocationStatus.failure,
          failure: () => failure,
        ),
      ),
      (stops) {
        final filtered = _partitionStops(stops, state.query);
        emit(
          state.copyWith(
            status: SelectLocationStatus.loaded,
            allStops: stops,
            popularCities: filtered.popular,
            otherCities: filtered.others,
            failure: () => null,
          ),
        );
      },
    );
  }

  void _onQueryChanged(
    SelectLocationQueryChanged event,
    Emitter<SelectLocationState> emit,
  ) {
    final filtered = _partitionStops(state.allStops, event.query);
    emit(
      state.copyWith(
        query: event.query,
        popularCities: filtered.popular,
        otherCities: filtered.others,
      ),
    );
  }

  ({List<StopEntity> popular, List<StopEntity> others}) _partitionStops(
    List<StopEntity> stops,
    String rawQuery,
  ) {
    final q = rawQuery.trim().toLowerCase();
    final seenIds = <String>{};
    final popular = <StopEntity>[];
    final others = <StopEntity>[];

    for (final stop in stops) {
      if (!seenIds.add(stop.id)) {
        continue;
      }
      if (q.isNotEmpty) {
        final matches =
            stop.name.toLowerCase().contains(q) ||
            stop.nameEn.toLowerCase().contains(q) ||
            stop.nameBn.toLowerCase().contains(q) ||
            stop.cityCode.toLowerCase().contains(q);
        if (!matches) {
          continue;
        }
      }
      if (stop.isPopular) {
        popular.add(stop);
      } else {
        others.add(stop);
      }
    }

    others.sort((a, b) => a.name.compareTo(b.name));
    return (popular: popular, others: others);
  }
}
