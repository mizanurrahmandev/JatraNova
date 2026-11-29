import 'package:equatable/equatable.dart';

abstract class SelectDateEvent extends Equatable {
  const SelectDateEvent();

  @override
  List<Object?> get props => <Object?>[];
}

class SelectDateStarted extends SelectDateEvent {
  const SelectDateStarted({this.initialDate, this.today});

  final DateTime? initialDate;
  final DateTime? today;

  @override
  List<Object?> get props => <Object?>[initialDate, today];
}

class SelectDatePreviousMonthRequested extends SelectDateEvent {
  const SelectDatePreviousMonthRequested();
}

class SelectDateNextMonthRequested extends SelectDateEvent {
  const SelectDateNextMonthRequested();
}

class SelectDateDaySelected extends SelectDateEvent {
  const SelectDateDaySelected(this.date);

  final DateTime date;

  @override
  List<Object?> get props => <Object?>[date];
}
