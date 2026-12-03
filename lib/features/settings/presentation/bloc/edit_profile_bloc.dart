import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_get_user_by_id_usecase.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';
import 'package:jatra_nova/features/settings/domain/usecases/i_update_profile_usecase.dart';
import 'package:jatra_nova/features/settings/domain/usecases/update_profile_usecase_impl.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/edit_profile_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/edit_profile_state.dart';

/// BLoC managing loading and editing the signed-in passenger's profile
/// (`full_name`, optional `email`, and preset/initials `avatar_key`).
@injectable
class EditProfileBloc extends Bloc<EditProfileEvent, EditProfileState> {
  EditProfileBloc(this._getUserByIdUsecase, this._updateProfileUsecase)
    : super(const EditProfileState()) {
    on<EditProfileStarted>(_onStarted);
    on<EditProfileFullNameChanged>(_onFullNameChanged);
    on<EditProfileEmailChanged>(_onEmailChanged);
    on<EditProfileAvatarSelected>(_onAvatarSelected);
    on<EditProfileSubmitted>(_onSubmitted);
  }

  final IGetUserByIdUsecase _getUserByIdUsecase;
  final IUpdateProfileUsecase _updateProfileUsecase;

  Future<void> _onStarted(
    EditProfileStarted event,
    Emitter<EditProfileState> emit,
  ) async {
    final userId = event.userId?.trim();
    if (userId == null || userId.isEmpty) {
      emit(
        state.copyWith(
          loadStatus: EditProfileLoadStatus.failure,
          failureType: () => FailureType.unauthorized,
          failureCode: () => 'user_id_required',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        loadStatus: EditProfileLoadStatus.loading,
        submitStatus: EditProfileSubmitStatus.idle,
        failureType: () => null,
        failureCode: () => null,
      ),
    );

    final result = await _getUserByIdUsecase(userId);
    result.fold(
      (failure) => emit(
        state.copyWith(
          loadStatus: EditProfileLoadStatus.failure,
          failureType: () => failure.type,
          failureCode: () => failure.code,
        ),
      ),
      (user) => emit(
        state.copyWith(
          loadStatus: EditProfileLoadStatus.ready,
          submitStatus: EditProfileSubmitStatus.idle,
          user: user,
          fullName: user.fullName,
          email: user.email ?? '',
          mobile: user.mobile,
          avatarKey: ProfileAvatarPresets.normalize(user.avatarKey),
          fullNameError: () => null,
          emailError: () => null,
          failureType: () => null,
          failureCode: () => null,
        ),
      ),
    );
  }

  void _onFullNameChanged(
    EditProfileFullNameChanged event,
    Emitter<EditProfileState> emit,
  ) {
    emit(
      state.copyWith(
        fullName: event.fullName,
        submitStatus: EditProfileSubmitStatus.idle,
        fullNameError: () => null,
        failureType: () => null,
        failureCode: () => null,
      ),
    );
  }

  void _onEmailChanged(
    EditProfileEmailChanged event,
    Emitter<EditProfileState> emit,
  ) {
    emit(
      state.copyWith(
        email: event.email,
        submitStatus: EditProfileSubmitStatus.idle,
        emailError: () => null,
        failureType: () => null,
        failureCode: () => null,
      ),
    );
  }

  void _onAvatarSelected(
    EditProfileAvatarSelected event,
    Emitter<EditProfileState> emit,
  ) {
    emit(
      state.copyWith(
        avatarKey: ProfileAvatarPresets.normalize(event.avatarKey),
        submitStatus: EditProfileSubmitStatus.idle,
        failureType: () => null,
        failureCode: () => null,
      ),
    );
  }

  Future<void> _onSubmitted(
    EditProfileSubmitted event,
    Emitter<EditProfileState> emit,
  ) async {
    if (state.isSubmitting ||
        state.loadStatus != EditProfileLoadStatus.ready ||
        state.user == null) {
      return;
    }

    final trimmedName = state.fullName.trim();
    EditProfileFullNameError? nameError;
    if (trimmedName.isEmpty) {
      nameError = EditProfileFullNameError.required;
    } else if (trimmedName.length <
        UpdateProfileUsecaseImpl.minFullNameLength) {
      nameError = EditProfileFullNameError.tooShort;
    } else if (trimmedName.length >
        UpdateProfileUsecaseImpl.maxFullNameLength) {
      nameError = EditProfileFullNameError.tooLong;
    }

    final normalizedEmail = AuthInputNormalizer.normalizeEmail(state.email);
    EditProfileEmailError? emailError;
    if (normalizedEmail.isNotEmpty &&
        !AuthInputNormalizer.isValidEmail(normalizedEmail)) {
      emailError = EditProfileEmailError.invalid;
    }

    if (nameError != null || emailError != null) {
      emit(
        state.copyWith(
          submitStatus: EditProfileSubmitStatus.idle,
          fullNameError: () => nameError,
          emailError: () => emailError,
          failureType: () => null,
          failureCode: () => null,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        submitStatus: EditProfileSubmitStatus.submitting,
        fullNameError: () => null,
        emailError: () => null,
        failureType: () => null,
        failureCode: () => null,
      ),
    );

    final result = await _updateProfileUsecase(
      userId: state.user!.id,
      fullName: trimmedName,
      email: normalizedEmail.isEmpty ? null : normalizedEmail,
      avatarKey: state.avatarKey,
    );

    result.fold(
      (failure) => emit(
        state.copyWith(
          submitStatus: EditProfileSubmitStatus.failure,
          failureType: () => failure.type,
          failureCode: () => failure.code,
        ),
      ),
      (updatedUser) => emit(
        state.copyWith(
          submitStatus: EditProfileSubmitStatus.success,
          user: updatedUser,
          fullName: updatedUser.fullName,
          email: updatedUser.email ?? '',
          mobile: updatedUser.mobile,
          avatarKey: ProfileAvatarPresets.normalize(updatedUser.avatarKey),
          fullNameError: () => null,
          emailError: () => null,
          failureType: () => null,
          failureCode: () => null,
        ),
      ),
    );
  }
}
