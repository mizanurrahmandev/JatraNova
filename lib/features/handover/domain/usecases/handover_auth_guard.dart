import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';

/// Resolves a verified authenticated user ID strictly from [SessionBloc.state],
/// rejecting guest, expired, missing, or blank identities with
/// [FailureType.unauthorized].
Either<Failure, String> resolveHandoverAuthenticatedUser(
  SessionBloc sessionBloc,
) {
  final session = sessionBloc.state;
  final trimmedUserId = session.userId?.trim();
  if (!session.isAuthenticated ||
      trimmedUserId == null ||
      trimmedUserId.isEmpty) {
    return const Left<Failure, String>(
      Failure(type: FailureType.unauthorized, code: 'auth_required'),
    );
  }
  return Right<Failure, String>(trimmedUserId);
}

/// Resolves both an authenticated session identity and a required non-empty
/// trimmed command identifier (such as `requestId` or `notificationId`).
Either<Failure, ({String authenticatedUserId, String targetId})>
resolveAuthenticatedTargetCommand({
  required SessionBloc sessionBloc,
  required String targetId,
  required String emptyTargetErrorCode,
}) {
  return resolveHandoverAuthenticatedUser(sessionBloc).fold(
    Left<Failure, ({String authenticatedUserId, String targetId})>.new,
    (String userId) {
      final trimmedTarget = targetId.trim();
      if (trimmedTarget.isEmpty) {
        return Left<Failure, ({String authenticatedUserId, String targetId})>(
          Failure(type: FailureType.validation, code: emptyTargetErrorCode),
        );
      }
      return Right<Failure, ({String authenticatedUserId, String targetId})>((
        authenticatedUserId: userId,
        targetId: trimmedTarget,
      ));
    },
  );
}

/// Normalizes a presentation language code to supported locale keys.
String normalizeHandoverLanguageCode(String languageCode) {
  final normalized = languageCode.trim().toLowerCase();
  if (normalized.isEmpty) {
    return 'en';
  }
  return normalized == 'bn' ? 'bn' : 'en';
}
