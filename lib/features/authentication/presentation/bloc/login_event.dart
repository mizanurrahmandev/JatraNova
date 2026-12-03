import 'package:equatable/equatable.dart';

abstract class LoginEvent extends Equatable {
  const LoginEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class LoginIdentifierChanged extends LoginEvent {
  const LoginIdentifierChanged(this.identifier);

  final String identifier;

  @override
  List<Object?> get props => <Object?>[identifier];
}

class LoginPasswordChanged extends LoginEvent {
  const LoginPasswordChanged(this.password);

  final String password;

  @override
  List<Object?> get props => <Object?>[password];
}

class LoginPasswordVisibilityToggled extends LoginEvent {
  const LoginPasswordVisibilityToggled();
}

class LoginRememberMeToggled extends LoginEvent {
  const LoginRememberMeToggled(this.rememberMe);

  final bool rememberMe;

  @override
  List<Object?> get props => <Object?>[rememberMe];
}

class LoginSubmitted extends LoginEvent {
  const LoginSubmitted();
}
