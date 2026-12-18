import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';

abstract class PassengerInfoEvent extends Equatable {
  const PassengerInfoEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Initializes Passenger Information from [args], restoring persisted draft data
/// when `args.restoreFromDraft` is true and verifying authoritative SQLite holds.
class PassengerInfoStarted extends PassengerInfoEvent {
  const PassengerInfoStarted(this.args, {this.languageCode = 'en'});

  final PassengerInfoArgs args;
  final String languageCode;

  @override
  List<Object?> get props => <Object?>[args, languageCode];
}

/// Explicitly restores the persisted booking draft and revalidates its SQLite
/// holds, journey metadata, and session ownership context.
class PassengerInfoDraftRestoreRequested extends PassengerInfoEvent {
  const PassengerInfoDraftRestoreRequested({this.languageCode = 'en'});

  final String languageCode;

  @override
  List<Object?> get props => <Object?>[languageCode];
}

/// Updates editable manual passenger fields for a guest booking slot (`1..N`).
class PassengerInfoGuestFieldChanged extends PassengerInfoEvent {
  const PassengerInfoGuestFieldChanged({
    required this.passengerGroupIndex,
    this.fullName,
    this.mobile,
    this.email,
  });

  final int passengerGroupIndex;
  final String? fullName;
  final String? mobile;
  final String? email;

  @override
  List<Object?> get props => <Object?>[
    passengerGroupIndex,
    fullName,
    mobile,
    email,
  ];
}

/// Assigns an owned Saved Passenger profile to an authenticated additional slot
/// (`2..N`).
class PassengerInfoSavedPassengerSelected extends PassengerInfoEvent {
  const PassengerInfoSavedPassengerSelected({
    required this.passengerGroupIndex,
    required this.savedPassengerId,
  });

  final int passengerGroupIndex;
  final String savedPassengerId;

  @override
  List<Object?> get props => <Object?>[passengerGroupIndex, savedPassengerId];
}

/// Reloads owned Saved Passenger profiles when signed in (for example, after
/// returning from adding or editing a Friend/Family profile).
class PassengerInfoSavedPassengersReloadRequested extends PassengerInfoEvent {
  const PassengerInfoSavedPassengersReloadRequested();
}

/// Clears a selected Saved Passenger on an authenticated additional slot (`2..N`)
/// or clears manual input fields on a guest slot (`1..N`).
class PassengerInfoSlotCleared extends PassengerInfoEvent {
  const PassengerInfoSlotCleared(this.passengerGroupIndex);

  final int passengerGroupIndex;

  @override
  List<Object?> get props => <Object?>[passengerGroupIndex];
}

/// Validates all passenger slots against [PassengerInfoValidator] and verifies
/// authoritative SQLite seat holds before advancing to Demo Payment or optional
/// Booking Review.
class PassengerInfoContinueRequested extends PassengerInfoEvent {
  const PassengerInfoContinueRequested({
    this.destination = PassengerInfoNextDestination.payment,
  });

  final PassengerInfoNextDestination destination;

  @override
  List<Object?> get props => <Object?>[destination];
}

/// Handles app-wide [SessionBloc] authentication state transitions during
/// Passenger Information checkout.
class PassengerInfoSessionChanged extends PassengerInfoEvent {
  const PassengerInfoSessionChanged(this.sessionState);

  final SessionState sessionState;

  @override
  List<Object?> get props => <Object?>[sessionState];
}

/// Recomputes remaining hold duration from SQLite's authoritative `hold_expiry`.
class PassengerInfoHoldTicked extends PassengerInfoEvent {
  const PassengerInfoHoldTicked();
}

/// Immediately recomputes remaining hold duration from [IBookingClock] and
/// revalidates authoritative SQLite seat holds (e.g., on `AppLifecycleState.resumed`).
class PassengerInfoHoldRefreshRequested extends PassengerInfoEvent {
  const PassengerInfoHoldRefreshRequested();
}

/// Marks the active seat hold as expired while preserving draft passenger inputs.
class PassengerInfoHoldExpired extends PassengerInfoEvent {
  const PassengerInfoHoldExpired();
}
