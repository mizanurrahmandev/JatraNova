import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/domain/services/ticket_flex_eligibility_validator.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

/// Hand-written SQLite row mapping and domain conversion helpers for
/// Ticket Flex (`features/handover`).
abstract final class TicketFlexDataMappers {
  static String pickLocalized(
    Map<String, Object?> row, {
    required String enCol,
    required String bnCol,
    required String languageCode,
  }) {
    final isBangla = languageCode == 'bn';
    final bn = (row[bnCol] as String?)?.trim();
    final en = (row[enCol] as String?)?.trim() ?? '';
    return (isBangla && bn != null && bn.isNotEmpty) ? bn : en;
  }

  static TicketStatus parseTicketStatus(String raw) {
    return switch (raw) {
      'issued' => TicketStatus.issued,
      'used' => TicketStatus.used,
      'partially_used' => TicketStatus.partiallyUsed,
      'expired' => TicketStatus.expired,
      'revoked_exchanged' => TicketStatus.revokedExchanged,
      'cancelled' => TicketStatus.cancelled,
      'invalidated' => TicketStatus.invalidated,
      _ => throw FormatException('Unknown ticket status: $raw'),
    };
  }

  static BookingType parseBookingType(String raw) {
    return switch (raw) {
      'direct' => BookingType.direct,
      'connecting' => BookingType.connecting,
      _ => throw FormatException('Unknown booking type: $raw'),
    };
  }

  static BookingStatus parseBookingStatus(String raw) {
    return switch (raw) {
      'pending_payment' => BookingStatus.pendingPayment,
      'payment_failed' => BookingStatus.paymentFailed,
      'payment_cancelled' => BookingStatus.paymentCancelled,
      'confirmed' => BookingStatus.confirmed,
      'cancelled' => BookingStatus.cancelled,
      'partially_cancelled' => BookingStatus.partiallyCancelled,
      _ => throw FormatException('Unknown booking status: $raw'),
    };
  }

  static TicketLegBoardingStatus parseLegBoardingStatus(String raw) {
    return switch (raw) {
      'pending' => TicketLegBoardingStatus.pending,
      'boarded' => TicketLegBoardingStatus.boarded,
      'missed' => TicketLegBoardingStatus.missed,
      'cancelled' => TicketLegBoardingStatus.cancelled,
      'invalidated' => TicketLegBoardingStatus.invalidated,
      _ => throw FormatException('Unknown ticket leg boarding status: $raw'),
    };
  }

  static TicketFlexStatus parseTicketFlexStatus(String? raw) {
    return switch (raw) {
      null || '' => TicketFlexStatus.none,
      'pending' => TicketFlexStatus.pending,
      'approved' => TicketFlexStatus.approved,
      'rejected' => TicketFlexStatus.rejected,
      'cancelled' => TicketFlexStatus.cancelled,
      'declined' => TicketFlexStatus.declined,
      'completed' => TicketFlexStatus.completed,
      _ => throw FormatException('Unknown ticket flex status: $raw'),
    };
  }

  static DateTime utcMsToLocalDateTime(int utcMs) =>
      DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true).toLocal();

  /// Maps one sender-side request query row to a neutral privacy-safe
  /// [SenderTicketFlexRequestEntity] (`D7A`).
  static SenderTicketFlexRequestEntity mapSenderRequestRow(
    Map<String, Object?> row, {
    required String languageCode,
  }) {
    final status = parseTicketFlexStatus(
      row[TicketExchangeRequestsCols.status]! as String,
    );
    final originalPriceMinor =
        row[TicketsCols.originalTicketPriceMinor]! as int;

    TicketFlexRevenueSplit? completedSplit;
    DateTime? completedAt;
    if (status == TicketFlexStatus.completed) {
      final splitOrig = row['split_original_minor'] as int?;
      final splitOp = row['split_operator_minor'] as int?;
      final splitEx = row['split_exchanger_minor'] as int?;
      final splitPlat = row['split_platform_minor'] as int?;
      if (splitOrig != null &&
          splitOp != null &&
          splitEx != null &&
          splitPlat != null) {
        completedSplit = TicketFlexRevenueSplit(
          originalTicketPriceMinor: splitOrig,
          operatorShareMinor: splitOp,
          exchangerShareMinor: splitEx,
          platformShareMinor: splitPlat,
        );
      }
      final historyCompletedAt = row['history_completed_at'] as int?;
      if (historyCompletedAt != null) {
        completedAt = utcMsToLocalDateTime(historyCompletedAt);
      }
    }

    final rawOptionalMsg =
        row[TicketExchangeRequestsCols.optionalMessage] as String?;
    final trimmedOptionalMsg = rawOptionalMsg?.trim();

    return SenderTicketFlexRequestEntity(
      requestId: row['request_id']! as String,
      originalTicketNumber: row[TicketsCols.ticketNumber]! as String,
      bookingNumber: row[BookingsCols.bookingNumber]! as String,
      receiverNameSnapshot:
          row[TicketExchangeRequestsCols.receiverNameSnapshot]! as String,
      receiverMobileSnapshot:
          row[TicketExchangeRequestsCols.receiverMobileSnapshot]! as String,
      optionalMessage:
          (trimmedOptionalMsg != null && trimmedOptionalMsg.isNotEmpty)
          ? trimmedOptionalMsg
          : null,
      status: status,
      createdAt: utcMsToLocalDateTime(
        row[TicketExchangeRequestsCols.createdAt]! as int,
      ),
      updatedAt: utcMsToLocalDateTime(
        row[TicketExchangeRequestsCols.updatedAt]! as int,
      ),
      operatorName: pickLocalized(
        row,
        enCol: 'operator_name_en',
        bnCol: 'operator_name_bn',
        languageCode: languageCode,
      ),
      busName: pickLocalized(
        row,
        enCol: TripsCols.busNameEn,
        bnCol: TripsCols.busNameBn,
        languageCode: languageCode,
      ),
      originName: pickLocalized(
        row,
        enCol: 'origin_name_en',
        bnCol: 'origin_name_bn',
        languageCode: languageCode,
      ),
      destinationName: pickLocalized(
        row,
        enCol: 'destination_name_en',
        bnCol: 'destination_name_bn',
        languageCode: languageCode,
      ),
      seatNumber: row[BookingPassengersCols.seatNumberSnapshot]! as String,
      departureAt: utcMsToLocalDateTime(row[TripsCols.departureAt]! as int),
      originalTicketPriceMinor: originalPriceMinor,
      completedSplit: completedSplit,
      completedAt: completedAt,
    );
  }

  /// Maps one pending request query row to a safe [DemoOperatorFlexRequestEntity].
  static DemoOperatorFlexRequestEntity mapDemoOperatorPendingRow(
    Map<String, Object?> row, {
    required String languageCode,
  }) {
    final departureAtUtcMs = row[TripsCols.departureAt]! as int;
    final cutoffMinutes = row[BusOperatorsCols.exchangeCutoffMinutes]! as int;
    final cutoffDeadlineUtcMs =
        TicketFlexEligibilityValidator.computeCutoffDeadlineUtcMs(
          departureAtUtcMs: departureAtUtcMs,
          exchangeCutoffMinutes: cutoffMinutes,
        ) ??
        departureAtUtcMs;

    final rawOptionalMsg =
        row[TicketExchangeRequestsCols.optionalMessage] as String?;
    final trimmedOptionalMsg = rawOptionalMsg?.trim();

    return DemoOperatorFlexRequestEntity(
      requestId: row['request_id']! as String,
      originalTicketNumber: row[TicketsCols.ticketNumber]! as String,
      senderDisplayName: row['sender_full_name']! as String,
      receiverNameSnapshot:
          row[TicketExchangeRequestsCols.receiverNameSnapshot]! as String,
      receiverMobileSnapshot:
          row[TicketExchangeRequestsCols.receiverMobileSnapshot]! as String,
      optionalMessage:
          (trimmedOptionalMsg != null && trimmedOptionalMsg.isNotEmpty)
          ? trimmedOptionalMsg
          : null,
      operatorName: pickLocalized(
        row,
        enCol: 'operator_name_en',
        bnCol: 'operator_name_bn',
        languageCode: languageCode,
      ),
      busName: pickLocalized(
        row,
        enCol: TripsCols.busNameEn,
        bnCol: TripsCols.busNameBn,
        languageCode: languageCode,
      ),
      originName: pickLocalized(
        row,
        enCol: 'origin_name_en',
        bnCol: 'origin_name_bn',
        languageCode: languageCode,
      ),
      destinationName: pickLocalized(
        row,
        enCol: 'destination_name_en',
        bnCol: 'destination_name_bn',
        languageCode: languageCode,
      ),
      seatNumber: row[BookingPassengersCols.seatNumberSnapshot]! as String,
      departureAt: utcMsToLocalDateTime(departureAtUtcMs),
      cutoffDeadlineAt: utcMsToLocalDateTime(cutoffDeadlineUtcMs),
      originalTicketPriceMinor:
          row[TicketsCols.originalTicketPriceMinor]! as int,
      status: parseTicketFlexStatus(
        row[TicketExchangeRequestsCols.status]! as String,
      ),
      createdAt: utcMsToLocalDateTime(
        row[TicketExchangeRequestsCols.createdAt]! as int,
      ),
      updatedAt: utcMsToLocalDateTime(
        row[TicketExchangeRequestsCols.updatedAt]! as int,
      ),
    );
  }

  /// Maps one receiver-side request query row to a role-safe
  /// [ReceiverTicketFlexRequestEntity] (`D6`, `D7B`).
  static ReceiverTicketFlexRequestEntity mapReceiverRequestRow(
    Map<String, Object?> row, {
    required String languageCode,
  }) {
    final status = parseTicketFlexStatus(
      row[TicketExchangeRequestsCols.status]! as String,
    );
    final originalPriceMinor =
        row[TicketsCols.originalTicketPriceMinor]! as int;

    final TicketFlexRevenueSplit splitPreview;
    final splitOrig = row['split_original_minor'] as int?;
    final splitOp = row['split_operator_minor'] as int?;
    final splitEx = row['split_exchanger_minor'] as int?;
    final splitPlat = row['split_platform_minor'] as int?;
    if (splitOrig != null &&
        splitOp != null &&
        splitEx != null &&
        splitPlat != null) {
      splitPreview = TicketFlexRevenueSplit(
        originalTicketPriceMinor: splitOrig,
        operatorShareMinor: splitOp,
        exchangerShareMinor: splitEx,
        platformShareMinor: splitPlat,
      );
    } else {
      splitPreview = HandoverCalculator.calculateSplit(
        originalTicketPriceMinor: originalPriceMinor,
      ).fold(
        (failure) => throw StateError('Invalid original price for split: ${failure.code}'),
        (split) => split,
      );
    }

    String? replacementTicketNumber;
    DateTime? completedAt;
    if (status == TicketFlexStatus.completed) {
      final rawReplacement = row['replacement_ticket_number'] as String?;
      final trimmedReplacement = rawReplacement?.trim();
      if (trimmedReplacement != null && trimmedReplacement.isNotEmpty) {
        replacementTicketNumber = trimmedReplacement;
      }
      final historyCompletedAt = row['history_completed_at'] as int?;
      if (historyCompletedAt != null) {
        completedAt = utcMsToLocalDateTime(historyCompletedAt);
      }
    }

    final rawOptionalMsg =
        row[TicketExchangeRequestsCols.optionalMessage] as String?;
    final trimmedOptionalMsg = rawOptionalMsg?.trim();

    return ReceiverTicketFlexRequestEntity(
      requestId: row['request_id']! as String,
      senderDisplayName: row['sender_full_name']! as String,
      optionalMessage:
          (trimmedOptionalMsg != null && trimmedOptionalMsg.isNotEmpty)
          ? trimmedOptionalMsg
          : null,
      status: status,
      createdAt: utcMsToLocalDateTime(
        row[TicketExchangeRequestsCols.createdAt]! as int,
      ),
      updatedAt: utcMsToLocalDateTime(
        row[TicketExchangeRequestsCols.updatedAt]! as int,
      ),
      operatorName: pickLocalized(
        row,
        enCol: 'operator_name_en',
        bnCol: 'operator_name_bn',
        languageCode: languageCode,
      ),
      busName: pickLocalized(
        row,
        enCol: TripsCols.busNameEn,
        bnCol: TripsCols.busNameBn,
        languageCode: languageCode,
      ),
      originName: pickLocalized(
        row,
        enCol: 'origin_name_en',
        bnCol: 'origin_name_bn',
        languageCode: languageCode,
      ),
      destinationName: pickLocalized(
        row,
        enCol: 'destination_name_en',
        bnCol: 'destination_name_bn',
        languageCode: languageCode,
      ),
      seatNumber: row[BookingPassengersCols.seatNumberSnapshot]! as String,
      departureAt: utcMsToLocalDateTime(row[TripsCols.departureAt]! as int),
      arrivalAt: utcMsToLocalDateTime(row[TripsCols.arrivalAt]! as int),
      originalTicketPriceMinor: originalPriceMinor,
      revenueSplitPreview: splitPreview,
      replacementTicketNumber: replacementTicketNumber,
      completedAt: completedAt,
    );
  }
}
