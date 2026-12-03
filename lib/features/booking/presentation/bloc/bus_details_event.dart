import 'package:equatable/equatable.dart';

abstract class BusDetailsEvent extends Equatable {
  const BusDetailsEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

class BusDetailsStarted extends BusDetailsEvent {
  const BusDetailsStarted({required this.tripId, required this.languageCode});

  final String tripId;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[tripId, languageCode];
}
