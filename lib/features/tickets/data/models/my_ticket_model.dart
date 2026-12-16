import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/tickets/data/models/guest_ticket_model.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/my_ticket_classifier.dart';

/// Hand-written SQLite model for an authenticated owner's ticket summary.
///
/// Intentionally excludes internal database IDs (`ticket_id`, `booking_id`),
/// `owner_user_id`, raw QR tokens, encrypted tokens, and `token_hash`.
class MyTicketModel {
  const MyTicketModel({
    required this.ticketNumber,
    required this.bookingNumber,
    required this.passengerGroupIndex,
    required this.bookingType,
    required this.bookingStatus,
    required this.ticketStatus,
    required this.holderName,
    required this.holderMobile,
    this.holderEmail,
    required this.originalTicketPriceMinor,
    required this.issuedAtUtcMs,
    required this.hasActiveQrRow,
    required this.legs,
  });

  factory MyTicketModel.fromMap(
    Map<String, Object?> map, {
    required bool hasActiveQrRow,
    required List<GuestTicketLegModel> legs,
  }) {
    final rawEmail = map[TicketsCols.holderEmail] as String?;
    final trimmedEmail = rawEmail?.trim();
    return MyTicketModel(
      ticketNumber: map[TicketsCols.ticketNumber]! as String,
      bookingNumber: map[BookingsCols.bookingNumber]! as String,
      passengerGroupIndex: map[TicketsCols.passengerGroupIndex]! as int,
      bookingType: GuestTicketModel.parseBookingType(
        map[BookingsCols.bookingType]! as String,
      ),
      bookingStatus: GuestTicketModel.parseBookingStatus(
        map[BookingsCols.bookingStatus]! as String,
      ),
      ticketStatus: GuestTicketModel.parseTicketStatus(
        map[TicketsCols.status]! as String,
      ),
      holderName: map[TicketsCols.holderName]! as String,
      holderMobile: map[TicketsCols.holderMobile]! as String,
      holderEmail: (trimmedEmail != null && trimmedEmail.isNotEmpty)
          ? trimmedEmail
          : null,
      originalTicketPriceMinor:
          map[TicketsCols.originalTicketPriceMinor]! as int,
      issuedAtUtcMs: map[TicketsCols.issuedAt]! as int,
      hasActiveQrRow: hasActiveQrRow,
      legs: legs,
    );
  }

  final String ticketNumber;
  final String bookingNumber;
  final int passengerGroupIndex;
  final BookingType bookingType;
  final BookingStatus bookingStatus;
  final TicketStatus ticketStatus;
  final String holderName;
  final String holderMobile;
  final String? holderEmail;
  final int originalTicketPriceMinor;
  final int issuedAtUtcMs;
  final bool hasActiveQrRow;
  final List<GuestTicketLegModel> legs;

  MyTicketSummaryEntity toEntity({required int nowUtcMs}) {
    final legEntities = legs
        .map((GuestTicketLegModel leg) => leg.toEntity())
        .toList(growable: false);
    final category = MyTicketClassifier.classify(
      ticketStatus: ticketStatus,
      bookingStatus: bookingStatus,
      legs: legEntities,
      nowUtcMs: nowUtcMs,
    );
    final hasActiveQr = MyTicketClassifier.isEligibleForActiveQr(
      ticketStatus: ticketStatus,
      bookingStatus: bookingStatus,
      hasActiveQrTokenRow: hasActiveQrRow,
      legs: legEntities,
    );

    return MyTicketSummaryEntity(
      ticketNumber: ticketNumber,
      bookingNumber: bookingNumber,
      passengerGroupIndex: passengerGroupIndex,
      bookingType: bookingType,
      bookingStatus: bookingStatus,
      ticketStatus: ticketStatus,
      holderName: holderName,
      holderMobile: holderMobile,
      holderEmail: holderEmail,
      originalTicketPriceMinor: originalTicketPriceMinor,
      issuedAt: DateTime.fromMillisecondsSinceEpoch(
        issuedAtUtcMs,
        isUtc: true,
      ).toLocal(),
      hasActiveQr: hasActiveQr,
      category: category,
      legs: legEntities,
    );
  }
}
