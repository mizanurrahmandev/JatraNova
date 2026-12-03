import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_login_usecase.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/authentication/presentation/bloc/login_event.dart';
import 'package:jatra_nova/features/authentication/presentation/bloc/login_state.dart';

/// Manages Login Screen form state, email/BD-mobile validation, Remember Me,
/// and local demo authentication via [ILoginUsecase].
///
/// Raw passwords are kept private to the BLoC and never placed into emitted
/// [LoginState]s.
@injectable
class LoginBloc extends Bloc<LoginEvent, LoginState> {
  LoginBloc(this._loginUsecase) : super(const LoginState()) {
    on<LoginIdentifierChanged>(_onIdentifierChanged);
    on<LoginPasswordChanged>(_onPasswordChanged);
    on<LoginPasswordVisibilityToggled>(_onVisibilityToggled);
    on<LoginRememberMeToggled>(_onRememberMeToggled);
    on<LoginSubmitted>(_onSubmitted);
  }

  final ILoginUsecase _loginUsecase;
  String _password = '';

  void _onIdentifierChanged(
    LoginIdentifierChanged event,
    Emitter<LoginState> emit,
  ) {
    emit(
      state.copyWith(
        identifier: event.identifier,
        identifierError: () => state.showValidationErrors
            ? _validateIdentifier(event.identifier)
            : null,
        failureReason: () => null,
        status: LoginStatus.idle,
      ),
    );
  }

  void _onPasswordChanged(
    LoginPasswordChanged event,
    Emitter<LoginState> emit,
  ) {
    _password = event.password;
    emit(
      state.copyWith(
        hasPassword: event.password.isNotEmpty,
        passwordError: () => state.showValidationErrors
            ? _validatePassword(event.password)
            : null,
        failureReason: () => null,
        status: LoginStatus.idle,
      ),
    );
  }

  void _onVisibilityToggled(
    LoginPasswordVisibilityToggled event,
    Emitter<LoginState> emit,
  ) {
    emit(state.copyWith(obscurePassword: !state.obscurePassword));
  }

  void _onRememberMeToggled(
    LoginRememberMeToggled event,
    Emitter<LoginState> emit,
  ) {
    emit(state.copyWith(rememberMe: event.rememberMe));
  }

  Future<void> _onSubmitted(
    LoginSubmitted event,
    Emitter<LoginState> emit,
  ) async {
    if (state.isSubmitting) {
      return;
    }

    final identifierError = _validateIdentifier(state.identifier);
    final passwordError = _validatePassword(_password);

    if (identifierError != null || passwordError != null) {
      emit(
        state.copyWith(
          showValidationErrors: true,
          identifierError: () => identifierError,
          passwordError: () => passwordError,
          failureReason: () => null,
          status: LoginStatus.idle,
        ),
      );
      return;
    }

    final parsed = AuthInputNormalizer.parseLoginIdentifier(state.identifier);
    if (parsed == null) {
      emit(
        state.copyWith(
          showValidationErrors: true,
          identifierError: () => LoginIdentifierError.invalid,
          failureReason: () => null,
          status: LoginStatus.idle,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        showValidationErrors: true,
        identifierError: () => null,
        passwordError: () => null,
        failureReason: () => null,
        authenticatedUser: () => null,
        status: LoginStatus.submitting,
      ),
    );

    final result = await _loginUsecase(
      identifier: parsed.normalized,
      password: _password,
    );

    result.fold(
      (Failure failure) {
        final reason = switch (failure.type) {
          FailureType.unauthorized ||
          FailureType.notFound => LoginFailureReason.invalidCredentials,
          _ => LoginFailureReason.unexpected,
        };
        emit(
          state.copyWith(
            failureReason: () => reason,
            authenticatedUser: () => null,
            status: LoginStatus.failure,
          ),
        );
      },
      (user) {
        _password = '';
        emit(
          state.copyWith(
            hasPassword: false,
            failureReason: () => null,
            authenticatedUser: () => user,
            status: LoginStatus.success,
          ),
        );
      },
    );
  }

  LoginIdentifierError? _validateIdentifier(String value) {
    if (value.trim().isEmpty) {
      return LoginIdentifierError.required;
    }
    if (AuthInputNormalizer.parseLoginIdentifier(value) == null) {
      return LoginIdentifierError.invalid;
    }
    return null;
  }

  LoginPasswordError? _validatePassword(String value) {
    if (value.isEmpty) {
      return LoginPasswordError.required;
    }
    return null;
  }
}
