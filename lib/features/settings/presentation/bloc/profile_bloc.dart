import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/profile_state.dart';

/// Manages loading the signed-in passenger's profile record via
/// [IGetUserByIdUsecase] while keeping guest sessions strictly data-free.
@injectable
class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc(this._getUserByIdUsecase) : super(const ProfileState.initial()) {
    on<ProfileLoadRequested>(_onLoadRequested);
    on<ProfileUserUpdated>(_onUserUpdated);
    on<ProfileSessionCleared>(_onSessionCleared);
  }

  final IGetUserByIdUsecase _getUserByIdUsecase;

  Future<void> _onLoadRequested(
    ProfileLoadRequested event,
    Emitter<ProfileState> emit,
  ) async {
    final userId = event.userId?.trim();
    if (userId == null || userId.isEmpty) {
      emit(const ProfileState.guest());
      return;
    }

    emit(const ProfileState.loading());
    final result = await _getUserByIdUsecase(userId);
    result.fold(
      (failure) => emit(ProfileState.failure(failure.type)),
      (user) => emit(ProfileState.loaded(user)),
    );
  }

  void _onUserUpdated(ProfileUserUpdated event, Emitter<ProfileState> emit) {
    emit(ProfileState.loaded(event.user));
  }

  void _onSessionCleared(
    ProfileSessionCleared event,
    Emitter<ProfileState> emit,
  ) {
    emit(const ProfileState.guest());
  }
}
