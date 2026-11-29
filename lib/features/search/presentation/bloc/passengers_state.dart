import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

class PassengersState extends Equatable {
  const PassengersState({this.breakdown = const PassengerBreakdown()});

  final PassengerBreakdown breakdown;

  bool get canDecrementAdults =>
      breakdown.adults > PassengerSeatPolicy.minAdults;
  bool get canIncrementAdults =>
      breakdown.seatCount < PassengerSeatPolicy.maxSeatOccupyingPassengers;

  bool get canDecrementChildren => breakdown.children > 0;
  bool get canIncrementChildren =>
      breakdown.seatCount < PassengerSeatPolicy.maxSeatOccupyingPassengers;

  bool get canDecrementInfants => breakdown.infants > 0;
  bool get canIncrementInfants => breakdown.infants < breakdown.adults;

  bool get isSeatLimitReached =>
      breakdown.seatCount >= PassengerSeatPolicy.maxSeatOccupyingPassengers;
  bool get isInfantLimitReached => breakdown.infants >= breakdown.adults;

  PassengersState copyWith({PassengerBreakdown? breakdown}) {
    return PassengersState(breakdown: breakdown ?? this.breakdown);
  }

  @override
  List<Object?> get props => <Object?>[breakdown];
}
