import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/my_ticket_classifier.dart';

/// Hand-written SQLite model for a single ticket leg joined with trip, route,
/// operator, and seat snapshot metadata.
class GuestTicketLegModel {
  const GuestTicketLegModel({
    required this.legOrder,
    required this.busName,
    required this.busType,
    required this.operatorName,
    required this.originName,
    required this.destinationName,
    required this.boardingPoint,
    required this.dropOffPoint,
    required this.departureAtUtcMs,
    required this.arrivalAtUtcMs,
    required this.seatNumber,
    required this.boardingStatus,
    this.transferPoint,
    this.bufferMinutes,
    this.validatedAtUtcMs,
    this.missedAtUtcMs,
  });

  factory GuestTicketLegModel.fromMap(
    Map<String, Object?> map, {
    required String languageCode,
  }) {
    final useBangla = languageCode == 'bn';
    String pickLocalized(String enKey, String bnKey) {
      final bn = map[bnKey] as String?;
      final en = map[enKey] as String?;
      if (useBangla && bn != null && bn.isNotEmpty) {
        return bn;
      }
      return en ?? bn ?? '';
    }

    String? pickOptionalLocalized(String enKey, String bnKey) {
      final bn = map[bnKey] as String?;
      final en = map[enKey] as String?;
      if (useBangla && bn != null && bn.isNotEmpty) {
        return bn;
      }
      return (en != null && en.isNotEmpty) ? en : bn;
    }

    return GuestTicketLegModel(
      legOrder: map[TicketLegsCols.legOrder]! as int,
      busName: pickLocalized('bus_name_en', 'bus_name_bn'),
      busType: map[TripsCols.busType]! as String,
      operatorName: pickLocalized('operator_name_en', 'operator_name_bn'),
      originName: pickLocalized('origin_name_en', 'origin_name_bn'),
      destinationName: pickLocalized(
        'destination_name_en',
        'destination_name_bn',
      ),
      boardingPoint: pickLocalized('boarding_point_en', 'boarding_point_bn'),
      dropOffPoint: pickLocalized('drop_off_point_en', 'drop_off_point_bn'),
      departureAtUtcMs: map[TripsCols.departureAt]! as int,
      arrivalAtUtcMs: map[TripsCols.arrivalAt]! as int,
      seatNumber: map[BookingPassengersCols.seatNumberSnapshot]! as String,
      boardingStatus: _parseBoardingStatus(
        map[TicketLegsCols.boardingStatus]! as String,
      ),
      transferPoint: pickOptionalLocalized(
        BookingLegsCols.transferPointEn,
        BookingLegsCols.transferPointBn,
      ),
      bufferMinutes: map[BookingLegsCols.bufferMinutes] as int?,
      validatedAtUtcMs: map[TicketLegsCols.validatedAt] as int?,
      missedAtUtcMs: map[TicketLegsCols.missedAt] as int?,
    );
  }

  final int legOrder;
  final String busName;
  final String busType;
  final String operatorName;
  final String originName;
  final String destinationName;
  final String boardingPoint;
  final String dropOffPoint;
  final int departureAtUtcMs;
  final int arrivalAtUtcMs;
  final String seatNumber;
  final TicketLegBoardingStatus boardingStatus;
  final String? transferPoint;
  final int? bufferMinutes;
  final int? validatedAtUtcMs;
  final int? missedAtUtcMs;

  GuestTicketLegEntity toEntity() {
    return GuestTicketLegEntity(
      legOrder: legOrder,
      busName: busName,
      busType: busType,
      operatorName: operatorName,
      originName: originName,
      destinationName: destinationName,
      boardingPoint: boardingPoint,
      dropOffPoint: dropOffPoint,
      departureAt: DateTime.fromMillisecondsSinceEpoch(
        departureAtUtcMs,
        isUtc: true,
      ).toLocal(),
      arrivalAt: DateTime.fromMillisecondsSinceEpoch(
        arrivalAtUtcMs,
        isUtc: true,
      ).toLocal(),
      seatNumber: seatNumber,
      boardingStatus: boardingStatus,
      transferPoint: transferPoint,
      bufferMinutes: bufferMinutes,
      validatedAt: validatedAtUtcMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              validatedAtUtcMs!,
              isUtc: true,
            ).toLocal(),
      missedAt: missedAtUtcMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              missedAtUtcMs!,
              isUtc: true,
            ).toLocal(),
    );
  }

  static TicketLegBoardingStatus _parseBoardingStatus(String value) {
    return switch (value) {
      'pending' => TicketLegBoardingStatus.pending,
      'boarded' => TicketLegBoardingStatus.boarded,
      'missed' => TicketLegBoardingStatus.missed,
      'cancelled' => TicketLegBoardingStatus.cancelled,
      'invalidated' => TicketLegBoardingStatus.invalidated,
      _ => throw FormatException('Unknown ticket leg boarding status: $value'),
    };
  }
}

/// Hand-written SQLite model for a looked-up guest ticket.
///
/// Intentionally excludes internal database UUIDs, `owner_user_id`, and
/// `token_hash`.
class GuestTicketModel {
  const GuestTicketModel({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.bookingType,
    required this.bookingStatus,
    required this.ticketStatus,
    required this.holderName,
    required this.holderMobile,
    required this.originalTicketPriceMinor,
    required this.issuedAtUtcMs,
    required this.hasActiveQrToken,
    required this.legs,
  });

  factory GuestTicketModel.fromMap(
    Map<String, Object?> map, {
    required bool hasActiveQrToken,
    required List<GuestTicketLegModel> legs,
  }) {
    return GuestTicketModel(
      ticketNumber: map[TicketsCols.ticketNumber]! as String,
      bookingNumber: map[BookingsCols.bookingNumber]! as String,
      bookingType: parseBookingType(map[BookingsCols.bookingType]! as String),
      bookingStatus: parseBookingStatus(
        map[BookingsCols.bookingStatus]! as String,
      ),
      ticketStatus: parseTicketStatus(map[TicketsCols.status]! as String),
      holderName: map[TicketsCols.holderName]! as String,
      holderMobile: map[TicketsCols.holderMobile]! as String,
      originalTicketPriceMinor:
          map[TicketsCols.originalTicketPriceMinor]! as int,
      issuedAtUtcMs: map[TicketsCols.issuedAt]! as int,
      hasActiveQrToken: hasActiveQrToken,
      legs: legs,
    );
  }

  final String ticketNumber;
  final String bookingNumber;
  final BookingType bookingType;
  final BookingStatus bookingStatus;
  final TicketStatus ticketStatus;
  final String holderName;
  final String holderMobile;
  final int originalTicketPriceMinor;
  final int issuedAtUtcMs;
  final bool hasActiveQrToken;
  final List<GuestTicketLegModel> legs;

  GuestTicketEntity toEntity() {
    final legEntities = legs
        .map((GuestTicketLegModel leg) => leg.toEntity())
        .toList(growable: false);
    return GuestTicketEntity(
      ticketNumber: ticketNumber,
      bookingNumber: bookingNumber,
      bookingType: bookingType,
      bookingStatus: bookingStatus,
      ticketStatus: ticketStatus,
      holderName: holderName,
      holderMobile: holderMobile,
      originalTicketPriceMinor: originalTicketPriceMinor,
      issuedAt: DateTime.fromMillisecondsSinceEpoch(
        issuedAtUtcMs,
        isUtc: true,
      ).toLocal(),
      hasActiveQrToken: MyTicketClassifier.isEligibleForActiveQr(
        ticketStatus: ticketStatus,
        bookingStatus: bookingStatus,
        hasActiveQrTokenRow: hasActiveQrToken,
        legs: legEntities,
      ),
      legs: legEntities,
    );
  }

  static BookingType parseBookingType(String value) {
    return switch (value) {
      'direct' => BookingType.direct,
      'connecting' => BookingType.connecting,
      _ => throw FormatException('Unknown booking type: $value'),
    };
  }

  static BookingStatus parseBookingStatus(String value) {
    return switch (value) {
      'pending_payment' => BookingStatus.pendingPayment,
      'payment_failed' => BookingStatus.paymentFailed,
      'payment_cancelled' => BookingStatus.paymentCancelled,
      'confirmed' => BookingStatus.confirmed,
      'cancelled' => BookingStatus.cancelled,
      'partially_cancelled' => BookingStatus.partiallyCancelled,
      _ => throw FormatException('Unknown booking status: $value'),
    };
  }

  static TicketStatus parseTicketStatus(String value) {
    return switch (value) {
      'issued' => TicketStatus.issued,
      'used' => TicketStatus.used,
      'partially_used' => TicketStatus.partiallyUsed,
      'expired' => TicketStatus.expired,
      'revoked_exchanged' => TicketStatus.revokedExchanged,
      'cancelled' => TicketStatus.cancelled,
      'invalidated' => TicketStatus.invalidated,
      _ => throw FormatException('Unknown ticket status: $value'),
    };
  }
}
