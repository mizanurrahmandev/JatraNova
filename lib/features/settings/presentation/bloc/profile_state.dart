import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';

enum ProfileStatus { initial, guest, loading, loaded, failure }

class ProfileState extends Equatable {
  const ProfileState({required this.status, this.user, this.failureType});

  const ProfileState.initial()
    : status = ProfileStatus.initial,
      user = null,
      failureType = null;

  const ProfileState.guest()
    : status = ProfileStatus.guest,
      user = null,
      failureType = null;

  const ProfileState.loading()
    : status = ProfileStatus.loading,
      user = null,
      failureType = null;

  const ProfileState.loaded(UserEntity this.user)
    : status = ProfileStatus.loaded,
      failureType = null;

  const ProfileState.failure(FailureType this.failureType)
    : status = ProfileStatus.failure,
      user = null;

  final ProfileStatus status;
  final UserEntity? user;
  final FailureType? failureType;

  @override
  List<Object?> get props => <Object?>[status, user, failureType];
}
