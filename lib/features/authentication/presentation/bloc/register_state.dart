import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';

enum RegisterFullNameError { required }

enum RegisterEmailError { required, invalid }

enum RegisterPhoneError { required, invalid }

enum RegisterPasswordError { required, tooShort }

enum RegisterConfirmPasswordError { required, mismatch }

enum RegisterTermsError { required }

enum RegisterFailureReason {
  emailAlreadyExists,
  mobileAlreadyExists,
  accountAlreadyExists,
  unexpected,
}

enum RegisterStatus { idle, submitting, success, failure }

class RegisterState extends Equatable {
  const RegisterState({
    this.fullName = '',
    this.email = '',
    this.phone = '',
    this.hasPassword = false,
    this.hasConfirmPassword = false,
    this.obscurePassword = true,
    this.obscureConfirmPassword = true,
    this.agreedToTerms = false,
    this.showValidationErrors = false,
    this.fullNameError,
    this.emailError,
    this.phoneError,
    this.passwordError,
    this.confirmPasswordError,
    this.termsError,
    this.failureReason,
    this.registeredUser,
    this.status = RegisterStatus.idle,
  });

  final String fullName;
  final String email;
  final String phone;
  final bool hasPassword;
  final bool hasConfirmPassword;
  final bool obscurePassword;
  final bool obscureConfirmPassword;
  final bool agreedToTerms;
  final bool showValidationErrors;
  final RegisterFullNameError? fullNameError;
  final RegisterEmailError? emailError;
  final RegisterPhoneError? phoneError;
  final RegisterPasswordError? passwordError;
  final RegisterConfirmPasswordError? confirmPasswordError;
  final RegisterTermsError? termsError;
  final RegisterFailureReason? failureReason;
  final UserEntity? registeredUser;
  final RegisterStatus status;

  bool get isSubmitting => status == RegisterStatus.submitting;

  RegisterState copyWith({
    String? fullName,
    String? email,
    String? phone,
    bool? hasPassword,
    bool? hasConfirmPassword,
    bool? obscurePassword,
    bool? obscureConfirmPassword,
    bool? agreedToTerms,
    bool? showValidationErrors,
    RegisterFullNameError? Function()? fullNameError,
    RegisterEmailError? Function()? emailError,
    RegisterPhoneError? Function()? phoneError,
    RegisterPasswordError? Function()? passwordError,
    RegisterConfirmPasswordError? Function()? confirmPasswordError,
    RegisterTermsError? Function()? termsError,
    RegisterFailureReason? Function()? failureReason,
    UserEntity? Function()? registeredUser,
    RegisterStatus? status,
  }) {
    return RegisterState(
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      hasPassword: hasPassword ?? this.hasPassword,
      hasConfirmPassword: hasConfirmPassword ?? this.hasConfirmPassword,
      obscurePassword: obscurePassword ?? this.obscurePassword,
      obscureConfirmPassword:
          obscureConfirmPassword ?? this.obscureConfirmPassword,
      agreedToTerms: agreedToTerms ?? this.agreedToTerms,
      showValidationErrors: showValidationErrors ?? this.showValidationErrors,
      fullNameError: fullNameError != null
          ? fullNameError()
          : this.fullNameError,
      emailError: emailError != null ? emailError() : this.emailError,
      phoneError: phoneError != null ? phoneError() : this.phoneError,
      passwordError: passwordError != null
          ? passwordError()
          : this.passwordError,
      confirmPasswordError: confirmPasswordError != null
          ? confirmPasswordError()
          : this.confirmPasswordError,
      termsError: termsError != null ? termsError() : this.termsError,
      failureReason: failureReason != null
          ? failureReason()
          : this.failureReason,
      registeredUser: registeredUser != null
          ? registeredUser()
          : this.registeredUser,
      status: status ?? this.status,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    fullName,
    email,
    phone,
    hasPassword,
    hasConfirmPassword,
    obscurePassword,
    obscureConfirmPassword,
    agreedToTerms,
    showValidationErrors,
    fullNameError,
    emailError,
    phoneError,
    passwordError,
    confirmPasswordError,
    termsError,
    failureReason,
    registeredUser,
    status,
  ];
}
