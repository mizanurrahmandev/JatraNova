import 'package:equatable/equatable.dart';

/// Separate configurable policy for whether infants require a seat/ticket.
abstract final class PassengerSeatPolicy {
  static const int minAdults = 1;
  static const int maxSeatOccupyingPassengers = 4;
  static const bool infantsRequireSeat = false;
}

/// Breakdown of passengers for a bus search query.
///
/// - Adults: at least 1 required.
/// - Children: occupy a seat.
/// - Infants: travel with an adult and do not consume a separate seat unless
///   [PassengerSeatPolicy.infantsRequireSeat] is enabled.
class PassengerBreakdown extends Equatable {
  const PassengerBreakdown({
    this.adults = 1,
    this.children = 0,
    this.infants = 0,
  });

  final int adults;
  final int children;
  final int infants;

  /// Number of seat-occupying passengers used for seat-availability checks.
  int get seatCount =>
      adults +
      children +
      (PassengerSeatPolicy.infantsRequireSeat ? infants : 0);

  /// Total number of travelers (adults + children + infants).
  int get totalCount => adults + children + infants;

  bool get isValid =>
      adults >= PassengerSeatPolicy.minAdults &&
      children >= 0 &&
      infants >= 0 &&
      infants <= adults &&
      seatCount >= PassengerSeatPolicy.minAdults &&
      seatCount <= PassengerSeatPolicy.maxSeatOccupyingPassengers;

  PassengerBreakdown copyWith({int? adults, int? children, int? infants}) {
    return PassengerBreakdown(
      adults: adults ?? this.adults,
      children: children ?? this.children,
      infants: infants ?? this.infants,
    );
  }

  @override
  List<Object?> get props => <Object?>[adults, children, infants];
}
