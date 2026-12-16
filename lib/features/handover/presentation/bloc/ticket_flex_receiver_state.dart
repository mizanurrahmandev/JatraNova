import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Lifecycle states for receiver-owned Ticket Flex operations (`D6`, `D7B`).
enum TicketFlexReceiverStatus {
  initial,
  unauthenticated,
  loading,
  loaded,
  empty,
  submittingAccept,
  acceptSucceeded,
  submittingDecline,
  declineSucceeded,
  failure,
}

/// Presentation state for [TicketFlexReceiverBloc].
///
/// Only exposes [ReceiverAcceptTicketFlexResultEntity.replacementTicketNumber]
/// to the authenticated receiver after acceptance (`D7B`) and never holds
/// sender payment details, booking totals, unrelated passengers, or QR secrets.
class TicketFlexReceiverState extends Equatable {
  const TicketFlexReceiverState({
    required this.status,
    this.requests = const <ReceiverTicketFlexRequestEntity>[],
    this.acceptResult,
    this.declineResult,
    this.activeMutatingRequestIds = const <String>{},
    this.languageCode = 'en',
    this.failureType,
    this.failureCode,
  });

  const TicketFlexReceiverState.initial()
    : this(status: TicketFlexReceiverStatus.initial);

  const TicketFlexReceiverState.unauthenticated()
    : this(status: TicketFlexReceiverStatus.unauthenticated);

  final TicketFlexReceiverStatus status;
  final List<ReceiverTicketFlexRequestEntity> requests;
  final ReceiverAcceptTicketFlexResultEntity? acceptResult;
  final ReceiverDeclineTicketFlexResultEntity? declineResult;
  final Set<String> activeMutatingRequestIds;
  final String languageCode;
  final FailureType? failureType;
  final String? failureCode;

  bool isMutatingRequest(String requestId) =>
      activeMutatingRequestIds.contains(requestId);

  TicketFlexReceiverState copyWith({
    TicketFlexReceiverStatus? status,
    List<ReceiverTicketFlexRequestEntity>? requests,
    ReceiverAcceptTicketFlexResultEntity? acceptResult,
    bool clearAcceptResult = false,
    ReceiverDeclineTicketFlexResultEntity? declineResult,
    bool clearDeclineResult = false,
    Set<String>? activeMutatingRequestIds,
    String? languageCode,
    FailureType? failureType,
    bool clearFailure = false,
    String? failureCode,
  }) {
    return TicketFlexReceiverState(
      status: status ?? this.status,
      requests: requests ?? this.requests,
      acceptResult: clearAcceptResult
          ? null
          : (acceptResult ?? this.acceptResult),
      declineResult: clearDeclineResult
          ? null
          : (declineResult ?? this.declineResult),
      activeMutatingRequestIds:
          activeMutatingRequestIds ?? this.activeMutatingRequestIds,
      languageCode: languageCode ?? this.languageCode,
      failureType: clearFailure ? null : (failureType ?? this.failureType),
      failureCode: clearFailure ? null : (failureCode ?? this.failureCode),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    requests,
    acceptResult,
    declineResult,
    activeMutatingRequestIds,
    languageCode,
    failureType,
    failureCode,
  ];
}
