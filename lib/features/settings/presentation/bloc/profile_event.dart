import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';

abstract class ProfileEvent extends Equatable {
  const ProfileEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Loads the signed-in user record from SQLite when [userId] is non-empty,
/// or enters the guest state otherwise.
class ProfileLoadRequested extends ProfileEvent {
  const ProfileLoadRequested(this.userId);

  final String? userId;

  @override
  List<Object?> get props => <Object?>[userId];
}

/// Immediately synchronizes [ProfileBloc] after a successful profile edit.
class ProfileUserUpdated extends ProfileEvent {
  const ProfileUserUpdated(this.user);

  final UserEntity user;

  @override
  List<Object?> get props => <Object?>[user];
}

/// Resets profile state to guest when the active session is cleared.
class ProfileSessionCleared extends ProfileEvent {
  const ProfileSessionCleared();
}
