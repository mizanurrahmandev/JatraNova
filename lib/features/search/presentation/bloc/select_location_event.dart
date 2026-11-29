import 'package:equatable/equatable.dart';

abstract class SelectLocationEvent extends Equatable {
  const SelectLocationEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class SelectLocationStarted extends SelectLocationEvent {
  const SelectLocationStarted({required this.languageCode});

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

class SelectLocationQueryChanged extends SelectLocationEvent {
  const SelectLocationQueryChanged(this.query);

  final String query;

  @override
  List<Object?> get props => <Object?>[query];
}
