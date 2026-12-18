import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';

/// Resolved read caller identity for Journey Tracking (either authenticated
/// session owner or canonically verified guest lookup mobile).
class JourneyTrackingReadCallerContext {
  const JourneyTrackingReadCallerContext.authenticated({
    required this.authenticatedUserId,
    required this.ticketNumber,
  }) : guestNormalizedMobile = null;

  const JourneyTrackingReadCallerContext.guest({
    required this.guestNormalizedMobile,
    required this.ticketNumber,
  }) : authenticatedUserId = null;

  final String? authenticatedUserId;
  final String? guestNormalizedMobile;
  final String ticketNumber;

  bool get isAuthenticated => authenticatedUserId != null;
}

Either<Failure, JourneyTrackingReadCallerContext>
resolveJourneyTrackingReadCaller({
  required SessionBloc sessionBloc,
  required String ticketNumber,
  String? guestMobile,
}) {
  final trimmedTicketNumber = ticketNumber.trim();
  if (trimmedTicketNumber.isEmpty) {
    return const Left<Failure, JourneyTrackingReadCallerContext>(
      Failure(type: FailureType.validation, code: 'ticket_number_required'),
    );
  }

  final session = sessionBloc.state;
  final trimmedUserId = session.userId?.trim();
  if (session.isAuthenticated &&
      trimmedUserId != null &&
      trimmedUserId.isNotEmpty) {
    return Right<Failure, JourneyTrackingReadCallerContext>(
      JourneyTrackingReadCallerContext.authenticated(
        authenticatedUserId: trimmedUserId,
        ticketNumber: trimmedTicketNumber,
      ),
    );
  }

  if (guestMobile == null) {
    return const Left<Failure, JourneyTrackingReadCallerContext>(
      Failure(type: FailureType.unauthorized, code: 'auth_required'),
    );
  }

  final trimmedMobile = guestMobile.trim();
  if (trimmedMobile.isEmpty) {
    return const Left<Failure, JourneyTrackingReadCallerContext>(
      Failure(type: FailureType.validation, code: 'mobile_required'),
    );
  }

  final normalizedMobile = AuthInputNormalizer.normalizeBangladeshMobile(
    trimmedMobile,
  );
  if (normalizedMobile == null) {
    return const Left<Failure, JourneyTrackingReadCallerContext>(
      Failure(type: FailureType.validation, code: 'mobile_invalid'),
    );
  }

  return Right<Failure, JourneyTrackingReadCallerContext>(
    JourneyTrackingReadCallerContext.guest(
      guestNormalizedMobile: normalizedMobile,
      ticketNumber: trimmedTicketNumber,
    ),
  );
}

String normalizeJourneyTrackingLanguageCode(String languageCode) {
  final normalized = languageCode.trim().toLowerCase();
  return normalized == 'bn' ? 'bn' : 'en';
}
