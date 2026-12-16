import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';

/// Domain repository contract for the authenticated Ticket Flex (`features/handover`)
/// request, Demo Operator decision, and atomic ownership-transfer lifecycle.
///
/// Implementations must enforce all SQLite transaction, ownership, privacy,
/// and cutoff rules without exposing raw rows or QR secrets.
abstract class IHandoverRepository {
  /// Loads non-mutating Ticket Flex eligibility and 30/50/20 split preview for
  /// [ticketNumber] strictly owned by [authenticatedUserId].
  Future<Either<Failure, TicketFlexEligibilityEntity>> loadTicketFlexEligibility({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  });

  /// Creates one `pending` Ticket Flex request inside an atomic transaction
  /// while keeping the sender's original ticket and active QR untouched.
  Future<Either<Failure, SenderTicketFlexRequestEntity>> createTicketFlexRequest({
    required String authenticatedUserId,
    required String ticketNumber,
    required String receiverFullName,
    required String normalizedReceiverMobile,
    String? optionalMessage,
    required String languageCode,
    required int nowUtcMs,
  });

  /// Cancels an active (`pending` or `approved`) Ticket Flex request belonging
  /// to [authenticatedUserId] (`D4`).
  Future<Either<Failure, SenderTicketFlexRequestEntity>> cancelTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  });

  /// Lists sender-owned outgoing/historical Ticket Flex requests using the
  /// neutral privacy-safe projection (`D7A`).
  Future<Either<Failure, List<SenderTicketFlexRequestEntity>>>
  loadSenderTicketFlexRequests({
    required String authenticatedUserId,
    required String languageCode,
  });

  /// Lists receiver-addressed incoming/historical Ticket Flex requests for
  /// [authenticatedUserId] (`D6`, `D7B`).
  Future<Either<Failure, List<ReceiverTicketFlexRequestEntity>>>
  loadReceiverTicketFlexRequests({
    required String authenticatedUserId,
    required String languageCode,
  });

  /// Atomically accepts an `approved` request owned by receiver
  /// [authenticatedUserId], issuing a new replacement ticket + active encrypted
  /// QR, revoking the old ticket & QR, writing history + 30/50/20 split, and
  /// notifying both accounts (`D6`, `D7A`, `D7B`, `D8`).
  Future<Either<Failure, ReceiverAcceptTicketFlexResultEntity>>
  acceptApprovedTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  });

  /// Atomically declines an `approved` request addressed to receiver
  /// [authenticatedUserId] without revoking or transferring the sender ticket.
  Future<Either<Failure, ReceiverDeclineTicketFlexResultEntity>>
  declineApprovedTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  });

  /// Loads `pending` Ticket Flex requests for the local Demo Operator screen
  /// under Settings (`D6`, `Q-06`).
  Future<Either<Failure, List<DemoOperatorFlexRequestEntity>>>
  loadDemoOperatorPendingRequests({required String languageCode});

  /// Transitions a `pending` request to `approved` or `rejected` inside an
  /// atomic Demo Operator decision transaction (`D6`).
  Future<Either<Failure, DemoOperatorFlexDecisionEntity>>
  decideDemoOperatorRequest({
    required String requestId,
    required DemoOperatorFlexDecision decision,
    required String languageCode,
    required int nowUtcMs,
  });
}
