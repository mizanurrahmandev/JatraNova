import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/booking/domain/services/i_booking_clock.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_date_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_date_state.dart';

/// Manages calendar month navigation and past-date-safe date selection.
@injectable
class SelectDateBloc extends Bloc<SelectDateEvent, SelectDateState> {
  SelectDateBloc([this._clock]) : super(SelectDateState.initial()) {
    on<SelectDateStarted>(_onStarted);
    on<SelectDatePreviousMonthRequested>(_onPreviousMonthRequested);
    on<SelectDateNextMonthRequested>(_onNextMonthRequested);
    on<SelectDateDaySelected>(_onDaySelected);
  }

  final IBookingClock? _clock;

  DateTime get _localNow {
    final clock = _clock;
    if (clock == null) {
      return DateTime.now();
    }
    return DateTime.fromMillisecondsSinceEpoch(
      clock.nowUtcMs(),
      isUtc: true,
    ).toLocal();
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  void _onStarted(SelectDateStarted event, Emitter<SelectDateState> emit) {
    final today = _dateOnly(event.today ?? _localNow);
    final fallback = today.add(const Duration(days: 1));
    final candidate = event.initialDate != null
        ? _dateOnly(event.initialDate!)
        : fallback;
    final selected = candidate.isBefore(today) ? today : candidate;

    emit(
      SelectDateState(
        selectedDate: selected,
        displayedMonth: DateTime(selected.year, selected.month),
        minDate: today,
      ),
    );
  }

  void _onPreviousMonthRequested(
    SelectDatePreviousMonthRequested event,
    Emitter<SelectDateState> emit,
  ) {
    if (!state.canGoPreviousMonth) {
      return;
    }
    emit(
      state.copyWith(
        displayedMonth: DateTime(
          state.displayedMonth.year,
          state.displayedMonth.month - 1,
        ),
      ),
    );
  }

  void _onNextMonthRequested(
    SelectDateNextMonthRequested event,
    Emitter<SelectDateState> emit,
  ) {
    emit(
      state.copyWith(
        displayedMonth: DateTime(
          state.displayedMonth.year,
          state.displayedMonth.month + 1,
        ),
      ),
    );
  }

  void _onDaySelected(
    SelectDateDaySelected event,
    Emitter<SelectDateState> emit,
  ) {
    final picked = _dateOnly(event.date);
    if (picked.isBefore(state.minDate)) {
      return;
    }
    emit(
      state.copyWith(
        selectedDate: picked,
        displayedMonth: DateTime(picked.year, picked.month),
      ),
    );
  }
}
