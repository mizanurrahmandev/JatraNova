import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/presentation/bloc/passengers_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/passengers_state.dart';

/// Manages Adults, Children, and Infants counters using [PassengerSeatPolicy].
@injectable
class PassengersBloc extends Bloc<PassengersEvent, PassengersState> {
  PassengersBloc() : super(const PassengersState()) {
    on<PassengersStarted>(_onStarted);
    on<PassengersAdultsIncremented>(_onAdultsIncremented);
    on<PassengersAdultsDecremented>(_onAdultsDecremented);
    on<PassengersChildrenIncremented>(_onChildrenIncremented);
    on<PassengersChildrenDecremented>(_onChildrenDecremented);
    on<PassengersInfantsIncremented>(_onInfantsIncremented);
    on<PassengersInfantsDecremented>(_onInfantsDecremented);
  }

  void _onStarted(PassengersStarted event, Emitter<PassengersState> emit) {
    final initial = event.initialBreakdown.isValid
        ? event.initialBreakdown
        : const PassengerBreakdown();
    emit(PassengersState(breakdown: initial));
  }

  void _onAdultsIncremented(
    PassengersAdultsIncremented event,
    Emitter<PassengersState> emit,
  ) {
    if (!state.canIncrementAdults) {
      return;
    }
    emit(
      state.copyWith(
        breakdown: state.breakdown.copyWith(adults: state.breakdown.adults + 1),
      ),
    );
  }

  void _onAdultsDecremented(
    PassengersAdultsDecremented event,
    Emitter<PassengersState> emit,
  ) {
    if (!state.canDecrementAdults) {
      return;
    }
    final nextAdults = state.breakdown.adults - 1;
    final nextInfants = state.breakdown.infants > nextAdults
        ? nextAdults
        : state.breakdown.infants;
    emit(
      state.copyWith(
        breakdown: state.breakdown.copyWith(
          adults: nextAdults,
          infants: nextInfants,
        ),
      ),
    );
  }

  void _onChildrenIncremented(
    PassengersChildrenIncremented event,
    Emitter<PassengersState> emit,
  ) {
    if (!state.canIncrementChildren) {
      return;
    }
    emit(
      state.copyWith(
        breakdown: state.breakdown.copyWith(
          children: state.breakdown.children + 1,
        ),
      ),
    );
  }

  void _onChildrenDecremented(
    PassengersChildrenDecremented event,
    Emitter<PassengersState> emit,
  ) {
    if (!state.canDecrementChildren) {
      return;
    }
    emit(
      state.copyWith(
        breakdown: state.breakdown.copyWith(
          children: state.breakdown.children - 1,
        ),
      ),
    );
  }

  void _onInfantsIncremented(
    PassengersInfantsIncremented event,
    Emitter<PassengersState> emit,
  ) {
    if (!state.canIncrementInfants) {
      return;
    }
    emit(
      state.copyWith(
        breakdown: state.breakdown.copyWith(
          infants: state.breakdown.infants + 1,
        ),
      ),
    );
  }

  void _onInfantsDecremented(
    PassengersInfantsDecremented event,
    Emitter<PassengersState> emit,
  ) {
    if (!state.canDecrementInfants) {
      return;
    }
    emit(
      state.copyWith(
        breakdown: state.breakdown.copyWith(
          infants: state.breakdown.infants - 1,
        ),
      ),
    );
  }
}
