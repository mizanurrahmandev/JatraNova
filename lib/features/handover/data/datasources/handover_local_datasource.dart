import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/validators/auth_input_normalizer.dart';
import 'package:jatra_nova/features/handover/data/models/ticket_flex_request_model.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/domain/services/ticket_flex_eligibility_validator.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Typed data-layer exception wrapping a domain [Failure] so SQLite
/// transactions roll back cleanly while preserving exact failure semantics.
class HandoverLocalException implements Exception {
  const HandoverLocalException(this.failure);

  final Failure failure;
}

abstract class IHandoverLocalDataSource {
  Future<TicketFlexEligibilityEntity> loadTicketFlexEligibility({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  });

  Future<SenderTicketFlexRequestEntity> createTicketFlexRequest({
    required String authenticatedUserId,
    required String ticketNumber,
    required String receiverFullName,
    required String normalizedReceiverMobile,
    String? optionalMessage,
    required String languageCode,
    required int nowUtcMs,
  });

  Future<SenderTicketFlexRequestEntity> cancelTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  });

  Future<List<SenderTicketFlexRequestEntity>> loadSenderTicketFlexRequests({
    required String authenticatedUserId,
    required String languageCode,
  });

  Future<List<DemoOperatorFlexRequestEntity>> loadDemoOperatorPendingRequests({
    required String languageCode,
  });

  Future<DemoOperatorFlexDecisionEntity> decideDemoOperatorRequest({
    required String requestId,
    required DemoOperatorFlexDecision decision,
    required String languageCode,
    required int nowUtcMs,
  });

  Future<List<ReceiverTicketFlexRequestEntity>> loadReceiverTicketFlexRequests({
    required String authenticatedUserId,
    required String languageCode,
  });

  Future<ReceiverAcceptTicketFlexResultEntity> acceptApprovedTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  });

  Future<ReceiverDeclineTicketFlexResultEntity> declineApprovedTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  });
}

@LazySingleton(as: IHandoverLocalDataSource)
class HandoverLocalDataSourceImpl implements IHandoverLocalDataSource {
  HandoverLocalDataSourceImpl(this._database, this._qrTokenService)
    : onBeforeCreateNotification = null,
      onBeforeCancelNotification = null,
      onBeforeDecisionNotification = null,
      onBeforeAcceptHistoryInsert = null,
      onBeforeAcceptNotification = null,
      onBeforeDeclineNotification = null,
      ticketNumberGeneratorForTesting = null;

  @visibleForTesting
  HandoverLocalDataSourceImpl.withTestHooks(
    this._database,
    this._qrTokenService, {
    this.onBeforeCreateNotification,
    this.onBeforeCancelNotification,
    this.onBeforeDecisionNotification,
    this.onBeforeAcceptHistoryInsert,
    this.onBeforeAcceptNotification,
    this.onBeforeDeclineNotification,
    this.ticketNumberGeneratorForTesting,
  });

  static const int _maxOptionalMessageLength = 250;
  static const Uuid _uuid = Uuid();

  final Database _database;
  final IQrTokenService _qrTokenService;

  @visibleForTesting
  final Future<void> Function(Transaction txn)? onBeforeCreateNotification;

  @visibleForTesting
  final Future<void> Function(Transaction txn)? onBeforeCancelNotification;

  @visibleForTesting
  final Future<void> Function(Transaction txn)? onBeforeDecisionNotification;

  @visibleForTesting
  final Future<void> Function(Transaction txn)? onBeforeAcceptHistoryInsert;

  @visibleForTesting
  final Future<void> Function(Transaction txn)? onBeforeAcceptNotification;

  @visibleForTesting
  final Future<void> Function(Transaction txn)? onBeforeDeclineNotification;

  @visibleForTesting
  final String Function(int nowUtcMs, int attempt)?
  ticketNumberGeneratorForTesting;

  @override
  Future<TicketFlexEligibilityEntity> loadTicketFlexEligibility({
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    final context = await _loadEligibilityContext(
      _database,
      authenticatedUserId: trimmedUserId,
      ticketNumber: ticketNumber,
      languageCode: languageCode,
    );

    final evaluation = TicketFlexEligibilityValidator.evaluate(
      TicketFlexEligibilityInput(
        actingUserId: trimmedUserId,
        ticketOwnerUserId: context.ticketOwnerUserId,
        bookingUserId: context.bookingUserId,
        bookingType: context.bookingType,
        bookingStatus: context.bookingStatus,
        ticketStatus: context.ticketStatus,
        hasExistingCancellation: context.hasCancellationRow,
        isTransferredReplacementTicket: context.isTransferredReplacement,
        hasActiveFlexRequest: context.activeRequestStatus != null,
        legCount: context.legs.length,
        leg1Order: context.leg1?.legOrder,
        leg1BoardingStatus: context.leg1?.boardingStatus,
        operatorAllowsExchange: context.leg1?.operatorAllowsExchange ?? false,
        exchangeCutoffMinutes: context.leg1?.exchangeCutoffMinutes ?? -1,
        leg1DepartureAtUtcMs: context.leg1?.departureAtUtcMs ?? 0,
        nowUtcMs: nowUtcMs,
      ),
    );

    TicketFlexRevenueSplit? splitPreview;
    if (evaluation.isEligible) {
      final splitResult = HandoverCalculator.calculateSplit(
        originalTicketPriceMinor: context.originalTicketPriceMinor,
      );
      splitPreview = splitResult.fold(
        (Failure err) => throw HandoverLocalException(err),
        (TicketFlexRevenueSplit value) => value,
      );
    }

    final displayLeg = context.leg1 ?? context.legs.firstOrNull;
    return TicketFlexEligibilityEntity(
      ticketNumber: context.ticketNumber,
      bookingNumber: context.bookingNumber,
      bookingType: context.bookingType,
      ticketStatus: context.ticketStatus,
      bookingStatus: context.bookingStatus,
      isEligible: evaluation.isEligible,
      originalTicketPriceMinor: context.originalTicketPriceMinor,
      operatorName: displayLeg?.operatorName ?? '',
      busName: displayLeg?.busName ?? '',
      originName: displayLeg?.originName ?? '',
      destinationName: context.legs.lastOrNull?.destinationName ?? '',
      seatNumber: displayLeg?.seatNumber ?? '',
      departureAt: TicketFlexDataMappers.utcMsToLocalDateTime(
        displayLeg?.departureAtUtcMs ?? 0,
      ),
      exchangeCutoffMinutes: displayLeg?.exchangeCutoffMinutes ?? 0,
      cutoffDeadlineAt: evaluation.cutoffDeadlineUtcMs != null
          ? TicketFlexDataMappers.utcMsToLocalDateTime(
              evaluation.cutoffDeadlineUtcMs!,
            )
          : null,
      revenueSplitPreview: splitPreview,
      ineligibilityReason: evaluation.ineligibilityReason,
      activeRequestStatus: context.activeRequestStatus,
    );
  }

  @override
  Future<SenderTicketFlexRequestEntity> createTicketFlexRequest({
    required String authenticatedUserId,
    required String ticketNumber,
    required String receiverFullName,
    required String normalizedReceiverMobile,
    String? optionalMessage,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    final trimmedSenderId = authenticatedUserId.trim();
    if (trimmedSenderId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }
    final trimmedTicketNumber = ticketNumber.trim();
    if (trimmedTicketNumber.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'ticket_number_required'),
      );
    }
    final trimmedReceiverName = receiverFullName.trim();
    if (trimmedReceiverName.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'receiver_name_required'),
      );
    }
    final canonicalMobile = AuthInputNormalizer.normalizeBangladeshMobile(
      normalizedReceiverMobile,
    );
    if (canonicalMobile == null) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'receiver_mobile_invalid'),
      );
    }
    final normalizedMessage = _normalizeOptionalMessage(optionalMessage);

    return _database.transaction<SenderTicketFlexRequestEntity>((
      Transaction txn,
    ) async {
      final context = await _loadEligibilityContext(
        txn,
        authenticatedUserId: trimmedSenderId,
        ticketNumber: trimmedTicketNumber,
        languageCode: languageCode,
      );

      final evaluation = TicketFlexEligibilityValidator.evaluate(
        TicketFlexEligibilityInput(
          actingUserId: trimmedSenderId,
          ticketOwnerUserId: context.ticketOwnerUserId,
          bookingUserId: context.bookingUserId,
          bookingType: context.bookingType,
          bookingStatus: context.bookingStatus,
          ticketStatus: context.ticketStatus,
          hasExistingCancellation: context.hasCancellationRow,
          isTransferredReplacementTicket: context.isTransferredReplacement,
          hasActiveFlexRequest: context.activeRequestStatus != null,
          legCount: context.legs.length,
          leg1Order: context.leg1?.legOrder,
          leg1BoardingStatus: context.leg1?.boardingStatus,
          operatorAllowsExchange: context.leg1?.operatorAllowsExchange ?? false,
          exchangeCutoffMinutes: context.leg1?.exchangeCutoffMinutes ?? -1,
          leg1DepartureAtUtcMs: context.leg1?.departureAtUtcMs ?? 0,
          nowUtcMs: nowUtcMs,
        ),
      );
      if (!evaluation.isEligible) {
        throw HandoverLocalException(
          _mapIneligibilityFailure(evaluation.ineligibilityReason),
        );
      }

      // Resolve exact registered receiver account by canonical mobile without
      // exposing unrelated user records.
      final receiverRows = await txn.query(
        DbTables.users,
        columns: const <String>[UsersCols.id],
        where: '${UsersCols.mobile} = ?',
        whereArgs: <Object?>[canonicalMobile],
        limit: 1,
      );
      if (receiverRows.isEmpty) {
        throw const HandoverLocalException(
          Failure(type: FailureType.notFound, code: 'receiver_not_found'),
        );
      }
      final receiverUserId = receiverRows.first[UsersCols.id]! as String;
      if (receiverUserId == trimmedSenderId) {
        throw const HandoverLocalException(
          Failure(
            type: FailureType.validation,
            code: 'cannot_transfer_to_self',
          ),
        );
      }

      final requestId = _uuid.v4();
      try {
        await txn.insert(DbTables.ticketExchangeRequests, <String, Object?>{
          TicketExchangeRequestsCols.id: requestId,
          TicketExchangeRequestsCols.ticketId: context.ticketId,
          TicketExchangeRequestsCols.senderUserId: trimmedSenderId,
          TicketExchangeRequestsCols.receiverUserId: receiverUserId,
          TicketExchangeRequestsCols.receiverNameSnapshot: trimmedReceiverName,
          TicketExchangeRequestsCols.receiverMobileSnapshot: canonicalMobile,
          TicketExchangeRequestsCols.optionalMessage: normalizedMessage,
          TicketExchangeRequestsCols.status: 'pending',
          TicketExchangeRequestsCols.createdAt: nowUtcMs,
          TicketExchangeRequestsCols.updatedAt: nowUtcMs,
        });
      } on DatabaseException catch (e) {
        if (e.isUniqueConstraintError()) {
          throw const HandoverLocalException(
            Failure(
              type: FailureType.conflict,
              code: 'active_ticket_flex_exists',
            ),
          );
        }
        rethrow;
      }

      if (onBeforeCreateNotification != null) {
        await onBeforeCreateNotification!(txn);
      }

      final leg = context.leg1!;
      await _insertExchangeNotificationInTxn(
        txn,
        userId: receiverUserId,
        requestId: requestId,
        titleEn: 'New Ticket Flex Request (Demo)',
        titleBn: 'নতুন টিকিট ফ্লেক্স অনুরোধ (ডেমো)',
        messageEn:
            'You have a pending Ticket Flex request for ${leg.routeEn} (${leg.seatNumber}) awaiting Demo Operator approval.',
        messageBn:
            '${leg.routeBn} (${leg.seatNumber}) যাত্রার জন্য আপনার কাছে একটি টিকিট ফ্লেক্স অনুরোধ এসেছে (ডেমো অপারেটর অনুমোদনের অপেক্ষায়)।',
        createdAtUtcMs: nowUtcMs,
      );

      return _loadSingleSenderRequestInTxn(
        txn,
        senderUserId: trimmedSenderId,
        requestId: requestId,
        languageCode: languageCode,
      );
    });
  }

  @override
  Future<SenderTicketFlexRequestEntity> cancelTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    final trimmedSenderId = authenticatedUserId.trim();
    final trimmedRequestId = requestId.trim();
    if (trimmedSenderId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }
    if (trimmedRequestId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'request_id_required'),
      );
    }

    return _database.transaction<SenderTicketFlexRequestEntity>((
      Transaction txn,
    ) async {
      final rows = await txn.rawQuery(
        '''
        SELECT
          ter.${TicketExchangeRequestsCols.id} AS request_id,
          ter.${TicketExchangeRequestsCols.receiverUserId} AS receiver_user_id,
          ter.${TicketExchangeRequestsCols.status} AS request_status,
          tr.${TripsCols.originStopId},
          orig.${StopsCols.nameEn} AS origin_name_en,
          orig.${StopsCols.nameBn} AS origin_name_bn,
          dest.${StopsCols.nameEn} AS destination_name_en,
          dest.${StopsCols.nameBn} AS destination_name_bn
        FROM ${DbTables.ticketExchangeRequests} ter
        INNER JOIN ${DbTables.tickets} t
          ON t.${TicketsCols.id} = ter.${TicketExchangeRequestsCols.ticketId}
        INNER JOIN ${DbTables.ticketLegs} tl
          ON tl.${TicketLegsCols.ticketId} = t.${TicketsCols.id}
         AND tl.${TicketLegsCols.legOrder} = 1
        INNER JOIN ${DbTables.bookingLegs} bl
          ON bl.${BookingLegsCols.id} = tl.${TicketLegsCols.bookingLegId}
        INNER JOIN ${DbTables.trips} tr
          ON tr.${TripsCols.id} = bl.${BookingLegsCols.tripId}
        INNER JOIN ${DbTables.stops} orig
          ON orig.${StopsCols.id} = tr.${TripsCols.originStopId}
        INNER JOIN ${DbTables.stops} dest
          ON dest.${StopsCols.id} = tr.${TripsCols.destinationStopId}
        WHERE ter.${TicketExchangeRequestsCols.id} = ?
          AND ter.${TicketExchangeRequestsCols.senderUserId} = ?
          AND t.${TicketsCols.ownerUserId} = ?
        LIMIT 1
        ''',
        <Object?>[trimmedRequestId, trimmedSenderId, trimmedSenderId],
      );

      if (rows.isEmpty) {
        throw const HandoverLocalException(
          Failure(
            type: FailureType.notFound,
            code: 'ticket_flex_request_not_found',
          ),
        );
      }

      final row = rows.first;
      final currentStatus = row['request_status']! as String;
      if (currentStatus != 'pending' && currentStatus != 'approved') {
        throw const HandoverLocalException(
          Failure(
            type: FailureType.conflict,
            code: 'ticket_flex_request_not_cancellable',
          ),
        );
      }

      final updatedRows = await txn.update(
        DbTables.ticketExchangeRequests,
        <String, Object?>{
          TicketExchangeRequestsCols.status: 'cancelled',
          TicketExchangeRequestsCols.updatedAt: nowUtcMs,
        },
        where:
            '${TicketExchangeRequestsCols.id} = ? AND ${TicketExchangeRequestsCols.senderUserId} = ? AND ${TicketExchangeRequestsCols.status} IN (?, ?)',
        whereArgs: <Object?>[
          trimmedRequestId,
          trimmedSenderId,
          'pending',
          'approved',
        ],
      );
      if (updatedRows != 1) {
        throw const HandoverLocalException(
          Failure(
            type: FailureType.conflict,
            code: 'ticket_flex_request_not_cancellable',
          ),
        );
      }

      if (onBeforeCancelNotification != null) {
        await onBeforeCancelNotification!(txn);
      }

      final receiverUserId = row['receiver_user_id']! as String;
      final routeEn =
          '${row['origin_name_en']! as String} → ${row['destination_name_en']! as String}';
      final routeBn =
          '${row['origin_name_bn']! as String} → ${row['destination_name_bn']! as String}';

      await _insertExchangeNotificationInTxn(
        txn,
        userId: receiverUserId,
        requestId: trimmedRequestId,
        titleEn: 'Ticket Flex Request Cancelled',
        titleBn: 'টিকিট ফ্লেক্স অনুরোধ বাতিল হয়েছে',
        messageEn:
            'The sender cancelled the Ticket Flex request for $routeEn before completion.',
        messageBn:
            'হস্তান্তর সম্পন্ন হওয়ার আগেই প্রেরক $routeBn যাত্রার টিকিট ফ্লেক্স অনুরোধটি বাতিল করেছেন।',
        createdAtUtcMs: nowUtcMs,
      );

      return _loadSingleSenderRequestInTxn(
        txn,
        senderUserId: trimmedSenderId,
        requestId: trimmedRequestId,
        languageCode: languageCode,
      );
    });
  }

  @override
  Future<List<SenderTicketFlexRequestEntity>> loadSenderTicketFlexRequests({
    required String authenticatedUserId,
    required String languageCode,
  }) async {
    final trimmedUserId = authenticatedUserId.trim();
    if (trimmedUserId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    final rows = await _database.rawQuery(
      '''
      $_senderRequestSelectBase
      WHERE ter.${TicketExchangeRequestsCols.senderUserId} = ?
        AND t.${TicketsCols.ownerUserId} = ?
      ORDER BY ter.${TicketExchangeRequestsCols.updatedAt} DESC,
               ter.${TicketExchangeRequestsCols.createdAt} DESC
      ''',
      <Object?>[trimmedUserId, trimmedUserId],
    );

    return rows
        .map(
          (Map<String, Object?> row) => TicketFlexDataMappers.mapSenderRequestRow(
            row,
            languageCode: languageCode,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<List<DemoOperatorFlexRequestEntity>> loadDemoOperatorPendingRequests({
    required String languageCode,
  }) async {
    final rows = await _database.rawQuery(
      '''
      SELECT
        ter.${TicketExchangeRequestsCols.id} AS request_id,
        ter.${TicketExchangeRequestsCols.receiverNameSnapshot},
        ter.${TicketExchangeRequestsCols.receiverMobileSnapshot},
        ter.${TicketExchangeRequestsCols.optionalMessage},
        ter.${TicketExchangeRequestsCols.status},
        ter.${TicketExchangeRequestsCols.createdAt},
        ter.${TicketExchangeRequestsCols.updatedAt},
        t.${TicketsCols.ticketNumber},
        t.${TicketsCols.originalTicketPriceMinor},
        sender.${UsersCols.fullName} AS sender_full_name,
        bp.${BookingPassengersCols.seatNumberSnapshot},
        tr.${TripsCols.busNameEn},
        tr.${TripsCols.busNameBn},
        tr.${TripsCols.departureAt},
        tr.${TripsCols.arrivalAt},
        op.${BusOperatorsCols.nameEn} AS operator_name_en,
        op.${BusOperatorsCols.nameBn} AS operator_name_bn,
        op.${BusOperatorsCols.exchangeCutoffMinutes},
        orig.${StopsCols.nameEn} AS origin_name_en,
        orig.${StopsCols.nameBn} AS origin_name_bn,
        dest.${StopsCols.nameEn} AS destination_name_en,
        dest.${StopsCols.nameBn} AS destination_name_bn
      FROM ${DbTables.ticketExchangeRequests} ter
      INNER JOIN ${DbTables.tickets} t
        ON t.${TicketsCols.id} = ter.${TicketExchangeRequestsCols.ticketId}
      INNER JOIN ${DbTables.users} sender
        ON sender.${UsersCols.id} = ter.${TicketExchangeRequestsCols.senderUserId}
      INNER JOIN ${DbTables.ticketLegs} tl
        ON tl.${TicketLegsCols.ticketId} = t.${TicketsCols.id}
       AND tl.${TicketLegsCols.legOrder} = 1
      INNER JOIN ${DbTables.bookingLegs} bl
        ON bl.${BookingLegsCols.id} = tl.${TicketLegsCols.bookingLegId}
      INNER JOIN ${DbTables.bookingPassengers} bp
        ON bp.${BookingPassengersCols.id} = tl.${TicketLegsCols.bookingPassengerId}
      INNER JOIN ${DbTables.trips} tr
        ON tr.${TripsCols.id} = bl.${BookingLegsCols.tripId}
      INNER JOIN ${DbTables.busOperators} op
        ON op.${BusOperatorsCols.id} = tr.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = tr.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = tr.${TripsCols.destinationStopId}
      WHERE ter.${TicketExchangeRequestsCols.status} = 'pending'
      ORDER BY ter.${TicketExchangeRequestsCols.createdAt} ASC,
               ter.${TicketExchangeRequestsCols.id} ASC
      ''',
    );

    return rows
        .map(
          (Map<String, Object?> row) =>
              TicketFlexDataMappers.mapDemoOperatorPendingRow(
                row,
                languageCode: languageCode,
              ),
        )
        .toList(growable: false);
  }

  @override
  Future<DemoOperatorFlexDecisionEntity> decideDemoOperatorRequest({
    required String requestId,
    required DemoOperatorFlexDecision decision,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    final trimmedRequestId = requestId.trim();
    if (trimmedRequestId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'request_id_required'),
      );
    }

    return _database.transaction<DemoOperatorFlexDecisionEntity>((
      Transaction txn,
    ) async {
      final requestRows = await txn.query(
        DbTables.ticketExchangeRequests,
        columns: const <String>[
          TicketExchangeRequestsCols.id,
          TicketExchangeRequestsCols.ticketId,
          TicketExchangeRequestsCols.senderUserId,
          TicketExchangeRequestsCols.receiverUserId,
          TicketExchangeRequestsCols.status,
        ],
        where: '${TicketExchangeRequestsCols.id} = ?',
        whereArgs: <Object?>[trimmedRequestId],
        limit: 1,
      );
      if (requestRows.isEmpty) {
        throw const HandoverLocalException(
          Failure(
            type: FailureType.notFound,
            code: 'ticket_flex_request_not_found',
          ),
        );
      }

      final requestRow = requestRows.first;
      final currentStatus =
          requestRow[TicketExchangeRequestsCols.status]! as String;
      if (currentStatus != 'pending') {
        throw const HandoverLocalException(
          Failure(
            type: FailureType.conflict,
            code: 'ticket_flex_already_decided',
          ),
        );
      }

      final ticketId = requestRow[TicketExchangeRequestsCols.ticketId]! as String;
      final senderUserId =
          requestRow[TicketExchangeRequestsCols.senderUserId]! as String;
      final receiverUserId =
          requestRow[TicketExchangeRequestsCols.receiverUserId]! as String;

      if (senderUserId == receiverUserId) {
        throw const HandoverLocalException(
          Failure(
            type: FailureType.validation,
            code: 'cannot_transfer_to_self',
          ),
        );
      }

      final context = await _loadEligibilityContextByTicketId(
        txn,
        ticketId: ticketId,
        languageCode: languageCode,
        excludeRequestIdForActiveCheck: trimmedRequestId,
      );
      if (context == null) {
        throw const HandoverLocalException(
          Failure(type: FailureType.notFound, code: 'ticket_not_found'),
        );
      }

      // Revalidate ownership, ticket status, booking status, cancellation,
      // replacement status, single pending leg, operator permission, and cutoff
      // inside this transaction before finalizing decision (`D4`–`D7B`).
      final evaluation = TicketFlexEligibilityValidator.evaluate(
        TicketFlexEligibilityInput(
          actingUserId: senderUserId,
          ticketOwnerUserId: context.ticketOwnerUserId,
          bookingUserId: context.bookingUserId,
          bookingType: context.bookingType,
          bookingStatus: context.bookingStatus,
          ticketStatus: context.ticketStatus,
          hasExistingCancellation: context.hasCancellationRow,
          isTransferredReplacementTicket: context.isTransferredReplacement,
          hasActiveFlexRequest: context.activeRequestStatus != null,
          legCount: context.legs.length,
          leg1Order: context.leg1?.legOrder,
          leg1BoardingStatus: context.leg1?.boardingStatus,
          operatorAllowsExchange: context.leg1?.operatorAllowsExchange ?? false,
          exchangeCutoffMinutes: context.leg1?.exchangeCutoffMinutes ?? -1,
          leg1DepartureAtUtcMs: context.leg1?.departureAtUtcMs ?? 0,
          nowUtcMs: nowUtcMs,
        ),
      );
      if (!evaluation.isEligible) {
        throw HandoverLocalException(
          _mapIneligibilityFailure(evaluation.ineligibilityReason),
        );
      }

      final isApproved = decision == DemoOperatorFlexDecision.approve;
      final dbTargetStatus = isApproved ? 'approved' : 'rejected';

      final updatedRows = await txn.update(
        DbTables.ticketExchangeRequests,
        <String, Object?>{
          TicketExchangeRequestsCols.status: dbTargetStatus,
          TicketExchangeRequestsCols.updatedAt: nowUtcMs,
        },
        where:
            '${TicketExchangeRequestsCols.id} = ? AND ${TicketExchangeRequestsCols.status} = ?',
        whereArgs: <Object?>[trimmedRequestId, 'pending'],
      );
      if (updatedRows != 1) {
        throw const HandoverLocalException(
          Failure(
            type: FailureType.conflict,
            code: 'ticket_flex_already_decided',
          ),
        );
      }

      if (onBeforeDecisionNotification != null) {
        await onBeforeDecisionNotification!(txn);
      }

      final leg = context.leg1!;
      if (isApproved) {
        await _insertExchangeNotificationInTxn(
          txn,
          userId: senderUserId,
          requestId: trimmedRequestId,
          titleEn: 'Ticket Flex Approved (Demo Operator)',
          titleBn: 'টিকিট ফ্লেক্স অনুমোদিত হয়েছে (ডেমো অপারেটর)',
          messageEn:
              'Demo Operator approved your Ticket Flex request for ticket ${context.ticketNumber} (${leg.routeEn}). Waiting for receiver response.',
          messageBn:
              'ডেমো অপারেটর আপনার টিকিট ${context.ticketNumber} (${leg.routeBn})-এর টিকিট ফ্লেক্স অনুরোধটি অনুমোদন করেছেন। প্রাপকের সম্মতির অপেক্ষায় রয়েছে।',
          createdAtUtcMs: nowUtcMs,
        );
        await _insertExchangeNotificationInTxn(
          txn,
          userId: receiverUserId,
          requestId: trimmedRequestId,
          titleEn: 'Incoming Ticket Flex Request',
          titleBn: 'গ্রহণযোগ্য টিকিট ফ্লেক্স অনুরোধ',
          messageEn:
              'Demo Operator approved a Ticket Flex transfer to you for ${leg.routeEn} (Seat ${leg.seatNumber}). Open Ticket Flex to accept or decline.',
          messageBn:
              '${leg.routeBn} (আসন ${leg.seatNumber}) যাত্রার জন্য একটি অনুমোদিত টিকিট ফ্লেক্স হস্তান্তর অনুরোধ আপনার অপেক্ষায় রয়েছে। গ্রহণ বা প্রত্যাখ্যান করতে টিকিট ফ্লেক্স খুলুন।',
          createdAtUtcMs: nowUtcMs,
        );
      } else {
        await _insertExchangeNotificationInTxn(
          txn,
          userId: senderUserId,
          requestId: trimmedRequestId,
          titleEn: 'Ticket Flex Rejected (Demo Operator)',
          titleBn: 'টিকিট ফ্লেক্স প্রত্যাখ্যাত হয়েছে (ডেমো অপারেটর)',
          messageEn:
              'Demo Operator rejected your Ticket Flex request for ticket ${context.ticketNumber}. Your original ticket remains active.',
          messageBn:
              'ডেমো অপারেটর আপনার টিকিট ${context.ticketNumber}-এর টিকিট ফ্লেক্স অনুরোধটি প্রত্যাখ্যান করেছেন। আপনার মূল টিকিটটি সক্রিয় রয়েছে।',
          createdAtUtcMs: nowUtcMs,
        );
        await _insertExchangeNotificationInTxn(
          txn,
          userId: receiverUserId,
          requestId: trimmedRequestId,
          titleEn: 'Ticket Flex Request Closed',
          titleBn: 'টিকিট ফ্লেক্স অনুরোধ বন্ধ হয়েছে',
          messageEn:
              'The Ticket Flex request for ${leg.routeEn} was rejected by Demo Operator.',
          messageBn:
              'ডেমো অপারেটর ${leg.routeBn} যাত্রার টিকিট ফ্লেক্স অনুরোধটি প্রত্যাখ্যান করেছেন।',
          createdAtUtcMs: nowUtcMs,
        );
      }

      return DemoOperatorFlexDecisionEntity(
        requestId: trimmedRequestId,
        status: isApproved
            ? TicketFlexStatus.approved
            : TicketFlexStatus.rejected,
        updatedAt: TicketFlexDataMappers.utcMsToLocalDateTime(nowUtcMs),
      );
    });
  }

  @override
  Future<List<ReceiverTicketFlexRequestEntity>> loadReceiverTicketFlexRequests({
    required String authenticatedUserId,
    required String languageCode,
  }) async {
    final trimmedReceiverId = authenticatedUserId.trim();
    if (trimmedReceiverId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }

    final rows = await _database.rawQuery(
      '''
      SELECT
        ter.${TicketExchangeRequestsCols.id} AS request_id,
        ter.${TicketExchangeRequestsCols.optionalMessage},
        ter.${TicketExchangeRequestsCols.status},
        ter.${TicketExchangeRequestsCols.createdAt},
        ter.${TicketExchangeRequestsCols.updatedAt},
        sender.${UsersCols.fullName} AS sender_full_name,
        t.${TicketsCols.originalTicketPriceMinor},
        bp.${BookingPassengersCols.seatNumberSnapshot},
        tr.${TripsCols.busNameEn},
        tr.${TripsCols.busNameBn},
        tr.${TripsCols.departureAt},
        tr.${TripsCols.arrivalAt},
        op.${BusOperatorsCols.nameEn} AS operator_name_en,
        op.${BusOperatorsCols.nameBn} AS operator_name_bn,
        orig.${StopsCols.nameEn} AS origin_name_en,
        orig.${StopsCols.nameBn} AS origin_name_bn,
        dest.${StopsCols.nameEn} AS destination_name_en,
        dest.${StopsCols.nameBn} AS destination_name_bn,
        trs.${TicketRevenueSplitsCols.originalTicketPriceMinor} AS split_original_minor,
        trs.${TicketRevenueSplitsCols.operatorShareMinor} AS split_operator_minor,
        trs.${TicketRevenueSplitsCols.exchangerShareMinor} AS split_exchanger_minor,
        trs.${TicketRevenueSplitsCols.platformShareMinor} AS split_platform_minor,
        teh.${TicketExchangeHistoryCols.completedAt} AS history_completed_at,
        CASE
          WHEN ter.${TicketExchangeRequestsCols.status} = 'completed'
           AND new_t.${TicketsCols.ownerUserId} = ?
          THEN new_t.${TicketsCols.ticketNumber}
          ELSE NULL
        END AS replacement_ticket_number
      FROM ${DbTables.ticketExchangeRequests} ter
      INNER JOIN ${DbTables.tickets} t
        ON t.${TicketsCols.id} = ter.${TicketExchangeRequestsCols.ticketId}
      INNER JOIN ${DbTables.users} sender
        ON sender.${UsersCols.id} = ter.${TicketExchangeRequestsCols.senderUserId}
      INNER JOIN ${DbTables.ticketLegs} tl
        ON tl.${TicketLegsCols.ticketId} = t.${TicketsCols.id}
       AND tl.${TicketLegsCols.legOrder} = 1
      INNER JOIN ${DbTables.bookingLegs} bl
        ON bl.${BookingLegsCols.id} = tl.${TicketLegsCols.bookingLegId}
      INNER JOIN ${DbTables.bookingPassengers} bp
        ON bp.${BookingPassengersCols.id} = tl.${TicketLegsCols.bookingPassengerId}
      INNER JOIN ${DbTables.trips} tr
        ON tr.${TripsCols.id} = bl.${BookingLegsCols.tripId}
      INNER JOIN ${DbTables.busOperators} op
        ON op.${BusOperatorsCols.id} = tr.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = tr.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = tr.${TripsCols.destinationStopId}
      LEFT JOIN ${DbTables.ticketRevenueSplits} trs
        ON trs.${TicketRevenueSplitsCols.requestId} = ter.${TicketExchangeRequestsCols.id}
      LEFT JOIN ${DbTables.ticketExchangeHistory} teh
        ON teh.${TicketExchangeHistoryCols.requestId} = ter.${TicketExchangeRequestsCols.id}
      LEFT JOIN ${DbTables.tickets} new_t
        ON new_t.${TicketsCols.id} = teh.${TicketExchangeHistoryCols.newTicketId}
      WHERE ter.${TicketExchangeRequestsCols.receiverUserId} = ?
      ORDER BY
        CASE ter.${TicketExchangeRequestsCols.status}
          WHEN 'approved' THEN 0
          WHEN 'pending' THEN 1
          WHEN 'completed' THEN 2
          ELSE 3
        END ASC,
        ter.${TicketExchangeRequestsCols.updatedAt} DESC,
        ter.${TicketExchangeRequestsCols.createdAt} DESC
      ''',
      <Object?>[trimmedReceiverId, trimmedReceiverId],
    );

    return rows
        .map(
          (Map<String, Object?> row) =>
              TicketFlexDataMappers.mapReceiverRequestRow(
                row,
                languageCode: languageCode,
              ),
        )
        .toList(growable: false);
  }

  @override
  Future<ReceiverAcceptTicketFlexResultEntity> acceptApprovedTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    final trimmedReceiverId = authenticatedUserId.trim();
    final trimmedRequestId = requestId.trim();
    if (trimmedReceiverId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }
    if (trimmedRequestId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'request_id_required'),
      );
    }

    // Read-only pre-check so clearly ineligible, foreign, or already-completed
    // requests fail cleanly before requesting keystore encryption.
    await _loadAndValidateAcceptPreconditions(
      _database,
      receiverUserId: trimmedReceiverId,
      requestId: trimmedRequestId,
      languageCode: languageCode,
      nowUtcMs: nowUtcMs,
    );

    // Pre-generate and AEAD-encrypt the replacement QR token outside SQLite
    // transaction bounds; fail closed without mutating SQLite if keystore fails.
    final newTicketId = _uuid.v4();
    final qrResult = await _qrTokenService.generateAndEncrypt(
      ticketId: newTicketId,
    );
    final preparedQr = qrResult.fold(
      (Failure failure) => throw HandoverLocalException(failure),
      (token) => token,
    );

    return _database.transaction<ReceiverAcceptTicketFlexResultEntity>((
      Transaction txn,
    ) async {
      // Re-read and revalidate all authoritative state inside the transaction.
      final prep = await _loadAndValidateAcceptPreconditions(
        txn,
        receiverUserId: trimmedReceiverId,
        requestId: trimmedRequestId,
        languageCode: languageCode,
        nowUtcMs: nowUtcMs,
      );

      final leg1 = prep.context.leg1!;
      final splitResult = HandoverCalculator.calculateSplit(
        originalTicketPriceMinor: prep.context.originalTicketPriceMinor,
      );
      final split = splitResult.fold(
        (Failure err) => throw HandoverLocalException(err),
        (TicketFlexRevenueSplit value) => value,
      );

      final newTicketNumber = await _generateUniqueTicketNumber(
        txn: txn,
        nowUtcMs: nowUtcMs,
      );

      // Step 1: Conditionally claim request (`approved` -> `completed`).
      final updatedRequests = await txn.update(
        DbTables.ticketExchangeRequests,
        <String, Object?>{
          TicketExchangeRequestsCols.status: 'completed',
          TicketExchangeRequestsCols.updatedAt: nowUtcMs,
        },
        where:
            '${TicketExchangeRequestsCols.id} = ? AND ${TicketExchangeRequestsCols.receiverUserId} = ? AND ${TicketExchangeRequestsCols.status} = ?',
        whereArgs: <Object?>[trimmedRequestId, trimmedReceiverId, 'approved'],
      );
      if (updatedRequests != 1) {
        throw const HandoverLocalException(
          Failure(type: FailureType.conflict, code: 'ticket_flex_not_approved'),
        );
      }

      // Step 2: Revoke original active QR token(s).
      await txn.update(
        DbTables.ticketQrTokens,
        <String, Object?>{
          TicketQrTokensCols.status: 'revoked',
          TicketQrTokensCols.revokedAt: nowUtcMs,
        },
        where:
            '${TicketQrTokensCols.ticketId} = ? AND ${TicketQrTokensCols.status} = ?',
        whereArgs: <Object?>[prep.context.ticketId, 'active'],
      );

      // Step 3: Mark original ticket `revoked_exchanged` BEFORE inserting replacement
      // to satisfy `uidx_active_ticket_per_booking_passenger`.
      final revokedTickets = await txn.update(
        DbTables.tickets,
        const <String, Object?>{TicketsCols.status: 'revoked_exchanged'},
        where:
            '${TicketsCols.id} = ? AND ${TicketsCols.ownerUserId} = ? AND ${TicketsCols.status} = ?',
        whereArgs: <Object?>[prep.context.ticketId, prep.senderUserId, 'issued'],
      );
      if (revokedTickets != 1) {
        throw const HandoverLocalException(
          Failure(type: FailureType.conflict, code: 'ticket_status_conflict'),
        );
      }

      // Step 4: Mark original leg `invalidated` BEFORE inserting replacement leg
      // to satisfy `uidx_active_ticket_leg_passenger`.
      final invalidatedLegs = await txn.update(
        DbTables.ticketLegs,
        const <String, Object?>{TicketLegsCols.boardingStatus: 'invalidated'},
        where:
            '${TicketLegsCols.id} = ? AND ${TicketLegsCols.ticketId} = ? AND ${TicketLegsCols.boardingStatus} = ?',
        whereArgs: <Object?>[prep.oldTicketLegId, prep.context.ticketId, 'pending'],
      );
      if (invalidatedLegs != 1) {
        throw const HandoverLocalException(
          Failure(type: FailureType.conflict, code: 'ticket_leg_conflict'),
        );
      }

      // Step 5: Insert receiver's replacement ticket with receiver's `users` profile.
      await txn.insert(DbTables.tickets, <String, Object?>{
        TicketsCols.id: newTicketId,
        TicketsCols.ticketNumber: newTicketNumber,
        TicketsCols.bookingId: prep.bookingId,
        TicketsCols.passengerGroupIndex: prep.passengerGroupIndex,
        TicketsCols.ownerUserId: trimmedReceiverId,
        TicketsCols.holderName: prep.receiverFullName,
        TicketsCols.holderMobile: prep.receiverMobile,
        TicketsCols.holderEmail: prep.receiverEmail,
        TicketsCols.originalTicketPriceMinor:
            prep.context.originalTicketPriceMinor,
        TicketsCols.status: 'issued',
        TicketsCols.issuedAt: nowUtcMs,
      });

      // Step 6: Insert replacement ticket leg linked to immutable booking_passengers.
      await txn.insert(DbTables.ticketLegs, <String, Object?>{
        TicketLegsCols.id: _uuid.v4(),
        TicketLegsCols.ticketId: newTicketId,
        TicketLegsCols.bookingId: prep.bookingId,
        TicketLegsCols.bookingLegId: prep.bookingLegId,
        TicketLegsCols.legOrder: 1,
        TicketLegsCols.bookingPassengerId: prep.bookingPassengerId,
        TicketLegsCols.passengerGroupIndex: prep.passengerGroupIndex,
        TicketLegsCols.boardingStatus: 'pending',
        TicketLegsCols.validatedAt: null,
        TicketLegsCols.missedAt: null,
        TicketLegsCols.validatedByDemoContext: null,
      });

      // Step 7: Insert receiver's new encrypted active QR token.
      await txn.insert(DbTables.ticketQrTokens, <String, Object?>{
        TicketQrTokensCols.id: _uuid.v4(),
        TicketQrTokensCols.ticketId: newTicketId,
        TicketQrTokensCols.tokenHash: preparedQr.tokenHash,
        TicketQrTokensCols.encryptedToken: preparedQr.encryptedToken,
        TicketQrTokensCols.keyVersion: preparedQr.keyVersion,
        TicketQrTokensCols.status: 'active',
        TicketQrTokensCols.createdAt: nowUtcMs,
        TicketQrTokensCols.revokedAt: null,
      });

      if (onBeforeAcceptHistoryInsert != null) {
        await onBeforeAcceptHistoryInsert!(txn);
      }

      // Step 8: Record immutable transfer history.
      await txn.insert(DbTables.ticketExchangeHistory, <String, Object?>{
        TicketExchangeHistoryCols.id: _uuid.v4(),
        TicketExchangeHistoryCols.requestId: trimmedRequestId,
        TicketExchangeHistoryCols.oldTicketId: prep.context.ticketId,
        TicketExchangeHistoryCols.newTicketId: newTicketId,
        TicketExchangeHistoryCols.previousOwnerId: prep.senderUserId,
        TicketExchangeHistoryCols.newOwnerId: trimmedReceiverId,
        TicketExchangeHistoryCols.completedAt: nowUtcMs,
      });

      // Step 9: Persist exact integer-poisha 30/50/20 demo revenue split.
      await txn.insert(DbTables.ticketRevenueSplits, <String, Object?>{
        TicketRevenueSplitsCols.id: _uuid.v4(),
        TicketRevenueSplitsCols.requestId: trimmedRequestId,
        TicketRevenueSplitsCols.originalTicketPriceMinor:
            split.originalTicketPriceMinor,
        TicketRevenueSplitsCols.operatorShareMinor: split.operatorShareMinor,
        TicketRevenueSplitsCols.exchangerShareMinor: split.exchangerShareMinor,
        TicketRevenueSplitsCols.platformShareMinor: split.platformShareMinor,
        TicketRevenueSplitsCols.createdAt: nowUtcMs,
      });

      if (onBeforeAcceptNotification != null) {
        await onBeforeAcceptNotification!(txn);
      }

      // Step 10: Notify sender (neutral + exchanger share ONLY, zero new ticket ID)
      // and receiver (replacement ticket ready).
      final exchangerShareBdt = _formatBdtMinor(split.exchangerShareMinor);
      await _insertExchangeNotificationInTxn(
        txn,
        userId: prep.senderUserId,
        requestId: trimmedRequestId,
        titleEn: 'Ticket Flex Completed (Demo)',
        titleBn: 'টিকিট ফ্লেক্স সম্পন্ন হয়েছে (ডেমো)',
        messageEn:
            'Your Ticket Flex transfer for ${leg1.routeEn} is complete. Your previous ticket is now revoked, with a 50% demo exchanger share of $exchangerShareBdt recorded.',
        messageBn:
            '${leg1.routeBn} যাত্রার টিকিট ফ্লেক্স হস্তান্তর সম্পন্ন হয়েছে। আপনার পূর্ববর্তী টিকিটটি নিষ্ক্রিয় হয়েছে এবং ৫০% ডেমো শেয়ার ($exchangerShareBdt) সংরক্ষিত হয়েছে।',
        createdAtUtcMs: nowUtcMs,
      );
      await _insertExchangeNotificationInTxn(
        txn,
        userId: trimmedReceiverId,
        requestId: trimmedRequestId,
        titleEn: 'Replacement Ticket Issued (Ticket Flex)',
        titleBn: 'নতুন টিকিট ইস্যু হয়েছে (টিকিট ফ্লেক্স)',
        messageEn:
            'Your Ticket Flex transfer for ${leg1.routeEn} (Seat ${leg1.seatNumber}) is complete. Your replacement ticket $newTicketNumber is ready in My Tickets.',
        messageBn:
            '${leg1.routeBn} (আসন ${leg1.seatNumber}) যাত্রার টিকিট ফ্লেক্স সম্পন্ন হয়েছে। আপনার নতুন টিকিট $newTicketNumber আমার টিকিটে প্রস্তুত রয়েছে।',
        createdAtUtcMs: nowUtcMs,
      );

      return ReceiverAcceptTicketFlexResultEntity(
        requestId: trimmedRequestId,
        replacementTicketNumber: newTicketNumber,
        bookingNumber: prep.context.bookingNumber,
        operatorName: leg1.operatorName,
        busName: leg1.busName,
        originName: leg1.originName,
        destinationName: leg1.destinationName,
        seatNumber: leg1.seatNumber,
        departureAt: TicketFlexDataMappers.utcMsToLocalDateTime(
          leg1.departureAtUtcMs,
        ),
        arrivalAt: TicketFlexDataMappers.utcMsToLocalDateTime(
          leg1.arrivalAtUtcMs,
        ),
        originalTicketPriceMinor: prep.context.originalTicketPriceMinor,
        revenueSplit: split,
        completedAt: TicketFlexDataMappers.utcMsToLocalDateTime(nowUtcMs),
      );
    });
  }

  @override
  Future<ReceiverDeclineTicketFlexResultEntity> declineApprovedTicketFlexRequest({
    required String authenticatedUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    final trimmedReceiverId = authenticatedUserId.trim();
    final trimmedRequestId = requestId.trim();
    if (trimmedReceiverId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.unauthorized, code: 'auth_required'),
      );
    }
    if (trimmedRequestId.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'request_id_required'),
      );
    }

    return _database.transaction<ReceiverDeclineTicketFlexResultEntity>((
      Transaction txn,
    ) async {
      final rows = await txn.rawQuery(
        '''
        SELECT
          ter.${TicketExchangeRequestsCols.id} AS request_id,
          ter.${TicketExchangeRequestsCols.senderUserId} AS sender_user_id,
          ter.${TicketExchangeRequestsCols.status} AS request_status,
          t.${TicketsCols.ticketNumber},
          orig.${StopsCols.nameEn} AS origin_name_en,
          orig.${StopsCols.nameBn} AS origin_name_bn,
          dest.${StopsCols.nameEn} AS destination_name_en,
          dest.${StopsCols.nameBn} AS destination_name_bn
        FROM ${DbTables.ticketExchangeRequests} ter
        INNER JOIN ${DbTables.tickets} t
          ON t.${TicketsCols.id} = ter.${TicketExchangeRequestsCols.ticketId}
        INNER JOIN ${DbTables.ticketLegs} tl
          ON tl.${TicketLegsCols.ticketId} = t.${TicketsCols.id}
         AND tl.${TicketLegsCols.legOrder} = 1
        INNER JOIN ${DbTables.bookingLegs} bl
          ON bl.${BookingLegsCols.id} = tl.${TicketLegsCols.bookingLegId}
        INNER JOIN ${DbTables.trips} tr
          ON tr.${TripsCols.id} = bl.${BookingLegsCols.tripId}
        INNER JOIN ${DbTables.stops} orig
          ON orig.${StopsCols.id} = tr.${TripsCols.originStopId}
        INNER JOIN ${DbTables.stops} dest
          ON dest.${StopsCols.id} = tr.${TripsCols.destinationStopId}
        WHERE ter.${TicketExchangeRequestsCols.id} = ?
          AND ter.${TicketExchangeRequestsCols.receiverUserId} = ?
        LIMIT 1
        ''',
        <Object?>[trimmedRequestId, trimmedReceiverId],
      );

      if (rows.isEmpty) {
        throw const HandoverLocalException(
          Failure(
            type: FailureType.notFound,
            code: 'ticket_flex_request_not_found',
          ),
        );
      }

      final row = rows.first;
      final currentStatus = row['request_status']! as String;
      if (currentStatus != 'approved') {
        throw const HandoverLocalException(
          Failure(type: FailureType.conflict, code: 'ticket_flex_not_approved'),
        );
      }

      final updatedRows = await txn.update(
        DbTables.ticketExchangeRequests,
        <String, Object?>{
          TicketExchangeRequestsCols.status: 'declined',
          TicketExchangeRequestsCols.updatedAt: nowUtcMs,
        },
        where:
            '${TicketExchangeRequestsCols.id} = ? AND ${TicketExchangeRequestsCols.receiverUserId} = ? AND ${TicketExchangeRequestsCols.status} = ?',
        whereArgs: <Object?>[trimmedRequestId, trimmedReceiverId, 'approved'],
      );
      if (updatedRows != 1) {
        throw const HandoverLocalException(
          Failure(type: FailureType.conflict, code: 'ticket_flex_not_approved'),
        );
      }

      if (onBeforeDeclineNotification != null) {
        await onBeforeDeclineNotification!(txn);
      }

      final senderUserId = row['sender_user_id']! as String;
      final ticketNumber = row[TicketsCols.ticketNumber]! as String;
      final routeEn =
          '${row['origin_name_en']! as String} → ${row['destination_name_en']! as String}';
      final routeBn =
          '${row['origin_name_bn']! as String} → ${row['destination_name_bn']! as String}';

      await _insertExchangeNotificationInTxn(
        txn,
        userId: senderUserId,
        requestId: trimmedRequestId,
        titleEn: 'Ticket Flex Request Declined',
        titleBn: 'টিকিট ফ্লেক্স অনুরোধ অসম্মত হয়েছে',
        messageEn:
            'The receiver declined your Ticket Flex request for ticket $ticketNumber ($routeEn). Your original ticket remains active.',
        messageBn:
            'প্রাপক আপনার টিকিট $ticketNumber ($routeBn)-এর টিকিট ফ্লেক্স অনুরোধে অসম্মতি জানিয়েছেন। আপনার মূল টিকিটটি সক্রিয় রয়েছে।',
        createdAtUtcMs: nowUtcMs,
      );

      return ReceiverDeclineTicketFlexResultEntity(
        requestId: trimmedRequestId,
        status: TicketFlexStatus.declined,
        updatedAt: TicketFlexDataMappers.utcMsToLocalDateTime(nowUtcMs),
      );
    });
  }

  Future<_AcceptPreconditions> _loadAndValidateAcceptPreconditions(
    DatabaseExecutor executor, {
    required String receiverUserId,
    required String requestId,
    required String languageCode,
    required int nowUtcMs,
  }) async {
    final reqRows = await executor.query(
      DbTables.ticketExchangeRequests,
      columns: const <String>[
        TicketExchangeRequestsCols.id,
        TicketExchangeRequestsCols.ticketId,
        TicketExchangeRequestsCols.senderUserId,
        TicketExchangeRequestsCols.receiverUserId,
        TicketExchangeRequestsCols.status,
      ],
      where:
          '${TicketExchangeRequestsCols.id} = ? AND ${TicketExchangeRequestsCols.receiverUserId} = ?',
      whereArgs: <Object?>[requestId, receiverUserId],
      limit: 1,
    );
    if (reqRows.isEmpty) {
      throw const HandoverLocalException(
        Failure(
          type: FailureType.notFound,
          code: 'ticket_flex_request_not_found',
        ),
      );
    }

    final reqRow = reqRows.first;
    final reqStatus = reqRow[TicketExchangeRequestsCols.status]! as String;
    if (reqStatus != 'approved') {
      throw const HandoverLocalException(
        Failure(type: FailureType.conflict, code: 'ticket_flex_not_approved'),
      );
    }

    final oldTicketId = reqRow[TicketExchangeRequestsCols.ticketId]! as String;
    final senderUserId =
        reqRow[TicketExchangeRequestsCols.senderUserId]! as String;
    if (senderUserId == receiverUserId) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'cannot_transfer_to_self'),
      );
    }

    final context = await _loadEligibilityContextByTicketId(
      executor,
      ticketId: oldTicketId,
      languageCode: languageCode,
      excludeRequestIdForActiveCheck: requestId,
    );
    if (context == null) {
      throw const HandoverLocalException(
        Failure(type: FailureType.notFound, code: 'ticket_not_found'),
      );
    }

    final evaluation = TicketFlexEligibilityValidator.evaluate(
      TicketFlexEligibilityInput(
        actingUserId: senderUserId,
        ticketOwnerUserId: context.ticketOwnerUserId,
        bookingUserId: context.bookingUserId,
        bookingType: context.bookingType,
        bookingStatus: context.bookingStatus,
        ticketStatus: context.ticketStatus,
        hasExistingCancellation: context.hasCancellationRow,
        isTransferredReplacementTicket: context.isTransferredReplacement,
        hasActiveFlexRequest: context.activeRequestStatus != null,
        legCount: context.legs.length,
        leg1Order: context.leg1?.legOrder,
        leg1BoardingStatus: context.leg1?.boardingStatus,
        operatorAllowsExchange: context.leg1?.operatorAllowsExchange ?? false,
        exchangeCutoffMinutes: context.leg1?.exchangeCutoffMinutes ?? -1,
        leg1DepartureAtUtcMs: context.leg1?.departureAtUtcMs ?? 0,
        nowUtcMs: nowUtcMs,
      ),
    );
    if (!evaluation.isEligible) {
      throw HandoverLocalException(
        _mapIneligibilityFailure(evaluation.ineligibilityReason),
      );
    }

    final legMetaRows = await executor.query(
      DbTables.ticketLegs,
      columns: const <String>[
        TicketLegsCols.id,
        TicketLegsCols.bookingId,
        TicketLegsCols.bookingLegId,
        TicketLegsCols.bookingPassengerId,
        TicketLegsCols.passengerGroupIndex,
      ],
      where:
          '${TicketLegsCols.ticketId} = ? AND ${TicketLegsCols.legOrder} = ?',
      whereArgs: <Object?>[oldTicketId, 1],
      limit: 1,
    );
    if (legMetaRows.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.notEligible, code: 'invalid_journey_legs'),
      );
    }
    final legMeta = legMetaRows.first;

    final userRows = await executor.query(
      DbTables.users,
      columns: const <String>[UsersCols.fullName, UsersCols.mobile, UsersCols.email],
      where: '${UsersCols.id} = ?',
      whereArgs: <Object?>[receiverUserId],
      limit: 1,
    );
    if (userRows.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.notFound, code: 'receiver_not_found'),
      );
    }
    final userRow = userRows.first;
    final receiverEmail = (userRow[UsersCols.email] as String?)?.trim();

    return _AcceptPreconditions(
      senderUserId: senderUserId,
      context: context,
      oldTicketLegId: legMeta[TicketLegsCols.id]! as String,
      bookingId: legMeta[TicketLegsCols.bookingId]! as String,
      bookingLegId: legMeta[TicketLegsCols.bookingLegId]! as String,
      bookingPassengerId: legMeta[TicketLegsCols.bookingPassengerId]! as String,
      passengerGroupIndex: legMeta[TicketLegsCols.passengerGroupIndex]! as int,
      receiverFullName: userRow[UsersCols.fullName]! as String,
      receiverMobile: userRow[UsersCols.mobile]! as String,
      receiverEmail:
          (receiverEmail != null && receiverEmail.isNotEmpty)
          ? receiverEmail
          : null,
    );
  }

  Future<String> _generateUniqueTicketNumber({
    required Transaction txn,
    required int nowUtcMs,
  }) async {
    for (var attempt = 0; attempt < 10; attempt++) {
      final candidate =
          ticketNumberGeneratorForTesting?.call(nowUtcMs, attempt) ??
          _formatGeneratedTicketNumber(nowUtcMs: nowUtcMs, attempt: attempt);
      final hit = await txn.query(
        DbTables.tickets,
        columns: const <String>[TicketsCols.id],
        where: '${TicketsCols.ticketNumber} = ?',
        whereArgs: <Object?>[candidate],
        limit: 1,
      );
      if (hit.isEmpty) {
        return candidate;
      }
    }

    return 'TKT-${_uuid.v4().substring(0, 8).toUpperCase()}';
  }

  static String _formatGeneratedTicketNumber({
    required int nowUtcMs,
    required int attempt,
  }) {
    final dt = DateTime.fromMillisecondsSinceEpoch(nowUtcMs, isUtc: true);
    final yyyy = dt.year.toString().padLeft(4, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final random = math.Random.secure().nextInt(0xFFFFFF);
    final suffix = ((random + attempt * 17) & 0xFFFFFF)
        .toRadixString(36)
        .toUpperCase()
        .padLeft(5, '0')
        .substring(0, 5);
    return 'TKT-$yyyy$mm$dd-$suffix';
  }

  static String _formatBdtMinor(int amountMinor) {
    final whole = amountMinor ~/ 100;
    final poisha = amountMinor % 100;
    if (poisha == 0) {
      return '৳$whole';
    }
    return '৳$whole.${poisha.toString().padLeft(2, '0')}';
  }

  static const String _senderRequestSelectBase =
      '''
      SELECT
        ter.${TicketExchangeRequestsCols.id} AS request_id,
        ter.${TicketExchangeRequestsCols.receiverNameSnapshot},
        ter.${TicketExchangeRequestsCols.receiverMobileSnapshot},
        ter.${TicketExchangeRequestsCols.optionalMessage},
        ter.${TicketExchangeRequestsCols.status},
        ter.${TicketExchangeRequestsCols.createdAt},
        ter.${TicketExchangeRequestsCols.updatedAt},
        t.${TicketsCols.ticketNumber},
        t.${TicketsCols.originalTicketPriceMinor},
        b.${BookingsCols.bookingNumber},
        bp.${BookingPassengersCols.seatNumberSnapshot},
        tr.${TripsCols.busNameEn},
        tr.${TripsCols.busNameBn},
        tr.${TripsCols.departureAt},
        tr.${TripsCols.arrivalAt},
        op.${BusOperatorsCols.nameEn} AS operator_name_en,
        op.${BusOperatorsCols.nameBn} AS operator_name_bn,
        orig.${StopsCols.nameEn} AS origin_name_en,
        orig.${StopsCols.nameBn} AS origin_name_bn,
        dest.${StopsCols.nameEn} AS destination_name_en,
        dest.${StopsCols.nameBn} AS destination_name_bn,
        trs.${TicketRevenueSplitsCols.originalTicketPriceMinor} AS split_original_minor,
        trs.${TicketRevenueSplitsCols.operatorShareMinor} AS split_operator_minor,
        trs.${TicketRevenueSplitsCols.exchangerShareMinor} AS split_exchanger_minor,
        trs.${TicketRevenueSplitsCols.platformShareMinor} AS split_platform_minor,
        teh.${TicketExchangeHistoryCols.completedAt} AS history_completed_at
      FROM ${DbTables.ticketExchangeRequests} ter
      INNER JOIN ${DbTables.tickets} t
        ON t.${TicketsCols.id} = ter.${TicketExchangeRequestsCols.ticketId}
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      INNER JOIN ${DbTables.ticketLegs} tl
        ON tl.${TicketLegsCols.ticketId} = t.${TicketsCols.id}
       AND tl.${TicketLegsCols.legOrder} = 1
      INNER JOIN ${DbTables.bookingLegs} bl
        ON bl.${BookingLegsCols.id} = tl.${TicketLegsCols.bookingLegId}
      INNER JOIN ${DbTables.bookingPassengers} bp
        ON bp.${BookingPassengersCols.id} = tl.${TicketLegsCols.bookingPassengerId}
      INNER JOIN ${DbTables.trips} tr
        ON tr.${TripsCols.id} = bl.${BookingLegsCols.tripId}
      INNER JOIN ${DbTables.busOperators} op
        ON op.${BusOperatorsCols.id} = tr.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = tr.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = tr.${TripsCols.destinationStopId}
      LEFT JOIN ${DbTables.ticketRevenueSplits} trs
        ON trs.${TicketRevenueSplitsCols.requestId} = ter.${TicketExchangeRequestsCols.id}
      LEFT JOIN ${DbTables.ticketExchangeHistory} teh
        ON teh.${TicketExchangeHistoryCols.requestId} = ter.${TicketExchangeRequestsCols.id}
      ''';

  Future<SenderTicketFlexRequestEntity> _loadSingleSenderRequestInTxn(
    Transaction txn, {
    required String senderUserId,
    required String requestId,
    required String languageCode,
  }) async {
    final rows = await txn.rawQuery(
      '''
      $_senderRequestSelectBase
      WHERE ter.${TicketExchangeRequestsCols.id} = ?
        AND ter.${TicketExchangeRequestsCols.senderUserId} = ?
      LIMIT 1
      ''',
      <Object?>[requestId, senderUserId],
    );
    if (rows.isEmpty) {
      throw const HandoverLocalException(
        Failure(
          type: FailureType.notFound,
          code: 'ticket_flex_request_not_found',
        ),
      );
    }
    return TicketFlexDataMappers.mapSenderRequestRow(
      rows.first,
      languageCode: languageCode,
    );
  }

  Future<_TicketFlexEligibilityContext> _loadEligibilityContext(
    DatabaseExecutor executor, {
    required String authenticatedUserId,
    required String ticketNumber,
    required String languageCode,
  }) async {
    final trimmedTicketNumber = ticketNumber.trim();
    if (trimmedTicketNumber.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'ticket_number_required'),
      );
    }

    final rows = await executor.rawQuery(
      '''
      SELECT ${TicketsCols.id}
      FROM ${DbTables.tickets}
      WHERE ${TicketsCols.ticketNumber} = ?
        AND ${TicketsCols.ownerUserId} = ?
      LIMIT 1
      ''',
      <Object?>[trimmedTicketNumber, authenticatedUserId],
    );
    if (rows.isEmpty) {
      throw const HandoverLocalException(
        Failure(type: FailureType.notFound, code: 'ticket_not_found'),
      );
    }

    final ticketId = rows.first[TicketsCols.id]! as String;
    final context = await _loadEligibilityContextByTicketId(
      executor,
      ticketId: ticketId,
      languageCode: languageCode,
    );
    if (context == null) {
      throw const HandoverLocalException(
        Failure(type: FailureType.notFound, code: 'ticket_not_found'),
      );
    }
    return context;
  }

  Future<_TicketFlexEligibilityContext?> _loadEligibilityContextByTicketId(
    DatabaseExecutor executor, {
    required String ticketId,
    required String languageCode,
    String? excludeRequestIdForActiveCheck,
  }) async {
    final excludeClause = excludeRequestIdForActiveCheck != null
        ? 'AND ter.${TicketExchangeRequestsCols.id} != ?'
        : '';
    final queryArgs = <Object?>[
      ?excludeRequestIdForActiveCheck,
      ticketId,
    ];

    final rows = await executor.rawQuery(
      '''
      SELECT
        t.${TicketsCols.id} AS ticket_id,
        t.${TicketsCols.bookingId} AS booking_id,
        t.${TicketsCols.ticketNumber},
        t.${TicketsCols.ownerUserId} AS ticket_owner_user_id,
        t.${TicketsCols.status} AS ticket_status,
        t.${TicketsCols.originalTicketPriceMinor},
        b.${BookingsCols.bookingNumber},
        b.${BookingsCols.userId} AS booking_user_id,
        b.${BookingsCols.bookingType},
        b.${BookingsCols.bookingStatus},
        EXISTS (
          SELECT 1
          FROM ${DbTables.ticketCancellations} tc
          WHERE tc.${TicketCancellationsCols.ticketId} = t.${TicketsCols.id}
        ) AS has_cancellation_row,
        EXISTS (
          SELECT 1
          FROM ${DbTables.ticketExchangeHistory} teh
          WHERE teh.${TicketExchangeHistoryCols.newTicketId} = t.${TicketsCols.id}
        ) AS is_transferred_replacement,
        (
          SELECT ter.${TicketExchangeRequestsCols.status}
          FROM ${DbTables.ticketExchangeRequests} ter
          WHERE ter.${TicketExchangeRequestsCols.ticketId} = t.${TicketsCols.id}
            AND ter.${TicketExchangeRequestsCols.status} IN ('pending', 'approved')
            $excludeClause
          ORDER BY ter.${TicketExchangeRequestsCols.updatedAt} DESC
          LIMIT 1
        ) AS active_request_status
      FROM ${DbTables.tickets} t
      INNER JOIN ${DbTables.bookings} b
        ON b.${BookingsCols.id} = t.${TicketsCols.bookingId}
      WHERE t.${TicketsCols.id} = ?
      LIMIT 1
      ''',
      queryArgs,
    );

    if (rows.isEmpty) {
      return null;
    }

    final row = rows.first;
    final legRows = await executor.rawQuery(
      '''
      SELECT
        tl.${TicketLegsCols.legOrder},
        tl.${TicketLegsCols.boardingStatus},
        bp.${BookingPassengersCols.seatNumberSnapshot},
        tr.${TripsCols.busNameEn},
        tr.${TripsCols.busNameBn},
        tr.${TripsCols.departureAt},
        tr.${TripsCols.arrivalAt},
        op.${BusOperatorsCols.nameEn} AS operator_name_en,
        op.${BusOperatorsCols.nameBn} AS operator_name_bn,
        op.${BusOperatorsCols.allowsExchange},
        op.${BusOperatorsCols.exchangeCutoffMinutes},
        orig.${StopsCols.nameEn} AS origin_name_en,
        orig.${StopsCols.nameBn} AS origin_name_bn,
        dest.${StopsCols.nameEn} AS destination_name_en,
        dest.${StopsCols.nameBn} AS destination_name_bn
      FROM ${DbTables.ticketLegs} tl
      INNER JOIN ${DbTables.bookingLegs} bl
        ON bl.${BookingLegsCols.id} = tl.${TicketLegsCols.bookingLegId}
      INNER JOIN ${DbTables.bookingPassengers} bp
        ON bp.${BookingPassengersCols.id} = tl.${TicketLegsCols.bookingPassengerId}
      INNER JOIN ${DbTables.trips} tr
        ON tr.${TripsCols.id} = bl.${BookingLegsCols.tripId}
      INNER JOIN ${DbTables.busOperators} op
        ON op.${BusOperatorsCols.id} = tr.${TripsCols.operatorId}
      INNER JOIN ${DbTables.stops} orig
        ON orig.${StopsCols.id} = tr.${TripsCols.originStopId}
      INNER JOIN ${DbTables.stops} dest
        ON dest.${StopsCols.id} = tr.${TripsCols.destinationStopId}
      WHERE tl.${TicketLegsCols.ticketId} = ?
      ORDER BY tl.${TicketLegsCols.legOrder} ASC
      ''',
      <Object?>[ticketId],
    );

    final legs = legRows
        .map(
          (Map<String, Object?> legRow) => _FlexLegRow(
            legOrder: legRow[TicketLegsCols.legOrder]! as int,
            boardingStatus: TicketFlexDataMappers.parseLegBoardingStatus(
              legRow[TicketLegsCols.boardingStatus]! as String,
            ),
            seatNumber: legRow[BookingPassengersCols.seatNumberSnapshot]! as String,
            operatorName: TicketFlexDataMappers.pickLocalized(
              legRow,
              enCol: 'operator_name_en',
              bnCol: 'operator_name_bn',
              languageCode: languageCode,
            ),
            busName: TicketFlexDataMappers.pickLocalized(
              legRow,
              enCol: TripsCols.busNameEn,
              bnCol: TripsCols.busNameBn,
              languageCode: languageCode,
            ),
            originName: TicketFlexDataMappers.pickLocalized(
              legRow,
              enCol: 'origin_name_en',
              bnCol: 'origin_name_bn',
              languageCode: languageCode,
            ),
            destinationName: TicketFlexDataMappers.pickLocalized(
              legRow,
              enCol: 'destination_name_en',
              bnCol: 'destination_name_bn',
              languageCode: languageCode,
            ),
            routeEn:
                '${legRow['origin_name_en']! as String} → ${legRow['destination_name_en']! as String}',
            routeBn:
                '${legRow['origin_name_bn']! as String} → ${legRow['destination_name_bn']! as String}',
            operatorAllowsExchange:
                (legRow[BusOperatorsCols.allowsExchange] as int? ?? 0) == 1,
            exchangeCutoffMinutes:
                legRow[BusOperatorsCols.exchangeCutoffMinutes]! as int,
            departureAtUtcMs: legRow[TripsCols.departureAt]! as int,
            arrivalAtUtcMs: legRow[TripsCols.arrivalAt]! as int,
          ),
        )
        .toList(growable: false);

    _FlexLegRow? leg1;
    for (final leg in legs) {
      if (leg.legOrder == 1) {
        leg1 = leg;
        break;
      }
    }

    final rawActiveStatus = row['active_request_status'] as String?;

    return _TicketFlexEligibilityContext(
      ticketId: ticketId,
      ticketNumber: row[TicketsCols.ticketNumber]! as String,
      bookingNumber: row[BookingsCols.bookingNumber]! as String,
      ticketOwnerUserId: row['ticket_owner_user_id'] as String?,
      bookingUserId: row['booking_user_id'] as String?,
      bookingType: TicketFlexDataMappers.parseBookingType(
        row[BookingsCols.bookingType]! as String,
      ),
      bookingStatus: TicketFlexDataMappers.parseBookingStatus(
        row[BookingsCols.bookingStatus]! as String,
      ),
      ticketStatus: TicketFlexDataMappers.parseTicketStatus(
        row['ticket_status']! as String,
      ),
      originalTicketPriceMinor: row[TicketsCols.originalTicketPriceMinor]! as int,
      hasCancellationRow: (row['has_cancellation_row'] as int? ?? 0) == 1,
      isTransferredReplacement:
          (row['is_transferred_replacement'] as int? ?? 0) == 1,
      activeRequestStatus: rawActiveStatus == null
          ? null
          : TicketFlexDataMappers.parseTicketFlexStatus(rawActiveStatus),
      legs: legs,
      leg1: leg1,
    );
  }

  static String? _normalizeOptionalMessage(String? message) {
    if (message == null) {
      return null;
    }
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    if (trimmed.length > _maxOptionalMessageLength) {
      throw const HandoverLocalException(
        Failure(type: FailureType.validation, code: 'flex_message_too_long'),
      );
    }
    return trimmed;
  }

  static Failure _mapIneligibilityFailure(
    TicketFlexIneligibilityReason? reason,
  ) {
    return switch (reason) {
      TicketFlexIneligibilityReason.unauthenticatedOwner => const Failure(
        type: FailureType.unauthorized,
        code: 'auth_required',
      ),
      TicketFlexIneligibilityReason.guestBookingNotAllowed => const Failure(
        type: FailureType.notEligible,
        code: 'guest_booking_not_allowed',
      ),
      TicketFlexIneligibilityReason.connectingJourneyExcluded => const Failure(
        type: FailureType.notEligible,
        code: 'connecting_journey_not_flexable',
      ),
      TicketFlexIneligibilityReason.ticketAlreadyCancelled => const Failure(
        type: FailureType.conflict,
        code: 'ticket_already_cancelled',
      ),
      TicketFlexIneligibilityReason.transferredReplacementTicket =>
        const Failure(
          type: FailureType.notEligible,
          code: 'transferred_ticket_not_flexable',
        ),
      TicketFlexIneligibilityReason.activeRequestAlreadyExists => const Failure(
        type: FailureType.conflict,
        code: 'active_ticket_flex_exists',
      ),
      TicketFlexIneligibilityReason.bookingNotActive => const Failure(
        type: FailureType.notEligible,
        code: 'booking_not_active',
      ),
      TicketFlexIneligibilityReason.ticketNotIssued => const Failure(
        type: FailureType.notEligible,
        code: 'ticket_not_issued',
      ),
      TicketFlexIneligibilityReason.invalidLegs => const Failure(
        type: FailureType.notEligible,
        code: 'invalid_journey_legs',
      ),
      TicketFlexIneligibilityReason.operatorExchangeDisabled => const Failure(
        type: FailureType.notEligible,
        code: 'operator_flex_disabled',
      ),
      TicketFlexIneligibilityReason.invalidCutoffPolicy => const Failure(
        type: FailureType.validation,
        code: 'invalid_cutoff_policy',
      ),
      TicketFlexIneligibilityReason.cutoffPassed || null => const Failure(
        type: FailureType.notEligible,
        code: 'ticket_flex_cutoff_passed',
      ),
    };
  }

  Future<void> _insertExchangeNotificationInTxn(
    Transaction txn, {
    required String userId,
    required String requestId,
    required String titleEn,
    required String titleBn,
    required String messageEn,
    required String messageBn,
    required int createdAtUtcMs,
  }) async {
    await txn.insert(DbTables.notifications, <String, Object?>{
      NotificationsCols.id: _uuid.v4(),
      NotificationsCols.userId: userId,
      NotificationsCols.titleEn: titleEn,
      NotificationsCols.titleBn: titleBn,
      NotificationsCols.messageEn: messageEn,
      NotificationsCols.messageBn: messageBn,
      NotificationsCols.category: 'exchange',
      NotificationsCols.isRead: 0,
      NotificationsCols.relatedRecordType: 'ticket_exchange_request',
      NotificationsCols.relatedRecordId: requestId,
      NotificationsCols.createdAt: createdAtUtcMs,
    });
  }
}

class _TicketFlexEligibilityContext {
  const _TicketFlexEligibilityContext({
    required this.ticketId,
    required this.ticketNumber,
    required this.bookingNumber,
    required this.ticketOwnerUserId,
    required this.bookingUserId,
    required this.bookingType,
    required this.bookingStatus,
    required this.ticketStatus,
    required this.originalTicketPriceMinor,
    required this.hasCancellationRow,
    required this.isTransferredReplacement,
    required this.activeRequestStatus,
    required this.legs,
    required this.leg1,
  });

  final String ticketId;
  final String ticketNumber;
  final String bookingNumber;
  final String? ticketOwnerUserId;
  final String? bookingUserId;
  final BookingType bookingType;
  final BookingStatus bookingStatus;
  final TicketStatus ticketStatus;
  final int originalTicketPriceMinor;
  final bool hasCancellationRow;
  final bool isTransferredReplacement;
  final TicketFlexStatus? activeRequestStatus;
  final List<_FlexLegRow> legs;
  final _FlexLegRow? leg1;
}

class _FlexLegRow {
  const _FlexLegRow({
    required this.legOrder,
    required this.boardingStatus,
    required this.seatNumber,
    required this.operatorName,
    required this.busName,
    required this.originName,
    required this.destinationName,
    required this.routeEn,
    required this.routeBn,
    required this.operatorAllowsExchange,
    required this.exchangeCutoffMinutes,
    required this.departureAtUtcMs,
    required this.arrivalAtUtcMs,
  });

  final int legOrder;
  final TicketLegBoardingStatus boardingStatus;
  final String seatNumber;
  final String operatorName;
  final String busName;
  final String originName;
  final String destinationName;
  final String routeEn;
  final String routeBn;
  final bool operatorAllowsExchange;
  final int exchangeCutoffMinutes;
  final int departureAtUtcMs;
  final int arrivalAtUtcMs;
}

class _AcceptPreconditions {
  const _AcceptPreconditions({
    required this.senderUserId,
    required this.context,
    required this.oldTicketLegId,
    required this.bookingId,
    required this.bookingLegId,
    required this.bookingPassengerId,
    required this.passengerGroupIndex,
    required this.receiverFullName,
    required this.receiverMobile,
    required this.receiverEmail,
  });

  final String senderUserId;
  final _TicketFlexEligibilityContext context;
  final String oldTicketLegId;
  final String bookingId;
  final String bookingLegId;
  final String bookingPassengerId;
  final int passengerGroupIndex;
  final String receiverFullName;
  final String receiverMobile;
  final String? receiverEmail;
}
