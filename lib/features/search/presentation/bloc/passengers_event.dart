import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

abstract class PassengersEvent extends Equatable {
  const PassengersEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class PassengersStarted extends PassengersEvent {
  const PassengersStarted(this.initialBreakdown);

  final PassengerBreakdown initialBreakdown;

  @override
  List<Object?> get props => <Object?>[initialBreakdown];
}

class PassengersAdultsIncremented extends PassengersEvent {
  const PassengersAdultsIncremented();
}

class PassengersAdultsDecremented extends PassengersEvent {
  const PassengersAdultsDecremented();
}

class PassengersChildrenIncremented extends PassengersEvent {
  const PassengersChildrenIncremented();
}

class PassengersChildrenDecremented extends PassengersEvent {
  const PassengersChildrenDecremented();
}

class PassengersInfantsIncremented extends PassengersEvent {
  const PassengersInfantsIncremented();
}

class PassengersInfantsDecremented extends PassengersEvent {
  const PassengersInfantsDecremented();
}
