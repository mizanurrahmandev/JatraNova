import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/data/models/guest_ticket_model.dart';
import 'package:jatra_nova/features/tickets/data/models/my_ticket_model.dart';
import 'package:jatra_nova/features/tickets/data/models/ticket_details_model.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/booking_history_classifier.dart';

/// Hand-written SQLite model for a single leg of a booking history record.
class BookingHistoryLegModel {
  const BookingHistoryLegModel({
    required this.legOrder,
    required this.originName,
    required this.destinationName,
    required this.operatorName,
    required this.busName,
    required this.busType,
    required this.departureAtUtcMs,
    required this.arrivalAtUtcMs,
    required this.seatNumbers,
    this.transferPoint,
    this.bufferMinutes,
  });

  factory BookingHistoryLegModel.fromMap(
    Map<String, Object?> map, {
    required String languageCode,
    required List<String> seatNumbers,
  }) {
    final isBangla = languageCode == 'bn';
    String pickLocalized(String enCol, String bnCol) {
      final bn = (map[bnCol] as String?)?.trim();
      final en = (map[enCol] as String?)?.trim() ?? '';
      return (isBangla && bn != null && bn.isNotEmpty) ? bn : en;
    }

    String? pickNullableLocalized(String enCol, String bnCol) {
      final en = (map[enCol] as String?)?.trim();
      final bn = (map[bnCol] as String?)?.trim();
      final selected = (isBangla && bn != null && bn.isNotEmpty) ? bn : en;
      return (selected != null && selected.isNotEmpty) ? selected : null;
    }

    return BookingHistoryLegModel(
      legOrder: map[BookingLegsCols.legOrder]! as int,
      originName: pickLocalized('origin_name_en', 'origin_name_bn'),
      destinationName: pickLocalized(
        'destination_name_en',
        'destination_name_bn',
      ),
      operatorName: pickLocalized('operator_name_en', 'operator_name_bn'),
      busName: pickLocalized(TripsCols.busNameEn, TripsCols.busNameBn),
      busType: map[TripsCols.busType]! as String,
      departureAtUtcMs: map[TripsCols.departureAt]! as int,
      arrivalAtUtcMs: map[TripsCols.arrivalAt]! as int,
      seatNumbers: List<String>.unmodifiable(seatNumbers),
      transferPoint: pickNullableLocalized(
        BookingLegsCols.transferPointEn,
        BookingLegsCols.transferPointBn,
      ),
      bufferMinutes: map[BookingLegsCols.bufferMinutes] as int?,
    );
  }

  final int legOrder;
  final String originName;
  final String destinationName;
  final String operatorName;
  final String busName;
  final String busType;
  final int departureAtUtcMs;
  final int arrivalAtUtcMs;
  final List<String> seatNumbers;
  final String? transferPoint;
  final int? bufferMinutes;

  BookingHistoryLegEntity toEntity() {
    return BookingHistoryLegEntity(
      legOrder: legOrder,
      originName: originName,
      destinationName: destinationName,
      operatorName: operatorName,
      busName: busName,
      busType: busType,
      departureAt: DateTime.fromMillisecondsSinceEpoch(
        departureAtUtcMs,
        isUtc: true,
      ).toLocal(),
      arrivalAt: DateTime.fromMillisecondsSinceEpoch(
        arrivalAtUtcMs,
        isUtc: true,
      ).toLocal(),
      seatNumbers: seatNumbers,
      transferPoint: transferPoint,
      bufferMinutes: bufferMinutes,
    );
  }
}

/// Hand-written SQLite model aggregating one authoritative booking record for
/// an authenticated user (`b.user_id = ?` or owning at least one ticket).
class BookingHistoryModel {
  const BookingHistoryModel({
    required this.bookingNumber,
    required this.isBookingCreator,
    required this.bookingType,
    required this.bookingStatus,
    required this.bookingPaymentStatus,
    required this.totalAmountMinor,
    required this.createdAtUtcMs,
    required this.legs,
    required this.ownedTickets,
    this.paymentMethod,
    this.paymentAttemptStatus,
    this.cancellationSummary,
    this.ticketFlexSummary,
  });

  factory BookingHistoryModel.fromRows({
    required Map<String, Object?> bookingRow,
    required bool isBookingCreator,
    required List<BookingHistoryLegModel> legs,
    required List<MyTicketModel> ownedTickets,
    Map<String, Object?>? paymentRow,
    List<Map<String, Object?>> cancellationRows = const <Map<String, Object?>>[],
    Map<String, Object?>? ticketFlexRow,
  }) {
    final bookingType = GuestTicketModel.parseBookingType(
      bookingRow[BookingsCols.bookingType]! as String,
    );
    final bookingStatus = GuestTicketModel.parseBookingStatus(
      bookingRow[BookingsCols.bookingStatus]! as String,
    );
    final bookingPaymentStatus = TicketDetailsModel.parseBookingPaymentStatus(
      bookingRow[BookingsCols.paymentStatus]! as String,
    );
    final rawBookingTotalMinor =
        bookingRow[BookingsCols.totalAmountMinor]! as int;

    DemoPaymentMethod? paymentMethod;
    DemoPaymentAttemptStatus? paymentAttemptStatus;
    if (isBookingCreator && paymentRow != null) {
      final rawMethod = paymentRow[DemoPaymentsCols.method]! as String;
      paymentMethod = DemoPaymentMethod.fromStorageValue(rawMethod);
      if (paymentMethod == null) {
        throw FormatException('Unknown demo payment method: $rawMethod');
      }
      paymentAttemptStatus = TicketDetailsModel.parseDemoPaymentAttemptStatus(
        paymentRow[DemoPaymentsCols.status]! as String,
      );
    }

    BookingHistoryCancellationSummaryEntity? cancellationSummary;
    if (cancellationRows.isNotEmpty) {
      var totalRefund = 0;
      var latestCancelledUtcMs = 0;
      TicketRefundStatus? resolvedRefundStatus;
      int? uniformPercentage;
      var samePercentage = true;

      for (final row in cancellationRows) {
        final pct = row[TicketCancellationsCols.refundPercentage]! as int;
        final amount = row[TicketCancellationsCols.refundAmountMinor]! as int;
        final status = TicketDetailsModel.parseTicketRefundStatus(
          row[TicketCancellationsCols.refundStatus]! as String,
        );
        final cancelledAt = row[TicketCancellationsCols.cancelledAt]! as int;

        totalRefund += amount;
        if (cancelledAt > latestCancelledUtcMs) {
          latestCancelledUtcMs = cancelledAt;
        }
        if (uniformPercentage == null) {
          uniformPercentage = pct;
        } else if (uniformPercentage != pct) {
          samePercentage = false;
        }
        // Prefer pending > completed > none when multiple tickets were cancelled.
        if (resolvedRefundStatus == null ||
            status == TicketRefundStatus.refundPendingDemo ||
            (resolvedRefundStatus == TicketRefundStatus.noRefundApplicable &&
                status == TicketRefundStatus.refundCompletedDemo)) {
          resolvedRefundStatus = status;
        }
      }

      cancellationSummary = BookingHistoryCancellationSummaryEntity(
        cancelledTicketCount: cancellationRows.length,
        totalRefundAmountMinor: totalRefund,
        refundStatus:
            resolvedRefundStatus ?? TicketRefundStatus.noRefundApplicable,
        latestCancelledAt: DateTime.fromMillisecondsSinceEpoch(
          latestCancelledUtcMs,
          isUtc: true,
        ).toLocal(),
        refundPercentage: samePercentage ? uniformPercentage : null,
      );
    }

    BookingHistoryTicketFlexSummaryEntity? ticketFlexSummary;
    if (ticketFlexRow != null) {
      final rawStatus =
          ticketFlexRow[TicketExchangeRequestsCols.status]! as String;
      final parsedStatus = TicketDetailsModel.parseTicketFlexStatus(rawStatus);
      final hasHistory =
          (ticketFlexRow['has_completed_history'] as int? ?? 0) == 1;
      final isSender = (ticketFlexRow['is_sender'] as int? ?? 0) == 1;
      final isReceiver = (ticketFlexRow['is_receiver'] as int? ?? 0) == 1;
      ticketFlexSummary = BookingHistoryTicketFlexSummaryEntity(
        status: parsedStatus,
        hasCompletedHistory: hasHistory,
        isSenderSide: isSender,
        isReceiverSide: isReceiver,
      );
    }

    // For a Ticket Flex receiver who did not create the original booking, show
    // only the sum of their own owned tickets so the original creator's total
    // booking spend is not leaked.
    final ownedTicketsPriceSum = ownedTickets.fold<int>(
      0,
      (int sum, MyTicketModel t) => sum + t.originalTicketPriceMinor,
    );
    final effectiveTotalMinor = isBookingCreator
        ? rawBookingTotalMinor
        : ownedTicketsPriceSum;

    return BookingHistoryModel(
      bookingNumber: bookingRow[BookingsCols.bookingNumber]! as String,
      isBookingCreator: isBookingCreator,
      bookingType: bookingType,
      bookingStatus: bookingStatus,
      bookingPaymentStatus: bookingPaymentStatus,
      totalAmountMinor: effectiveTotalMinor,
      createdAtUtcMs: bookingRow[BookingsCols.createdAt]! as int,
      legs: legs,
      ownedTickets: ownedTickets,
      paymentMethod: paymentMethod,
      paymentAttemptStatus: paymentAttemptStatus,
      cancellationSummary: cancellationSummary,
      ticketFlexSummary: ticketFlexSummary,
    );
  }

  final String bookingNumber;
  final bool isBookingCreator;
  final BookingType bookingType;
  final BookingStatus bookingStatus;
  final BookingPaymentStatus bookingPaymentStatus;
  final int totalAmountMinor;
  final int createdAtUtcMs;
  final List<BookingHistoryLegModel> legs;
  final List<MyTicketModel> ownedTickets;
  final DemoPaymentMethod? paymentMethod;
  final DemoPaymentAttemptStatus? paymentAttemptStatus;
  final BookingHistoryCancellationSummaryEntity? cancellationSummary;
  final BookingHistoryTicketFlexSummaryEntity? ticketFlexSummary;

  BookingHistoryEntryEntity toEntity({required int nowUtcMs}) {
    final legEntities = legs
        .map((BookingHistoryLegModel leg) => leg.toEntity())
        .toList(growable: false);
    final ticketEntities = ownedTickets
        .map((MyTicketModel model) => model.toEntity(nowUtcMs: nowUtcMs))
        .toList(growable: false);

    final primaryTicket = _selectPrimaryTicket(ticketEntities);
    final category = BookingHistoryClassifier.classify(
      bookingStatus: bookingStatus,
      ownedTickets: ticketEntities,
      bookingLegs: legEntities,
      ticketFlexSummary: ticketFlexSummary,
      hasStoredCancellations: cancellationSummary != null,
      nowUtcMs: nowUtcMs,
    );

    return BookingHistoryEntryEntity(
      bookingNumber: bookingNumber,
      primaryTicketNumber: primaryTicket?.ticketNumber,
      primaryTicketStatus: primaryTicket?.ticketStatus,
      ownedTicketCount: ticketEntities.length,
      bookingType: bookingType,
      bookingStatus: bookingStatus,
      bookingPaymentStatus: bookingPaymentStatus,
      paymentMethod: paymentMethod,
      paymentAttemptStatus: paymentAttemptStatus,
      totalAmountMinor: totalAmountMinor,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        createdAtUtcMs,
        isUtc: true,
      ).toLocal(),
      legs: List<BookingHistoryLegEntity>.unmodifiable(legEntities),
      category: category,
      cancellationSummary: cancellationSummary,
      ticketFlexSummary: ticketFlexSummary,
    );
  }

  static MyTicketSummaryEntity? _selectPrimaryTicket(
    List<MyTicketSummaryEntity> ownedTickets,
  ) {
    if (ownedTickets.isEmpty) return null;
    final sorted = List<MyTicketSummaryEntity>.from(ownedTickets);
    sorted.sort((MyTicketSummaryEntity a, MyTicketSummaryEntity b) {
      // Prefer active non-revoked tickets first, then passengerGroupIndex ASC.
      final aRevoked = a.isRevokedFromTicketFlex ? 1 : 0;
      final bRevoked = b.isRevokedFromTicketFlex ? 1 : 0;
      if (aRevoked != bRevoked) return aRevoked.compareTo(bRevoked);
      final aCancelled = a.ticketStatus == TicketStatus.cancelled ? 1 : 0;
      final bCancelled = b.ticketStatus == TicketStatus.cancelled ? 1 : 0;
      if (aCancelled != bCancelled) return aCancelled.compareTo(bCancelled);
      final groupCmp = a.passengerGroupIndex.compareTo(b.passengerGroupIndex);
      if (groupCmp != 0) return groupCmp;
      final issuedCmp = b.issuedAtUtcMs.compareTo(a.issuedAtUtcMs);
      if (issuedCmp != 0) return issuedCmp;
      return a.ticketNumber.compareTo(b.ticketNumber);
    });
    return sorted.first;
  }
}
