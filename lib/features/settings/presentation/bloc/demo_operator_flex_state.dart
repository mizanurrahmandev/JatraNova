import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Lifecycle states for simulated Demo Operator Ticket Flex reviews (`D6`,
/// `Q-06`).
enum DemoOperatorFlexStatus {
  initial,
  unauthenticated,
  loading,
  loaded,
  empty,
  submittingDecision,
  decisionSucceeded,
  failure,
}

/// Presentation state for [DemoOperatorFlexBloc].
///
/// Contains only operator review summaries and decision outcomes without QR
/// secrets or account credentials (`D6`).
class DemoOperatorFlexState extends Equatable {
  const DemoOperatorFlexState({
    required this.status,
    this.requests = const <DemoOperatorFlexRequestEntity>[],
    this.lastDecision,
    this.decidingRequestIds = const <String>{},
    this.languageCode = 'en',
    this.failureType,
    this.failureCode,
  });

  const DemoOperatorFlexState.initial()
    : this(status: DemoOperatorFlexStatus.initial);

  const DemoOperatorFlexState.unauthenticated()
    : this(status: DemoOperatorFlexStatus.unauthenticated);

  final DemoOperatorFlexStatus status;
  final List<DemoOperatorFlexRequestEntity> requests;
  final DemoOperatorFlexDecisionEntity? lastDecision;
  final Set<String> decidingRequestIds;
  final String languageCode;
  final FailureType? failureType;
  final String? failureCode;

  bool isDecidingRequest(String requestId) =>
      decidingRequestIds.contains(requestId);

  DemoOperatorFlexState copyWith({
    DemoOperatorFlexStatus? status,
    List<DemoOperatorFlexRequestEntity>? requests,
    DemoOperatorFlexDecisionEntity? lastDecision,
    bool clearLastDecision = false,
    Set<String>? decidingRequestIds,
    String? languageCode,
    FailureType? failureType,
    bool clearFailure = false,
    String? failureCode,
  }) {
    return DemoOperatorFlexState(
      status: status ?? this.status,
      requests: requests ?? this.requests,
      lastDecision: clearLastDecision
          ? null
          : (lastDecision ?? this.lastDecision),
      decidingRequestIds: decidingRequestIds ?? this.decidingRequestIds,
      languageCode: languageCode ?? this.languageCode,
      failureType: clearFailure ? null : (failureType ?? this.failureType),
      failureCode: clearFailure ? null : (failureCode ?? this.failureCode),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    requests,
    lastDecision,
    decidingRequestIds,
    languageCode,
    failureType,
    failureCode,
  ];
}
