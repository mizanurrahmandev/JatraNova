import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Lifecycle states for sender-owned Ticket Flex operations (`D4`, `D5`, `D7A`).
enum TicketFlexSenderStatus {
  initial,
  unauthenticated,
  loading,
  loaded,
  empty,
  submittingCreate,
  createSucceeded,
  submittingCancel,
  cancelSucceeded,
  failure,
}

/// Presentation state for [TicketFlexSenderBloc].
///
/// Strictly omits receiver replacement ticket identifiers, QR secrets, and
/// account credentials (`D7A`).
class TicketFlexSenderState extends Equatable {
  const TicketFlexSenderState({
    required this.status,
    this.activeTicketNumber,
    this.eligibility,
    this.requests = const <SenderTicketFlexRequestEntity>[],
    this.lastUpdatedRequest,
    this.isCreating = false,
    this.cancellingRequestIds = const <String>{},
    this.languageCode = 'en',
    this.failureType,
    this.failureCode,
  });

  const TicketFlexSenderState.initial()
    : this(status: TicketFlexSenderStatus.initial);

  const TicketFlexSenderState.unauthenticated()
    : this(status: TicketFlexSenderStatus.unauthenticated);

  final TicketFlexSenderStatus status;
  final String? activeTicketNumber;
  final TicketFlexEligibilityEntity? eligibility;
  final List<SenderTicketFlexRequestEntity> requests;
  final SenderTicketFlexRequestEntity? lastUpdatedRequest;
  final bool isCreating;
  final Set<String> cancellingRequestIds;
  final String languageCode;
  final FailureType? failureType;
  final String? failureCode;

  bool get isBusy =>
      status == TicketFlexSenderStatus.loading ||
      isCreating ||
      cancellingRequestIds.isNotEmpty;

  bool isCancelling(String requestId) =>
      cancellingRequestIds.contains(requestId);

  TicketFlexSenderState copyWith({
    TicketFlexSenderStatus? status,
    String? activeTicketNumber,
    bool clearActiveTicketNumber = false,
    TicketFlexEligibilityEntity? eligibility,
    bool clearEligibility = false,
    List<SenderTicketFlexRequestEntity>? requests,
    SenderTicketFlexRequestEntity? lastUpdatedRequest,
    bool clearLastUpdatedRequest = false,
    bool? isCreating,
    Set<String>? cancellingRequestIds,
    String? languageCode,
    FailureType? failureType,
    bool clearFailure = false,
    String? failureCode,
  }) {
    return TicketFlexSenderState(
      status: status ?? this.status,
      activeTicketNumber: clearActiveTicketNumber
          ? null
          : (activeTicketNumber ?? this.activeTicketNumber),
      eligibility: clearEligibility ? null : (eligibility ?? this.eligibility),
      requests: requests ?? this.requests,
      lastUpdatedRequest: clearLastUpdatedRequest
          ? null
          : (lastUpdatedRequest ?? this.lastUpdatedRequest),
      isCreating: isCreating ?? this.isCreating,
      cancellingRequestIds: cancellingRequestIds ?? this.cancellingRequestIds,
      languageCode: languageCode ?? this.languageCode,
      failureType: clearFailure ? null : (failureType ?? this.failureType),
      failureCode: clearFailure ? null : (failureCode ?? this.failureCode),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    activeTicketNumber,
    eligibility,
    requests,
    lastUpdatedRequest,
    isCreating,
    cancellingRequestIds,
    languageCode,
    failureType,
    failureCode,
  ];
}
