import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/i_register_usecase.dart';
import 'package:jatra_nova/features/authentication/domain/usecases/register_usecase_impl.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/authentication/presentation/bloc/register_event.dart';
import 'package:jatra_nova/features/authentication/presentation/bloc/register_state.dart';

/// Manages Registration Screen form state, validation, Confirm Password,
/// password visibility, Terms & Conditions agreement, and local registration
/// via [IRegisterUsecase].
///
/// Raw passwords and confirmation values are kept private to the BLoC, never
/// placed into emitted [RegisterState]s, and cleared upon success.
@injectable
class RegisterBloc extends Bloc<RegisterEvent, RegisterState> {
  RegisterBloc(this._registerUsecase) : super(const RegisterState()) {
    on<RegisterFullNameChanged>(_onFullNameChanged);
    on<RegisterEmailChanged>(_onEmailChanged);
    on<RegisterPhoneChanged>(_onPhoneChanged);
    on<RegisterPasswordChanged>(_onPasswordChanged);
    on<RegisterConfirmPasswordChanged>(_onConfirmPasswordChanged);
    on<RegisterPasswordVisibilityToggled>(_onVisibilityToggled);
    on<RegisterConfirmPasswordVisibilityToggled>(_onConfirmVisibilityToggled);
    on<RegisterTermsToggled>(_onTermsToggled);
    on<RegisterSubmitted>(_onSubmitted);
  }

  final IRegisterUsecase _registerUsecase;
  String _password = '';
  String _confirmPassword = '';

  void _onFullNameChanged(
    RegisterFullNameChanged event,
    Emitter<RegisterState> emit,
  ) {
    emit(
      state.copyWith(
        fullName: event.fullName,
        fullNameError: () => state.showValidationErrors
            ? _validateFullName(event.fullName)
            : null,
        failureReason: () => null,
        status: RegisterStatus.idle,
      ),
    );
  }

  void _onEmailChanged(
    RegisterEmailChanged event,
    Emitter<RegisterState> emit,
  ) {
    emit(
      state.copyWith(
        email: event.email,
        emailError: () =>
            state.showValidationErrors ? _validateEmail(event.email) : null,
        failureReason: () => null,
        status: RegisterStatus.idle,
      ),
    );
  }

  void _onPhoneChanged(
    RegisterPhoneChanged event,
    Emitter<RegisterState> emit,
  ) {
    emit(
      state.copyWith(
        phone: event.phone,
        phoneError: () =>
            state.showValidationErrors ? _validatePhone(event.phone) : null,
        failureReason: () => null,
        status: RegisterStatus.idle,
      ),
    );
  }

  void _onPasswordChanged(
    RegisterPasswordChanged event,
    Emitter<RegisterState> emit,
  ) {
    _password = event.password;
    emit(
      state.copyWith(
        hasPassword: event.password.isNotEmpty,
        passwordError: () => state.showValidationErrors
            ? _validatePassword(event.password)
            : null,
        confirmPasswordError: () => state.showValidationErrors
            ? _validateConfirmPassword(event.password, _confirmPassword)
            : null,
        failureReason: () => null,
        status: RegisterStatus.idle,
      ),
    );
  }

  void _onConfirmPasswordChanged(
    RegisterConfirmPasswordChanged event,
    Emitter<RegisterState> emit,
  ) {
    _confirmPassword = event.confirmPassword;
    emit(
      state.copyWith(
        hasConfirmPassword: event.confirmPassword.isNotEmpty,
        confirmPasswordError: () => state.showValidationErrors
            ? _validateConfirmPassword(_password, event.confirmPassword)
            : null,
        failureReason: () => null,
        status: RegisterStatus.idle,
      ),
    );
  }

  void _onVisibilityToggled(
    RegisterPasswordVisibilityToggled event,
    Emitter<RegisterState> emit,
  ) {
    emit(state.copyWith(obscurePassword: !state.obscurePassword));
  }

  void _onConfirmVisibilityToggled(
    RegisterConfirmPasswordVisibilityToggled event,
    Emitter<RegisterState> emit,
  ) {
    emit(state.copyWith(obscureConfirmPassword: !state.obscureConfirmPassword));
  }

  void _onTermsToggled(
    RegisterTermsToggled event,
    Emitter<RegisterState> emit,
  ) {
    emit(
      state.copyWith(
        agreedToTerms: event.agreed,
        termsError: () =>
            state.showValidationErrors ? _validateTerms(event.agreed) : null,
        failureReason: () => null,
        status: RegisterStatus.idle,
      ),
    );
  }

  Future<void> _onSubmitted(
    RegisterSubmitted event,
    Emitter<RegisterState> emit,
  ) async {
    if (state.isSubmitting) {
      return;
    }

    final fullNameError = _validateFullName(state.fullName);
    final emailError = _validateEmail(state.email);
    final phoneError = _validatePhone(state.phone);
    final passwordError = _validatePassword(_password);
    final confirmPasswordError = _validateConfirmPassword(
      _password,
      _confirmPassword,
    );
    final termsError = _validateTerms(state.agreedToTerms);

    if (fullNameError != null ||
        emailError != null ||
        phoneError != null ||
        passwordError != null ||
        confirmPasswordError != null ||
        termsError != null) {
      emit(
        state.copyWith(
          showValidationErrors: true,
          fullNameError: () => fullNameError,
          emailError: () => emailError,
          phoneError: () => phoneError,
          passwordError: () => passwordError,
          confirmPasswordError: () => confirmPasswordError,
          termsError: () => termsError,
          failureReason: () => null,
          status: RegisterStatus.idle,
        ),
      );
      return;
    }

    final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      state.phone,
    );
    if (normalizedMobile == null) {
      emit(
        state.copyWith(
          showValidationErrors: true,
          phoneError: () => RegisterPhoneError.invalid,
          failureReason: () => null,
          status: RegisterStatus.idle,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        showValidationErrors: true,
        fullNameError: () => null,
        emailError: () => null,
        phoneError: () => null,
        passwordError: () => null,
        confirmPasswordError: () => null,
        termsError: () => null,
        failureReason: () => null,
        registeredUser: () => null,
        status: RegisterStatus.submitting,
      ),
    );

    final result = await _registerUsecase(
      fullName: state.fullName.trim(),
      email: AuthInputNormalizer.normalizeEmail(state.email),
      mobile: normalizedMobile,
      password: _password,
      confirmPassword: _confirmPassword,
    );

    result.fold(
      (Failure failure) {
        final reason = switch (failure.type) {
          FailureType.conflict => switch (failure.code) {
            'email_already_exists' => RegisterFailureReason.emailAlreadyExists,
            'mobile_already_exists' =>
              RegisterFailureReason.mobileAlreadyExists,
            _ => RegisterFailureReason.accountAlreadyExists,
          },
          _ => RegisterFailureReason.unexpected,
        };
        emit(
          state.copyWith(
            failureReason: () => reason,
            registeredUser: () => null,
            status: RegisterStatus.failure,
          ),
        );
      },
      (user) {
        _password = '';
        _confirmPassword = '';
        emit(
          state.copyWith(
            hasPassword: false,
            hasConfirmPassword: false,
            failureReason: () => null,
            registeredUser: () => user,
            status: RegisterStatus.success,
          ),
        );
      },
    );
  }

  RegisterFullNameError? _validateFullName(String value) {
    if (value.trim().isEmpty) {
      return RegisterFullNameError.required;
    }
    return null;
  }

  RegisterEmailError? _validateEmail(String value) {
    final normalized = AuthInputNormalizer.normalizeEmail(value);
    if (normalized.isEmpty) {
      return RegisterEmailError.required;
    }
    if (!AuthInputNormalizer.isValidEmail(normalized)) {
      return RegisterEmailError.invalid;
    }
    return null;
  }

  RegisterPhoneError? _validatePhone(String value) {
    if (value.trim().isEmpty) {
      return RegisterPhoneError.required;
    }
    if (!AuthInputNormalizer.isValidBangladeshMobile(value)) {
      return RegisterPhoneError.invalid;
    }
    return null;
  }

  RegisterPasswordError? _validatePassword(String value) {
    if (value.isEmpty) {
      return RegisterPasswordError.required;
    }
    if (value.length < RegisterUsecaseImpl.minPasswordLength) {
      return RegisterPasswordError.tooShort;
    }
    return null;
  }

  RegisterConfirmPasswordError? _validateConfirmPassword(
    String password,
    String confirmPassword,
  ) {
    if (confirmPassword.isEmpty) {
      return RegisterConfirmPasswordError.required;
    }
    if (confirmPassword != password) {
      return RegisterConfirmPasswordError.mismatch;
    }
    return null;
  }

  RegisterTermsError? _validateTerms(bool agreed) {
    if (!agreed) {
      return RegisterTermsError.required;
    }
    return null;
  }
}
