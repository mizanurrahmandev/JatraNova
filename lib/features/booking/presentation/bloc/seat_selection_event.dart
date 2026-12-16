import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

abstract class SeatSelectionEvent extends Equatable {
  const SeatSelectionEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

class SeatSelectionStarted extends SeatSelectionEvent {
  const SeatSelectionStarted({
    required this.isConnecting,
    required this.leg1TripId,
    this.leg2TripId,
    required this.requiredSeatCount,
    this.infantCount = 0,
    this.passengerBreakdown,
    required this.languageCode,
  });

  final bool isConnecting;
  final String leg1TripId;
  final String? leg2TripId;
  final int requiredSeatCount;
  final int infantCount;
  final PassengerBreakdown? passengerBreakdown;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[
    isConnecting,
    leg1TripId,
    leg2TripId,
    requiredSeatCount,
    infantCount,
    passengerBreakdown,
    languageCode,
  ];
}

class SeatSelectionRefreshRequested extends SeatSelectionEvent {
  const SeatSelectionRefreshRequested();
}

class SeatSelectionSeatToggled extends SeatSelectionEvent {
  const SeatSelectionSeatToggled({
    required this.legIndex,
    required this.seatId,
  });

  final int legIndex;
  final String seatId;

  @override
  List<Object?> get props => <Object?>[legIndex, seatId];
}

class SeatSelectionLegSwitched extends SeatSelectionEvent {
  const SeatSelectionLegSwitched(this.legIndex);

  final int legIndex;

  @override
  List<Object?> get props => <Object?>[legIndex];
}

class SeatSelectionDeckSwitched extends SeatSelectionEvent {
  const SeatSelectionDeckSwitched({
    required this.legIndex,
    required this.deckIndex,
  });

  final int legIndex;
  final int deckIndex;

  @override
  List<Object?> get props => <Object?>[legIndex, deckIndex];
}

class SeatSelectionConfirmHoldRequested extends SeatSelectionEvent {
  const SeatSelectionConfirmHoldRequested();
}

class SeatSelectionReleaseHoldRequested extends SeatSelectionEvent {
  const SeatSelectionReleaseHoldRequested();
}

class SeatSelectionHoldTicked extends SeatSelectionEvent {
  const SeatSelectionHoldTicked();
}

class SeatSelectionHoldExpired extends SeatSelectionEvent {
  const SeatSelectionHoldExpired();
}
