import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_trip_details_usecase.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/bus_details_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/bus_details_state.dart';

@injectable
class BusDetailsBloc extends Bloc<BusDetailsEvent, BusDetailsState> {
  BusDetailsBloc(this._getTripDetailsUsecase) : super(const BusDetailsState()) {
    on<BusDetailsStarted>(_onStarted);
  }

  final IGetTripDetailsUsecase _getTripDetailsUsecase;

  Future<void> _onStarted(
    BusDetailsStarted event,
    Emitter<BusDetailsState> emit,
  ) async {
    emit(state.copyWith(status: BusDetailsStatus.loading, failure: () => null));
    final result = await _getTripDetailsUsecase(
      tripId: event.tripId,
      languageCode: event.languageCode,
    );
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: BusDetailsStatus.failure,
          failure: () => failure,
        ),
      ),
      (trip) => emit(
        state.copyWith(
          status: BusDetailsStatus.loaded,
          trip: () => trip,
          failure: () => null,
        ),
      ),
    );
  }
}
