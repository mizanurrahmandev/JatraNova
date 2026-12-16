import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';

/// Validated session user ID and normalized ticket number for authenticated
/// ticket mutation/preview usecases (`D1`).
class AuthenticatedTicketCommandContext {
  const AuthenticatedTicketCommandContext({
    required this.authenticatedUserId,
    required this.ticketNumber,
  });

  final String authenticatedUserId;
  final String ticketNumber;
}

/// Resolves the authenticated session user from [SessionBloc] (rejecting guests,
/// expired sessions, and blank IDs with [FailureType.unauthorized]) and
/// validates a non-empty trimmed ticket number.
Either<Failure, AuthenticatedTicketCommandContext>
resolveAuthenticatedTicketCommand({
  required SessionBloc sessionBloc,
  required String ticketNumber,
}) {
  final session = sessionBloc.state;
  final trimmedUserId = session.userId?.trim();
  if (!session.isAuthenticated ||
      trimmedUserId == null ||
      trimmedUserId.isEmpty) {
    return const Left<Failure, AuthenticatedTicketCommandContext>(
      Failure(type: FailureType.unauthorized, code: 'auth_required'),
    );
  }

  final trimmedTicketNumber = ticketNumber.trim();
  if (trimmedTicketNumber.isEmpty) {
    return const Left<Failure, AuthenticatedTicketCommandContext>(
      Failure(type: FailureType.validation, code: 'ticket_number_required'),
    );
  }

  return Right<Failure, AuthenticatedTicketCommandContext>(
    AuthenticatedTicketCommandContext(
      authenticatedUserId: trimmedUserId,
      ticketNumber: trimmedTicketNumber,
    ),
  );
}
