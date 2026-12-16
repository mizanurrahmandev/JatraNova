import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';

/// Filter categories for the authenticated Booking History feature.
///
/// Reconciles Project Flow Section 21 (`All`, `Completed`, `Cancelled`,
/// `Ticket Flex`), `Screenshot 2026-12-15 031352.png` (`All`, `Upcoming`,
/// `Completed`), and approved Ticket Flex terminology.
///
/// [all] is strictly an inclusive filter, never a stored booking status.
enum BookingHistoryFilter { all, upcoming, completed, cancelled, ticketFlex }

/// Authoritative lifecycle classification for an authenticated booking record.
enum BookingHistoryCategory {
  upcoming,
  completed,
  cancelled,
  ticketFlex,
  otherHistory,
}

/// Ordered leg summary preserved independently for each leg of a direct or
/// same-operator connecting booking.
class BookingHistoryLegEntity extends Equatable {
  const BookingHistoryLegEntity({
    required this.legOrder,
    required this.originName,
    required this.destinationName,
    required this.operatorName,
    required this.busName,
    required this.busType,
    required this.departureAt,
    required this.arrivalAt,
    required this.seatNumbers,
    this.transferPoint,
    this.bufferMinutes,
  });

  final int legOrder;
  final String originName;
  final String destinationName;
  final String operatorName;
  final String busName;
  final String busType;
  final DateTime departureAt;
  final DateTime arrivalAt;
  final List<String> seatNumbers;
  final String? transferPoint;
  final int? bufferMinutes;

  int get departureAtUtcMs => departureAt.toUtc().millisecondsSinceEpoch;
  int get arrivalAtUtcMs => arrivalAt.toUtc().millisecondsSinceEpoch;

  @override
  List<Object?> get props => <Object?>[
    legOrder,
    originName,
    destinationName,
    operatorName,
    busName,
    busType,
    departureAt,
    arrivalAt,
    seatNumbers,
    transferPoint,
    bufferMinutes,
  ];
}

/// Stored SQLite cancellation/refund metadata for owned tickets in a booking.
class BookingHistoryCancellationSummaryEntity extends Equatable {
  const BookingHistoryCancellationSummaryEntity({
    required this.cancelledTicketCount,
    required this.totalRefundAmountMinor,
    required this.refundStatus,
    required this.latestCancelledAt,
    this.refundPercentage,
  });

  final int cancelledTicketCount;
  final int totalRefundAmountMinor;
  final TicketRefundStatus refundStatus;
  final DateTime latestCancelledAt;
  final int? refundPercentage;

  @override
  List<Object?> get props => <Object?>[
    cancelledTicketCount,
    totalRefundAmountMinor,
    refundStatus,
    latestCancelledAt,
    refundPercentage,
  ];
}

/// Non-PII Ticket Flex activity metadata for a booking record.
///
/// Intentionally excludes sender/receiver IDs, receiver contact details,
/// messages, and internal request UUIDs.
class BookingHistoryTicketFlexSummaryEntity extends Equatable {
  const BookingHistoryTicketFlexSummaryEntity({
    required this.status,
    required this.hasCompletedHistory,
    required this.isSenderSide,
    required this.isReceiverSide,
  });

  final TicketFlexStatus status;
  final bool hasCompletedHistory;
  final bool isSenderSide;
  final bool isReceiverSide;

  @override
  List<Object?> get props => <Object?>[
    status,
    hasCompletedHistory,
    isSenderSide,
    isReceiverSide,
  ];
}

/// Immutable Booking History entry for an authenticated passenger.
///
/// Represents one authoritative booking card (never duplicated per leg or
/// per passenger) without exposing internal UUIDs, QR secrets, token hashes,
/// idempotency keys, other users' passenger PII, or Ticket Flex receiver PII.
class BookingHistoryEntryEntity extends Equatable {
  const BookingHistoryEntryEntity({
    required this.bookingNumber,
    this.primaryTicketNumber,
    this.primaryTicketStatus,
    required this.ownedTicketCount,
    required this.bookingType,
    required this.bookingStatus,
    required this.bookingPaymentStatus,
    this.paymentMethod,
    this.paymentAttemptStatus,
    required this.totalAmountMinor,
    required this.createdAt,
    required this.legs,
    required this.category,
    this.cancellationSummary,
    this.ticketFlexSummary,
  });

  final String bookingNumber;
  final String? primaryTicketNumber;
  final TicketStatus? primaryTicketStatus;
  final int ownedTicketCount;
  final BookingType bookingType;
  final BookingStatus bookingStatus;
  final BookingPaymentStatus bookingPaymentStatus;
  final DemoPaymentMethod? paymentMethod;
  final DemoPaymentAttemptStatus? paymentAttemptStatus;
  final int totalAmountMinor;
  final DateTime createdAt;
  final List<BookingHistoryLegEntity> legs;
  final BookingHistoryCategory category;
  final BookingHistoryCancellationSummaryEntity? cancellationSummary;
  final BookingHistoryTicketFlexSummaryEntity? ticketFlexSummary;

  bool get isConnecting => bookingType == BookingType.connecting;

  int get createdAtUtcMs => createdAt.toUtc().millisecondsSinceEpoch;

  DateTime? get departureAt =>
      legs.isNotEmpty ? legs.first.departureAt : null;

  DateTime? get arrivalAt => legs.isNotEmpty ? legs.last.arrivalAt : null;

  int? get departureAtUtcMs =>
      departureAt?.toUtc().millisecondsSinceEpoch;

  int? get arrivalAtUtcMs => arrivalAt?.toUtc().millisecondsSinceEpoch;

  String get originName => legs.isNotEmpty ? legs.first.originName : '';

  String get destinationName =>
      legs.isNotEmpty ? legs.last.destinationName : '';

  String get routeSummary =>
      legs.isEmpty ? '' : '$originName → $destinationName';

  /// Distinct ordered operator names across all legs without fabricating a
  /// single operator when legs differ.
  String get operatorSummary {
    final seen = <String>{};
    final operators = <String>[];
    for (final leg in legs) {
      if (leg.operatorName.isNotEmpty && seen.add(leg.operatorName)) {
        operators.add(leg.operatorName);
      }
    }
    return operators.join(' • ');
  }

  /// Ordered coach summary across all legs without merging distinct coaches.
  String get coachSummary {
    final seen = <String>{};
    final coaches = <String>[];
    for (final leg in legs) {
      if (leg.busName.isNotEmpty && seen.add(leg.busName)) {
        coaches.add(leg.busName);
      }
    }
    return coaches.join(' • ');
  }

  /// Owned seat summary across legs (`A1, A2` for direct; distinct per-leg
  /// seat strings joined for connecting).
  String get seatSummary {
    if (legs.isEmpty) return '';
    if (!isConnecting) {
      return legs.first.seatNumbers.join(', ');
    }
    return legs
        .where((BookingHistoryLegEntity leg) => leg.seatNumbers.isNotEmpty)
        .map(
          (BookingHistoryLegEntity leg) =>
              'L${leg.legOrder}: ${leg.seatNumbers.join(', ')}',
        )
        .join(' • ');
  }

  String? get transferPoint {
    if (!isConnecting) return null;
    for (final leg in legs) {
      if (leg.transferPoint != null && leg.transferPoint!.isNotEmpty) {
        return leg.transferPoint;
      }
    }
    return null;
  }

  int? get bufferMinutes {
    if (!isConnecting) return null;
    for (final leg in legs) {
      if (leg.bufferMinutes != null) {
        return leg.bufferMinutes;
      }
    }
    return null;
  }

  bool get hasTicketFlexActivity =>
      ticketFlexSummary != null &&
      (ticketFlexSummary!.status != TicketFlexStatus.none ||
          ticketFlexSummary!.hasCompletedHistory);

  bool get canOpenPrimaryTicket =>
      primaryTicketNumber != null &&
      primaryTicketStatus != null &&
      primaryTicketStatus != TicketStatus.revokedExchanged;

  @override
  List<Object?> get props => <Object?>[
    bookingNumber,
    primaryTicketNumber,
    primaryTicketStatus,
    ownedTicketCount,
    bookingType,
    bookingStatus,
    bookingPaymentStatus,
    paymentMethod,
    paymentAttemptStatus,
    totalAmountMinor,
    createdAt,
    legs,
    category,
    cancellationSummary,
    ticketFlexSummary,
  ];
}

/// Typed result for loading an authenticated passenger's Booking History.
class BookingHistoryLoadResult extends Equatable {
  const BookingHistoryLoadResult({
    required this.filter,
    required this.entries,
    required this.totalBookingCount,
  });

  final BookingHistoryFilter filter;
  final List<BookingHistoryEntryEntity> entries;
  final int totalBookingCount;

  bool get isEmpty => entries.isEmpty;
  bool get hasAnyBookings => totalBookingCount > 0;

  @override
  List<Object?> get props => <Object?>[filter, entries, totalBookingCount];
}
