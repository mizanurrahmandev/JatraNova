import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

/// Authoritative integer-poisha fare calculation shared across booking screens.
///
/// Enforces `BK-01` and `PD-P05` rules:
/// - Only seat-occupying passengers (`adults + children`) incur ticket fares.
/// - Infants (`infants`) never incur ticket fares (`0` poisha).
/// - All money values remain integer poisha (`100` poisha = `৳1`).
/// - No arbitrary service fees, taxes, or discounts are synthesized unless
///   configured in authoritative trip/operator data.
class BookingFareSummary extends Equatable {
  const BookingFareSummary({
    required this.isConnecting,
    required this.seatCount,
    required this.infantCount,
    required this.leg1PerSeatFareMinor,
    this.leg2PerSeatFareMinor,
    required this.leg1SubtotalMinor,
    this.leg2SubtotalMinor,
    required this.perPassengerTotalFareMinor,
    required this.baseFareMinor,
    required this.totalPayableMinor,
  });

  factory BookingFareSummary.forDirect({
    required TripDetailsEntity trip,
    required PassengerBreakdown passengerBreakdown,
  }) {
    final seatCount = passengerBreakdown.seatCount;
    final perSeat = trip.fareMinor;
    final total = perSeat * seatCount;
    return BookingFareSummary(
      isConnecting: false,
      seatCount: seatCount,
      infantCount: passengerBreakdown.infants,
      leg1PerSeatFareMinor: perSeat,
      leg2PerSeatFareMinor: null,
      leg1SubtotalMinor: total,
      leg2SubtotalMinor: null,
      perPassengerTotalFareMinor: perSeat,
      baseFareMinor: total,
      totalPayableMinor: total,
    );
  }

  factory BookingFareSummary.forConnecting({
    required ConnectionDetailsEntity connection,
    required PassengerBreakdown passengerBreakdown,
  }) {
    final seatCount = passengerBreakdown.seatCount;
    final leg1PerSeat = connection.leg1.fareMinor;
    final leg2PerSeat = connection.leg2.fareMinor;
    final leg1Sub = leg1PerSeat * seatCount;
    final leg2Sub = leg2PerSeat * seatCount;
    final combinedPerPassenger = leg1PerSeat + leg2PerSeat;
    final authoritativePerPassenger = connection.totalFareMinor;
    final perPassenger = combinedPerPassenger == authoritativePerPassenger
        ? authoritativePerPassenger
        : combinedPerPassenger;
    final total = leg1Sub + leg2Sub;
    return BookingFareSummary(
      isConnecting: true,
      seatCount: seatCount,
      infantCount: passengerBreakdown.infants,
      leg1PerSeatFareMinor: leg1PerSeat,
      leg2PerSeatFareMinor: leg2PerSeat,
      leg1SubtotalMinor: leg1Sub,
      leg2SubtotalMinor: leg2Sub,
      perPassengerTotalFareMinor: perPassenger,
      baseFareMinor: total,
      totalPayableMinor: total,
    );
  }

  final bool isConnecting;
  final int seatCount;
  final int infantCount;
  final int leg1PerSeatFareMinor;
  final int? leg2PerSeatFareMinor;
  final int leg1SubtotalMinor;
  final int? leg2SubtotalMinor;
  final int perPassengerTotalFareMinor;
  final int baseFareMinor;
  final int totalPayableMinor;

  @override
  List<Object?> get props => <Object?>[
    isConnecting,
    seatCount,
    infantCount,
    leg1PerSeatFareMinor,
    leg2PerSeatFareMinor,
    leg1SubtotalMinor,
    leg2SubtotalMinor,
    perPassengerTotalFareMinor,
    baseFareMinor,
    totalPayableMinor,
  ];
}
