import 'package:equatable/equatable.dart';

abstract class EditProfileEvent extends Equatable {
  const EditProfileEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class EditProfileStarted extends EditProfileEvent {
  const EditProfileStarted(this.userId);

  final String? userId;

  @override
  List<Object?> get props => <Object?>[userId];
}

class EditProfileFullNameChanged extends EditProfileEvent {
  const EditProfileFullNameChanged(this.fullName);

  final String fullName;

  @override
  List<Object?> get props => <Object?>[fullName];
}

class EditProfileEmailChanged extends EditProfileEvent {
  const EditProfileEmailChanged(this.email);

  final String email;

  @override
  List<Object?> get props => <Object?>[email];
}

class EditProfileAvatarSelected extends EditProfileEvent {
  const EditProfileAvatarSelected(this.avatarKey);

  final String avatarKey;

  @override
  List<Object?> get props => <Object?>[avatarKey];
}

class EditProfileSubmitted extends EditProfileEvent {
  const EditProfileSubmitted();
}
