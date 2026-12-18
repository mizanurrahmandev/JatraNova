import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';

/// Data-layer projection mapping joined SQLite ticket, booking, leg, trip,
/// stop, and operator rows to [JourneyTrackingTicketSnapshot] while retaining
/// internal `bookingId` strictly within the data layer for atomic `booking_legs`
/// updates.
class JourneyTrackingRecordModel {
  const JourneyTrackingRecordModel({
    required this.bookingId,
    required this.snapshot,
  });

  final String bookingId;
  final JourneyTrackingTicketSnapshot snapshot;

  static JourneyTrackingRecordModel fromRows({
    required Map<String, Object?> ticketRow,
    required List<Map<String, Object?>> legRows,
    required String languageCode,
  }) {
    final isBn = languageCode == 'bn';
    final bookingId = ticketRow['booking_id']! as String;
    final legs = legRows
        .map((Map<String, Object?> row) {
          final transferEn = row[BookingLegsCols.transferPointEn] as String?;
          final transferBn = row[BookingLegsCols.transferPointBn] as String?;
          final transferPoint = isBn
              ? (transferBn ?? transferEn)
              : (transferEn ?? transferBn);

          return JourneyTrackingLegInput(
            legOrder: (row[TicketLegsCols.legOrder] as num).toInt(),
            operatorId: row['operator_id'] as String? ?? '',
            operatorName: isBn
                ? (row['operator_name_bn'] as String? ??
                      row['operator_name_en'] as String? ??
                      '')
                : (row['operator_name_en'] as String? ?? ''),
            busName: isBn
                ? (row[TripsCols.busNameBn] as String? ??
                      row[TripsCols.busNameEn] as String? ??
                      '')
                : (row[TripsCols.busNameEn] as String? ?? ''),
            busType: row[TripsCols.busType] as String? ?? '',
            originName: isBn
                ? (row['origin_name_bn'] as String? ??
                      row['origin_name_en'] as String? ??
                      '')
                : (row['origin_name_en'] as String? ?? ''),
            destinationName: isBn
                ? (row['destination_name_bn'] as String? ??
                      row['destination_name_en'] as String? ??
                      '')
                : (row['destination_name_en'] as String? ?? ''),
            boardingPoint: isBn
                ? (row[TripsCols.boardingPointBn] as String? ??
                      row[TripsCols.boardingPointEn] as String? ??
                      '')
                : (row[TripsCols.boardingPointEn] as String? ?? ''),
            dropOffPoint: isBn
                ? (row[TripsCols.dropOffPointBn] as String? ??
                      row[TripsCols.dropOffPointEn] as String? ??
                      '')
                : (row[TripsCols.dropOffPointEn] as String? ?? ''),
            seatNumber: row[BookingPassengersCols.seatNumberSnapshot] as String? ?? '',
            boardingStatus: _parseBoardingStatus(
              row[TicketLegsCols.boardingStatus] as String? ?? '',
            ),
            departureAtUtcMs:
                (row[TripsCols.departureAt] as num?)?.toInt() ?? 0,
            arrivalAtUtcMs: (row[TripsCols.arrivalAt] as num?)?.toInt() ?? 0,
            demoTrackingStageRaw:
                row[BookingLegsCols.demoTrackingStage] as String?,
            demoDelayMinutes:
                (row[BookingLegsCols.demoDelayMinutes] as num?)?.toInt() ?? 0,
            transferPoint: transferPoint,
            bufferMinutes:
                (row[BookingLegsCols.bufferMinutes] as num?)?.toInt(),
          );
        })
        .toList(growable: false);

    final replacementCount =
        (ticketRow['is_replacement_ticket'] as num?)?.toInt() ?? 0;

    return JourneyTrackingRecordModel(
      bookingId: bookingId,
      snapshot: JourneyTrackingTicketSnapshot(
        ticketNumber: ticketRow[TicketsCols.ticketNumber]! as String,
        bookingNumber: ticketRow[BookingsCols.bookingNumber]! as String,
        ticketStatus: _parseTicketStatus(
          ticketRow[TicketsCols.status]! as String,
        ),
        bookingStatus: _parseBookingStatus(
          ticketRow[BookingsCols.bookingStatus]! as String,
        ),
        bookingType: _parseBookingType(
          ticketRow[BookingsCols.bookingType]! as String,
        ),
        ticketOwnerUserId: ticketRow[TicketsCols.ownerUserId] as String?,
        bookingUserId: ticketRow['booking_user_id'] as String?,
        ticketHolderMobileCanonical:
            ticketRow[TicketsCols.holderMobile]! as String,
        isTransferredReplacementTicket: replacementCount > 0,
        legs: legs,
      ),
    );
  }

  static TicketStatus _parseTicketStatus(String raw) => switch (raw) {
    'issued' => TicketStatus.issued,
    'used' => TicketStatus.used,
    'partially_used' => TicketStatus.partiallyUsed,
    'expired' => TicketStatus.expired,
    'revoked_exchanged' => TicketStatus.revokedExchanged,
    'cancelled' => TicketStatus.cancelled,
    'invalidated' => TicketStatus.invalidated,
    _ => TicketStatus.invalidated,
  };

  static BookingStatus _parseBookingStatus(String raw) => switch (raw) {
    'pending_payment' => BookingStatus.pendingPayment,
    'payment_failed' => BookingStatus.paymentFailed,
    'payment_cancelled' => BookingStatus.paymentCancelled,
    'confirmed' => BookingStatus.confirmed,
    'cancelled' => BookingStatus.cancelled,
    'partially_cancelled' => BookingStatus.partiallyCancelled,
    _ => BookingStatus.cancelled,
  };

  static BookingType _parseBookingType(String raw) =>
      raw == 'connecting' ? BookingType.connecting : BookingType.direct;

  static TicketLegBoardingStatus _parseBoardingStatus(String raw) =>
      switch (raw) {
        'pending' => TicketLegBoardingStatus.pending,
        'boarded' => TicketLegBoardingStatus.boarded,
        'missed' => TicketLegBoardingStatus.missed,
        'cancelled' => TicketLegBoardingStatus.cancelled,
        'invalidated' => TicketLegBoardingStatus.invalidated,
        _ => TicketLegBoardingStatus.invalidated,
      };
}
