import 'package:equatable/equatable.dart';

class SelectDateState extends Equatable {
  const SelectDateState({
    required this.selectedDate,
    required this.displayedMonth,
    required this.minDate,
  });

  factory SelectDateState.initial() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    return SelectDateState(
      selectedDate: tomorrow,
      displayedMonth: DateTime(tomorrow.year, tomorrow.month),
      minDate: today,
    );
  }

  final DateTime selectedDate;
  final DateTime displayedMonth;
  final DateTime minDate;

  bool get canGoPreviousMonth =>
      displayedMonth.year > minDate.year ||
      (displayedMonth.year == minDate.year &&
          displayedMonth.month > minDate.month);

  SelectDateState copyWith({
    DateTime? selectedDate,
    DateTime? displayedMonth,
    DateTime? minDate,
  }) {
    return SelectDateState(
      selectedDate: selectedDate ?? this.selectedDate,
      displayedMonth: displayedMonth ?? this.displayedMonth,
      minDate: minDate ?? this.minDate,
    );
  }

  @override
  List<Object?> get props => <Object?>[selectedDate, displayedMonth, minDate];
}
