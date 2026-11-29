import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/presentation/bloc/passengers_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/passengers_event.dart';

void main() {
  late PassengersBloc bloc;

  setUp(() {
    bloc = PassengersBloc();
  });

  tearDown(() async {
    await bloc.close();
  });

  test('defaults to 1 adult, 0 children, 0 infants', () {
    expect(bloc.state.breakdown, const PassengerBreakdown());
    expect(bloc.state.canDecrementAdults, isFalse);
    expect(bloc.state.canIncrementAdults, isTrue);
    expect(bloc.state.canDecrementChildren, isFalse);
    expect(bloc.state.canIncrementChildren, isTrue);
    expect(bloc.state.canDecrementInfants, isFalse);
    expect(bloc.state.canIncrementInfants, isTrue);
  });

  test(
    'enforces Adults + Children <= 4 and allows Infants up to Adults',
    () async {
      bloc
        ..add(const PassengersAdultsIncremented()) // 2 adults
        ..add(const PassengersChildrenIncremented()) // 1 child
        ..add(const PassengersChildrenIncremented()) // 2 children -> 4 seats
        ..add(const PassengersChildrenIncremented()) // blocked!
        ..add(const PassengersAdultsIncremented()) // blocked!
        ..add(const PassengersInfantsIncremented()) // 1 infant
        ..add(const PassengersInfantsIncremented()) // 2 infants
        ..add(const PassengersInfantsIncremented()); // blocked (2 == 2 adults)

      await Future<void>.delayed(Duration.zero);

      expect(
        bloc.state.breakdown,
        const PassengerBreakdown(adults: 2, children: 2, infants: 2),
      );
      expect(bloc.state.breakdown.seatCount, 4);
      expect(bloc.state.breakdown.totalCount, 6);
      expect(bloc.state.breakdown.isValid, isTrue);
      expect(bloc.state.canIncrementAdults, isFalse);
      expect(bloc.state.canIncrementChildren, isFalse);
      expect(bloc.state.canIncrementInfants, isFalse);
    },
  );

  test(
    'decrementing adults clamps infants so infants never exceed adults',
    () async {
      bloc.add(
        const PassengersStarted(
          PassengerBreakdown(adults: 2, children: 0, infants: 2),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      bloc.add(const PassengersAdultsDecremented());
      await Future<void>.delayed(Duration.zero);

      expect(
        bloc.state.breakdown,
        const PassengerBreakdown(adults: 1, children: 0, infants: 1),
      );
      expect(bloc.state.breakdown.isValid, isTrue);
    },
  );
}
