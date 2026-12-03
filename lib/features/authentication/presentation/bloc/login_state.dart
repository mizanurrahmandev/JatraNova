import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';

enum LoginIdentifierError { required, invalid }

enum LoginPasswordError { required }

enum LoginFailureReason { invalidCredentials, unexpected }

enum LoginStatus { idle, submitting, success, failure }

class LoginState extends Equatable {
  const LoginState({
    this.identifier = '',
    this.hasPassword = false,
    this.obscurePassword = true,
    this.rememberMe = false,
    this.showValidationErrors = false,
    this.identifierError,
    this.passwordError,
    this.failureReason,
    this.authenticatedUser,
    this.status = LoginStatus.idle,
  });

  final String identifier;
  final bool hasPassword;
  final bool obscurePassword;
  final bool rememberMe;
  final bool showValidationErrors;
  final LoginIdentifierError? identifierError;
  final LoginPasswordError? passwordError;
  final LoginFailureReason? failureReason;
  final UserEntity? authenticatedUser;
  final LoginStatus status;

  bool get isSubmitting => status == LoginStatus.submitting;

  LoginState copyWith({
    String? identifier,
    bool? hasPassword,
    bool? obscurePassword,
    bool? rememberMe,
    bool? showValidationErrors,
    LoginIdentifierError? Function()? identifierError,
    LoginPasswordError? Function()? passwordError,
    LoginFailureReason? Function()? failureReason,
    UserEntity? Function()? authenticatedUser,
    LoginStatus? status,
  }) {
    return LoginState(
      identifier: identifier ?? this.identifier,
      hasPassword: hasPassword ?? this.hasPassword,
      obscurePassword: obscurePassword ?? this.obscurePassword,
      rememberMe: rememberMe ?? this.rememberMe,
      showValidationErrors: showValidationErrors ?? this.showValidationErrors,
      identifierError: identifierError != null
          ? identifierError()
          : this.identifierError,
      passwordError: passwordError != null
          ? passwordError()
          : this.passwordError,
      failureReason: failureReason != null
          ? failureReason()
          : this.failureReason,
      authenticatedUser: authenticatedUser != null
          ? authenticatedUser()
          : this.authenticatedUser,
      status: status ?? this.status,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    identifier,
    hasPassword,
    obscurePassword,
    rememberMe,
    showValidationErrors,
    identifierError,
    passwordError,
    failureReason,
    authenticatedUser,
    status,
  ];
}
