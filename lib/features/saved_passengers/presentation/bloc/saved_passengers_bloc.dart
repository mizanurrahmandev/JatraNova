import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_add_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_delete_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passenger_by_id_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_get_saved_passengers_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/domain/usecases/i_update_saved_passenger_usecase.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_event.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_state.dart';

/// BLoC managing Saved Passengers list loading, detail lookup, creation,
/// updates, and deletion strictly via Domain use cases.
@injectable
class SavedPassengersBloc
    extends Bloc<SavedPassengersEvent, SavedPassengersState> {
  SavedPassengersBloc(
    this._getSavedPassengersUsecase,
    this._getSavedPassengerByIdUsecase,
    this._addSavedPassengerUsecase,
    this._updateSavedPassengerUsecase,
    this._deleteSavedPassengerUsecase,
  ) : super(const SavedPassengersState.initial()) {
    on<SavedPassengersLoadRequested>(_onLoadRequested);
    on<SavedPassengersRefreshRequested>(_onRefreshRequested);
    on<SavedPassengerByIdRequested>(_onGetByIdRequested);
    on<SavedPassengerAddRequested>(_onAddRequested);
    on<SavedPassengerUpdateRequested>(_onUpdateRequested);
    on<SavedPassengerDeleteRequested>(_onDeleteRequested);
  }

  final IGetSavedPassengersUsecase _getSavedPassengersUsecase;
  final IGetSavedPassengerByIdUsecase _getSavedPassengerByIdUsecase;
  final IAddSavedPassengerUsecase _addSavedPassengerUsecase;
  final IUpdateSavedPassengerUsecase _updateSavedPassengerUsecase;
  final IDeleteSavedPassengerUsecase _deleteSavedPassengerUsecase;

  Future<void> _onLoadRequested(
    SavedPassengersLoadRequested event,
    Emitter<SavedPassengersState> emit,
  ) => _loadSavedPassengers(emit);

  Future<void> _onRefreshRequested(
    SavedPassengersRefreshRequested event,
    Emitter<SavedPassengersState> emit,
  ) => _loadSavedPassengers(emit);

  Future<void> _loadSavedPassengers(Emitter<SavedPassengersState> emit) async {
    if (state.isLoading) {
      return;
    }

    emit(
      state.copyWith(
        status: SavedPassengersStatus.loading,
        failureType: () => null,
        failureCode: () => null,
      ),
    );

    final result = await _getSavedPassengersUsecase();
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: SavedPassengersStatus.failure,
          failureType: () => failure.type,
          failureCode: () => failure.code,
        ),
      ),
      (passengers) => emit(
        state.copyWith(
          status: passengers.isEmpty
              ? SavedPassengersStatus.empty
              : SavedPassengersStatus.loaded,
          passengers: List<SavedPassengerEntity>.unmodifiable(passengers),
          failureType: () => null,
          failureCode: () => null,
        ),
      ),
    );
  }

  Future<void> _onGetByIdRequested(
    SavedPassengerByIdRequested event,
    Emitter<SavedPassengersState> emit,
  ) async {
    if (state.isLoading) {
      return;
    }

    emit(
      state.copyWith(
        status: SavedPassengersStatus.loading,
        failureType: () => null,
        failureCode: () => null,
      ),
    );

    final result = await _getSavedPassengerByIdUsecase(event.passengerId);
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: SavedPassengersStatus.failure,
          failureType: () => failure.type,
          failureCode: () => failure.code,
        ),
      ),
      (passenger) => emit(
        state.copyWith(
          status: SavedPassengersStatus.passengerLoaded,
          selectedPassenger: () => passenger,
          failureType: () => null,
          failureCode: () => null,
        ),
      ),
    );
  }

  Future<void> _onAddRequested(
    SavedPassengerAddRequested event,
    Emitter<SavedPassengersState> emit,
  ) async {
    if (state.isLoading) {
      return;
    }

    emit(
      state.copyWith(
        status: SavedPassengersStatus.loading,
        failureType: () => null,
        failureCode: () => null,
      ),
    );

    final result = await _addSavedPassengerUsecase(
      fullName: event.fullName,
      displayName: event.displayName,
      mobile: event.mobile,
      email: event.email,
      relationshipLabel: event.relationshipLabel,
    );

    result.fold(
      (failure) => emit(
        state.copyWith(
          status: SavedPassengersStatus.failure,
          failureType: () => failure.type,
          failureCode: () => failure.code,
        ),
      ),
      (created) {
        final updatedList = List<SavedPassengerEntity>.unmodifiable(
          <SavedPassengerEntity>[
            created,
            ...state.passengers.where((p) => p.id != created.id),
          ],
        );
        emit(
          state.copyWith(
            status: SavedPassengersStatus.addSuccess,
            passengers: updatedList,
            selectedPassenger: () => created,
            failureType: () => null,
            failureCode: () => null,
          ),
        );
      },
    );
  }

  Future<void> _onUpdateRequested(
    SavedPassengerUpdateRequested event,
    Emitter<SavedPassengersState> emit,
  ) async {
    if (state.isLoading) {
      return;
    }

    emit(
      state.copyWith(
        status: SavedPassengersStatus.loading,
        failureType: () => null,
        failureCode: () => null,
      ),
    );

    final result = await _updateSavedPassengerUsecase(
      id: event.id,
      fullName: event.fullName,
      displayName: event.displayName,
      mobile: event.mobile,
      email: event.email,
      relationshipLabel: event.relationshipLabel,
    );

    result.fold(
      (failure) => emit(
        state.copyWith(
          status: SavedPassengersStatus.failure,
          failureType: () => failure.type,
          failureCode: () => failure.code,
        ),
      ),
      (updated) {
        final updatedList = List<SavedPassengerEntity>.unmodifiable(
          <SavedPassengerEntity>[
            updated,
            ...state.passengers.where((p) => p.id != updated.id),
          ],
        );
        emit(
          state.copyWith(
            status: SavedPassengersStatus.updateSuccess,
            passengers: updatedList,
            selectedPassenger: () => updated,
            failureType: () => null,
            failureCode: () => null,
          ),
        );
      },
    );
  }

  Future<void> _onDeleteRequested(
    SavedPassengerDeleteRequested event,
    Emitter<SavedPassengersState> emit,
  ) async {
    if (state.isLoading) {
      return;
    }

    emit(
      state.copyWith(
        status: SavedPassengersStatus.loading,
        failureType: () => null,
        failureCode: () => null,
      ),
    );

    final targetId = event.passengerId.trim();
    final result = await _deleteSavedPassengerUsecase(targetId);

    result.fold(
      (failure) => emit(
        state.copyWith(
          status: SavedPassengersStatus.failure,
          failureType: () => failure.type,
          failureCode: () => failure.code,
        ),
      ),
      (_) {
        final updatedList = List<SavedPassengerEntity>.unmodifiable(
          state.passengers.where((p) => p.id != targetId),
        );
        final nextSelected = state.selectedPassenger?.id == targetId
            ? null
            : state.selectedPassenger;
        emit(
          state.copyWith(
            status: SavedPassengersStatus.deleteSuccess,
            passengers: updatedList,
            selectedPassenger: () => nextSelected,
            failureType: () => null,
            failureCode: () => null,
          ),
        );
      },
    );
  }
}
