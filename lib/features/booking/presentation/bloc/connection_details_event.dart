import 'package:equatable/equatable.dart';

abstract class ConnectionDetailsEvent extends Equatable {
  const ConnectionDetailsEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

class ConnectionDetailsStarted extends ConnectionDetailsEvent {
  const ConnectionDetailsStarted({
    required this.leg1TripId,
    required this.leg2TripId,
    required this.languageCode,
  });

  final String leg1TripId;
  final String leg2TripId;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[leg1TripId, leg2TripId, languageCode];
}
