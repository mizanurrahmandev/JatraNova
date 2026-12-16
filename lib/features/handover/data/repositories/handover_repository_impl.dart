import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/data/datasources/handover_local_datasource.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/repositories/i_handover_repository.dart';
import 'package:sqflite/sqflite.dart';

/// SQLite-backed repository for the Step 3 Ticket Flex lifecycle (`D4`–`D6`):
/// eligibility inspection, request creation, sender cancellation, and simulated
/// Demo Operator approval/rejection.
///
/// Receiver acceptance/decline (`loadReceiverTicketFlexRequests`,
/// `acceptApprovedTicketFlexRequest`, `declineApprovedTicketFlexRequest`) is
/// intentionally deferred to Step 4.
@LazySingleton(as: IHandoverRepository)
class HandoverRepositoryImpl implements IHandoverRepository {
  HandoverRepositoryImpl(this._localDataSource);

  final IHandoverLocalDataSource _localDataSource;

  @override
  Future<Either<Failure, TicketFlexEligibilityEntity>>
  loadTicketFlexEligibility({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  }) {
    return _guardAction<TicketFlexEligibilityEntity>(
      unknownErrorCode: 'ticket_flex_eligibility_failed',
      action: () => _localDataSource.loadTicketFlexEligibility(
        authenticatedUserId: authenticatedUserId,
        ticketNumber: ticketNumber,
        languageCode: languageCode,
        nowUtcMs: nowUtcMs,
      ),
    );
  }

  @override
  Future<Either<Failure, SenderTicketFlexRequestEntity>> createTicketFlexRequest({
    required String authenticatedUserId,
    required String ticketNumber,
    required String receiverFullName,
    required String normalizedReceiverMobile,
    String? optionalMessage,
    required String languageCode,
    required int nowUtcMs,
  }) {
    return _guardAction<SenderTicketFlexRequestEntity>(
      unknownErrorCode: 'ticket_flex_create_failed',
      action: () => _localDataSource.createTicketFlexRequest(
        authenticatedUserId: authenticatedUserId,
        ticketNumber: ticketNumber,
        receiverFullName: receiverFullName,
        normalizedReceiverMobile: normalizedReceiverMobile,
        optionalMessage: optionalMessage,
        languageCode: languageCode,
        nowUtcMs: nowUtcMs,
      ),
    );
  }

  @override
  Future<Either<Failure, SenderTicketFlexRequestEntity>> cancelTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  }) {
    return _guardAction<SenderTicketFlexRequestEntity>(
      unknownErrorCode: 'ticket_flex_cancel_failed',
      action: () => _localDataSource.cancelTicketFlexRequest(
        authenticatedUserId: authenticatedUserId,
        requestId: requestId,
        languageCode: languageCode,
        nowUtcMs: nowUtcMs,
      ),
    );
  }

  @override
  Future<Either<Failure, List<SenderTicketFlexRequestEntity>>>
  loadSenderTicketFlexRequests({
    required String authenticatedUserId,
    required String languageCode,
  }) {
    return _guardAction<List<SenderTicketFlexRequestEntity>>(
      unknownErrorCode: 'ticket_flex_sender_load_failed',
      action: () => _localDataSource.loadSenderTicketFlexRequests(
        authenticatedUserId: authenticatedUserId,
        languageCode: languageCode,
      ),
    );
  }

  @override
  Future<Either<Failure, List<DemoOperatorFlexRequestEntity>>>
  loadDemoOperatorPendingRequests({required String languageCode}) {
    return _guardAction<List<DemoOperatorFlexRequestEntity>>(
      unknownErrorCode: 'demo_operator_load_failed',
      action: () => _localDataSource.loadDemoOperatorPendingRequests(
        languageCode: languageCode,
      ),
    );
  }

  @override
  Future<Either<Failure, DemoOperatorFlexDecisionEntity>>
  decideDemoOperatorRequest({
    required String requestId,
    required DemoOperatorFlexDecision decision,
    required String languageCode,
    required int nowUtcMs,
  }) {
    return _guardAction<DemoOperatorFlexDecisionEntity>(
      unknownErrorCode: 'demo_operator_decision_failed',
      action: () => _localDataSource.decideDemoOperatorRequest(
        requestId: requestId,
        decision: decision,
        languageCode: languageCode,
        nowUtcMs: nowUtcMs,
      ),
    );
  }

  @override
  Future<Either<Failure, List<ReceiverTicketFlexRequestEntity>>>
  loadReceiverTicketFlexRequests({
    required String authenticatedUserId,
    required String languageCode,
  }) {
    return _guardAction<List<ReceiverTicketFlexRequestEntity>>(
      unknownErrorCode: 'ticket_flex_receiver_load_failed',
      action: () => _localDataSource.loadReceiverTicketFlexRequests(
        authenticatedUserId: authenticatedUserId,
        languageCode: languageCode,
      ),
    );
  }

  @override
  Future<Either<Failure, ReceiverAcceptTicketFlexResultEntity>>
  acceptApprovedTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  }) {
    return _guardAction<ReceiverAcceptTicketFlexResultEntity>(
      unknownErrorCode: 'ticket_flex_accept_failed',
      action: () => _localDataSource.acceptApprovedTicketFlexRequest(
        authenticatedUserId: authenticatedUserId,
        requestId: requestId,
        languageCode: languageCode,
        nowUtcMs: nowUtcMs,
      ),
    );
  }

  @override
  Future<Either<Failure, ReceiverDeclineTicketFlexResultEntity>>
  declineApprovedTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  }) {
    return _guardAction<ReceiverDeclineTicketFlexResultEntity>(
      unknownErrorCode: 'ticket_flex_decline_failed',
      action: () => _localDataSource.declineApprovedTicketFlexRequest(
        authenticatedUserId: authenticatedUserId,
        requestId: requestId,
        languageCode: languageCode,
        nowUtcMs: nowUtcMs,
      ),
    );
  }

  Future<Either<Failure, T>> _guardAction<T>({
    required String unknownErrorCode,
    required Future<T> Function() action,
  }) async {
    try {
      final result = await action();
      return Right<Failure, T>(result);
    } on HandoverLocalException catch (e) {
      return Left<Failure, T>(e.failure);
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        return Left<Failure, T>(
          const Failure(
            type: FailureType.conflict,
            code: 'active_ticket_flex_exists',
          ),
        );
      }
      return Left<Failure, T>(
        const Failure(type: FailureType.database, code: 'database_error'),
      );
    } catch (_) {
      return Left<Failure, T>(
        Failure(type: FailureType.unknown, code: unknownErrorCode),
      );
    }
  }
}
