import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Events for [DemoOperatorFlexBloc].
sealed class DemoOperatorFlexEvent extends Equatable {
  const DemoOperatorFlexEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Loads pending Ticket Flex review requests for the Demo Operator screen.
final class DemoOperatorFlexStarted extends DemoOperatorFlexEvent {
  const DemoOperatorFlexStarted({this.languageCode = 'en'});

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Refreshes pending Ticket Flex review requests.
final class DemoOperatorFlexRefreshRequested extends DemoOperatorFlexEvent {
  const DemoOperatorFlexRefreshRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Retries loading pending Ticket Flex review requests after an error.
final class DemoOperatorFlexRetryRequested extends DemoOperatorFlexEvent {
  const DemoOperatorFlexRetryRequested({this.languageCode});

  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Submits a Demo Operator approval or rejection decision (`D6`, `Q-06`).
final class DemoOperatorFlexDecisionSubmitted extends DemoOperatorFlexEvent {
  const DemoOperatorFlexDecisionSubmitted({
    required this.requestId,
    required this.decision,
    this.languageCode,
  });

  final String requestId;
  final DemoOperatorFlexDecision decision;
  final String? languageCode;

  @override
  List<Object?> get props => <Object?>[requestId, decision, languageCode];
}

/// Clears Demo Operator Ticket Flex review state back to initial.
final class DemoOperatorFlexReset extends DemoOperatorFlexEvent {
  const DemoOperatorFlexReset();
}

/// Internal session-change notification dispatched when [SessionBloc] changes.
final class DemoOperatorFlexSessionChanged extends DemoOperatorFlexEvent {
  const DemoOperatorFlexSessionChanged(this.session);

  final SessionState session;

  @override
  List<Object?> get props => <Object?>[session];
}
