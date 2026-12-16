import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/utils/session_state.dart';

sealed class TicketCancellationEvent extends Equatable {
  const TicketCancellationEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Loads the non-mutating cancellation eligibility & demo refund preview for
/// [ticketNumber] under the current authenticated session.
final class TicketCancellationStarted extends TicketCancellationEvent {
  const TicketCancellationStarted({
    required this.ticketNumber,
    this.forceRefresh = false,
  });

  final String ticketNumber;
  final bool forceRefresh;

  @override
  List<Object?> get props => <Object?>[ticketNumber, forceRefresh];
}

/// Submits an atomic cancellation request for the active ticket (`D1`–`D4`).
final class TicketCancellationSubmitted extends TicketCancellationEvent {
  const TicketCancellationSubmitted({
    this.reason,
    this.languageCode = AppConstants.defaultLanguageCode,
  });

  final String? reason;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[reason, languageCode];
}

/// Clears all ticket preview, success, and error state and invalidates any
/// in-flight asynchronous operations.
final class TicketCancellationReset extends TicketCancellationEvent {
  const TicketCancellationReset();
}

/// Reacts to [SessionBloc] identity changes to isolate private ticket state.
final class TicketCancellationSessionChanged extends TicketCancellationEvent {
  const TicketCancellationSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
