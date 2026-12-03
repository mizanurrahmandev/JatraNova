import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/booking/domain/usecases/i_get_connection_details_usecase.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/connection_details_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/connection_details_state.dart';

@injectable
class ConnectionDetailsBloc
    extends Bloc<ConnectionDetailsEvent, ConnectionDetailsState> {
  ConnectionDetailsBloc(this._getConnectionDetailsUsecase)
    : super(const ConnectionDetailsState()) {
    on<ConnectionDetailsStarted>(_onStarted);
  }

  final IGetConnectionDetailsUsecase _getConnectionDetailsUsecase;

  Future<void> _onStarted(
    ConnectionDetailsStarted event,
    Emitter<ConnectionDetailsState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ConnectionDetailsStatus.loading,
        failure: () => null,
      ),
    );
    final result = await _getConnectionDetailsUsecase(
      leg1TripId: event.leg1TripId,
      leg2TripId: event.leg2TripId,
      languageCode: event.languageCode,
    );
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: ConnectionDetailsStatus.failure,
          failure: () => failure,
        ),
      ),
      (connection) => emit(
        state.copyWith(
          status: ConnectionDetailsStatus.loaded,
          connection: () => connection,
          failure: () => null,
        ),
      ),
    );
  }
}
