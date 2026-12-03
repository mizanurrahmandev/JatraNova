import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';

enum EditProfileLoadStatus { initial, loading, ready, failure }

enum EditProfileSubmitStatus { idle, submitting, success, failure }

enum EditProfileFullNameError { required, tooShort, tooLong }

enum EditProfileEmailError { invalid }

class EditProfileState extends Equatable {
  const EditProfileState({
    this.loadStatus = EditProfileLoadStatus.initial,
    this.submitStatus = EditProfileSubmitStatus.idle,
    this.user,
    this.fullName = '',
    this.email = '',
    this.mobile = '',
    this.avatarKey = ProfileAvatarPresets.initials,
    this.fullNameError,
    this.emailError,
    this.failureType,
    this.failureCode,
  });

  final EditProfileLoadStatus loadStatus;
  final EditProfileSubmitStatus submitStatus;
  final UserEntity? user;
  final String fullName;
  final String email;
  final String mobile;
  final String avatarKey;
  final EditProfileFullNameError? fullNameError;
  final EditProfileEmailError? emailError;
  final FailureType? failureType;
  final String? failureCode;

  bool get isSubmitting => submitStatus == EditProfileSubmitStatus.submitting;

  EditProfileState copyWith({
    EditProfileLoadStatus? loadStatus,
    EditProfileSubmitStatus? submitStatus,
    UserEntity? user,
    String? fullName,
    String? email,
    String? mobile,
    String? avatarKey,
    EditProfileFullNameError? Function()? fullNameError,
    EditProfileEmailError? Function()? emailError,
    FailureType? Function()? failureType,
    String? Function()? failureCode,
  }) {
    return EditProfileState(
      loadStatus: loadStatus ?? this.loadStatus,
      submitStatus: submitStatus ?? this.submitStatus,
      user: user ?? this.user,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      mobile: mobile ?? this.mobile,
      avatarKey: avatarKey ?? this.avatarKey,
      fullNameError: fullNameError != null
          ? fullNameError()
          : this.fullNameError,
      emailError: emailError != null ? emailError() : this.emailError,
      failureType: failureType != null ? failureType() : this.failureType,
      failureCode: failureCode != null ? failureCode() : this.failureCode,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    loadStatus,
    submitStatus,
    user,
    fullName,
    email,
    mobile,
    avatarKey,
    fullNameError,
    emailError,
    failureType,
    failureCode,
  ];
}
