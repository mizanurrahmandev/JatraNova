import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/authentication/domain/repositories/i_auth_repository.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_relationship.dart';

/// Normalized, validated passenger input payload ready for persistence.
class NormalizedSavedPassengerInput {
  const NormalizedSavedPassengerInput({
    required this.fullName,
    required this.displayName,
    required this.mobile,
    required this.email,
    required this.relationshipLabel,
  });

  final String fullName;
  final String displayName;
  final String mobile;
  final String? email;
  final String? relationshipLabel;
}

/// Shared domain validation and normalization rules for Saved Passengers
/// (`SP-01`–`SP-05`).
abstract final class SavedPassengerValidator {
  static const int minFullNameLength = 2;
  static const int maxFullNameLength = 80;
  static const int maxDisplayNameLength = 80;

  static Either<Failure, NormalizedSavedPassengerInput> validate({
    required String fullName,
    String? displayName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  }) {
    final trimmedFullName = fullName.trim();
    if (trimmedFullName.isEmpty) {
      return const Left<Failure, NormalizedSavedPassengerInput>(
        Failure(type: FailureType.validation, code: 'full_name_required'),
      );
    }
    if (trimmedFullName.length < minFullNameLength) {
      return const Left<Failure, NormalizedSavedPassengerInput>(
        Failure(type: FailureType.validation, code: 'full_name_too_short'),
      );
    }
    if (trimmedFullName.length > maxFullNameLength) {
      return const Left<Failure, NormalizedSavedPassengerInput>(
        Failure(type: FailureType.validation, code: 'full_name_too_long'),
      );
    }

    // SP-01: Derive `display_name` from trimmed `full_name` when omitted/blank
    // so SQLite `display_name` never receives null or empty text.
    final trimmedDisplayName = displayName?.trim() ?? '';
    final resolvedDisplayName = trimmedDisplayName.isEmpty
        ? trimmedFullName
        : trimmedDisplayName;
    if (resolvedDisplayName.length > maxDisplayNameLength) {
      return const Left<Failure, NormalizedSavedPassengerInput>(
        Failure(type: FailureType.validation, code: 'display_name_too_long'),
      );
    }

    final trimmedMobile = mobile.trim();
    if (trimmedMobile.isEmpty) {
      return const Left<Failure, NormalizedSavedPassengerInput>(
        Failure(type: FailureType.validation, code: 'mobile_required'),
      );
    }
    final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      trimmedMobile,
    );
    if (normalizedMobile == null) {
      return const Left<Failure, NormalizedSavedPassengerInput>(
        Failure(type: FailureType.validation, code: 'mobile_invalid'),
      );
    }

    final normalizedEmailRaw = email == null
        ? ''
        : AuthInputNormalizer.normalizeEmail(email);
    final String? resolvedEmail = normalizedEmailRaw.isEmpty
        ? null
        : normalizedEmailRaw;
    if (resolvedEmail != null &&
        !AuthInputNormalizer.isValidEmail(resolvedEmail)) {
      return const Left<Failure, NormalizedSavedPassengerInput>(
        Failure(type: FailureType.validation, code: 'email_invalid'),
      );
    }

    // SP-05: Relationship is optional and must only contain an approved stable
    // key when supplied.
    final resolvedRelationship = SavedPassengerRelationships.normalizeOrNull(
      relationshipLabel,
    );
    if (resolvedRelationship != null &&
        !SavedPassengerRelationships.isValid(resolvedRelationship)) {
      return const Left<Failure, NormalizedSavedPassengerInput>(
        Failure(type: FailureType.validation, code: 'relationship_invalid'),
      );
    }

    return Right<Failure, NormalizedSavedPassengerInput>(
      NormalizedSavedPassengerInput(
        fullName: trimmedFullName,
        displayName: resolvedDisplayName,
        mobile: normalizedMobile,
        email: resolvedEmail,
        relationshipLabel: resolvedRelationship,
      ),
    );
  }

  /// Returns `true` when [normalizedPassengerMobile] matches the signed-in
  /// account holder's canonical mobile (`SP-03`).
  static bool isOwnAccountMobile({
    required String normalizedPassengerMobile,
    required String accountMobile,
  }) {
    final canonicalAccountMobile =
        AuthInputNormalizer.normalizeBangladeshMobile(accountMobile) ??
        accountMobile.trim();
    return normalizedPassengerMobile == canonicalAccountMobile;
  }

  /// Resolves the active authenticated user ID from [sessionBloc] so UI callers
  /// cannot spoof ownership with an arbitrary user ID.
  static Either<Failure, String> requireAuthenticatedUserId(
    SessionBloc sessionBloc,
  ) {
    final state = sessionBloc.state;
    final userId = state.userId?.trim();
    if (!state.isAuthenticated || userId == null || userId.isEmpty) {
      return const Left<Failure, String>(
        Failure(
          type: FailureType.unauthorized,
          code: 'authentication_required',
        ),
      );
    }
    return Right<Failure, String>(userId);
  }

  /// Validates passenger inputs and rejects attempts to save the signed-in
  /// account holder's own canonical mobile number (`SP-01`–`SP-05`).
  static Future<
    Either<Failure, ({String userId, NormalizedSavedPassengerInput input})>
  >
  prepareAuthenticatedWrite({
    required SessionBloc sessionBloc,
    required IAuthRepository authRepository,
    required String fullName,
    String? displayName,
    required String mobile,
    String? email,
    String? relationshipLabel,
  }) async {
    final authResult = requireAuthenticatedUserId(sessionBloc);
    final String? userId = authResult.fold((_) => null, (id) => id);
    if (userId == null) {
      return Left<
        Failure,
        ({String userId, NormalizedSavedPassengerInput input})
      >(authResult.fold((f) => f, (_) => throw StateError('Unreachable')));
    }

    final validation = validate(
      fullName: fullName,
      displayName: displayName,
      mobile: mobile,
      email: email,
      relationshipLabel: relationshipLabel,
    );
    final NormalizedSavedPassengerInput? validated = validation.fold(
      (_) => null,
      (v) => v,
    );
    if (validated == null) {
      return Left<
        Failure,
        ({String userId, NormalizedSavedPassengerInput input})
      >(validation.fold((f) => f, (_) => throw StateError('Unreachable')));
    }

    final accountResult = await authRepository.getUserById(userId);
    return accountResult.fold(
      (Failure failure) =>
          Left<Failure, ({String userId, NormalizedSavedPassengerInput input})>(
            failure.type == FailureType.notFound
                ? const Failure(
                    type: FailureType.unauthorized,
                    code: 'authentication_required',
                  )
                : failure,
          ),
      (account) {
        if (isOwnAccountMobile(
          normalizedPassengerMobile: validated.mobile,
          accountMobile: account.mobile,
        )) {
          return const Left<
            Failure,
            ({String userId, NormalizedSavedPassengerInput input})
          >(
            Failure(
              type: FailureType.validation,
              code: 'own_mobile_not_allowed',
            ),
          );
        }
        return Right<
          Failure,
          ({String userId, NormalizedSavedPassengerInput input})
        >((userId: userId, input: validated));
      },
    );
  }
}
