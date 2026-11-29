import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/home/domain/usecases/i_get_home_data_usecase.dart';
import 'package:jatra_nova/features/home/presentation/bloc/home_event.dart';
import 'package:jatra_nova/features/home/presentation/bloc/home_state.dart';

/// Manages Passenger Home Screen data loading (greeting, popular routes, and
/// popular demo buses). Search criteria state is managed by the shared
/// [SearchBloc].
@injectable
class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc(this._getHomeDataUsecase) : super(const HomeState()) {
    on<HomeStarted>(_onStarted);
  }

  final IGetHomeDataUsecase _getHomeDataUsecase;

  Future<void> _onStarted(HomeStarted event, Emitter<HomeState> emit) async {
    emit(state.copyWith(status: HomeStatus.loading, failure: () => null));

    final result = await _getHomeDataUsecase(
      languageCode: event.languageCode,
      userId: event.userId,
    );

    result.fold(
      (failure) => emit(
        state.copyWith(status: HomeStatus.failure, failure: () => failure),
      ),
      (data) {
        emit(
          state.copyWith(
            status: HomeStatus.loaded,
            popularRoutes: data.popularRoutes,
            popularBuses: data.popularBuses,
            passengerName: () => data.passengerName,
            failure: () => null,
          ),
        );
      },
    );
  }
}
