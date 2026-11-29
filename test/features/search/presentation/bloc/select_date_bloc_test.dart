import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_date_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_date_event.dart';

void main() {
  late SelectDateBloc bloc;
  final fixedToday = DateTime(2026, 11, 15);

  setUp(() {
    bloc = SelectDateBloc();
  });

  tearDown(() async {
    await bloc.close();
  });

  test('defaults to tomorrow when initialDate is null', () async {
    bloc.add(SelectDateStarted(today: fixedToday));
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.selectedDate, DateTime(2026, 11, 16));
    expect(bloc.state.displayedMonth, DateTime(2026, 11));
    expect(bloc.state.canGoPreviousMonth, isFalse);
  });

  test(
    'navigates between months and blocks going before current month',
    () async {
      bloc.add(SelectDateStarted(today: fixedToday));
      await Future<void>.delayed(Duration.zero);

      bloc.add(const SelectDatePreviousMonthRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.displayedMonth, DateTime(2026, 11));

      bloc.add(const SelectDateNextMonthRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.displayedMonth, DateTime(2026, 12));
      expect(bloc.state.canGoPreviousMonth, isTrue);

      bloc.add(const SelectDatePreviousMonthRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.displayedMonth, DateTime(2026, 11));
    },
  );

  test(
    'ignores past date selection and accepts today or future dates',
    () async {
      bloc.add(SelectDateStarted(today: fixedToday));
      await Future<void>.delayed(Duration.zero);

      bloc.add(SelectDateDaySelected(DateTime(2026, 11, 14)));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.selectedDate, DateTime(2026, 11, 16));

      bloc.add(SelectDateDaySelected(DateTime(2026, 11, 25)));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.selectedDate, DateTime(2026, 11, 25));
    },
  );
}
