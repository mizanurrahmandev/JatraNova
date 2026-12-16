import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/utils/session_state.dart';

sealed class DemoRefundEvent extends Equatable {
  const DemoRefundEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Loads authoritative cancellation/refund status for an authenticated ticket
/// via [ILoadTicketDetailsUsecase].
final class DemoRefundStarted extends DemoRefundEvent {
  const DemoRefundStarted({
    required this.ticketNumber,
    this.languageCode = AppConstants.defaultLanguageCode,
    this.forceRefresh = false,
  });

  final String ticketNumber;
  final String languageCode;
  final bool forceRefresh;

  @override
  List<Object?> get props => <Object?>[ticketNumber, languageCode, forceRefresh];
}

/// Reloads the active ticket's refund status.
final class DemoRefundRefreshRequested extends DemoRefundEvent {
  const DemoRefundRefreshRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Triggers the manual `Simulate Demo Refund Completion` action (`D2`).
final class DemoRefundCompletionRequested extends DemoRefundEvent {
  const DemoRefundCompletionRequested({
    this.languageCode = AppConstants.defaultLanguageCode,
  });

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Clears all ticket-specific refund state and invalidates in-flight work.
final class DemoRefundReset extends DemoRefundEvent {
  const DemoRefundReset();
}

/// Reacts to [SessionBloc] identity transitions to isolate private refund data.
final class DemoRefundSessionChanged extends DemoRefundEvent {
  const DemoRefundSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
