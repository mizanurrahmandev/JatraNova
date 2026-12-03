import 'package:equatable/equatable.dart';

/// Typed presentation events for Saved Passengers state management.
///
/// Events intentionally never carry a user ID; authenticated ownership is
/// resolved strictly inside Domain use cases via session state.
abstract class SavedPassengersEvent extends Equatable {
  const SavedPassengersEvent();

  @override
  List<Object?> get props => <Object?>[];
}

/// Loads all saved passengers owned by the currently signed-in user.
class SavedPassengersLoadRequested extends SavedPassengersEvent {
  const SavedPassengersLoadRequested();
}

/// Refreshes the saved passenger list for the currently signed-in user.
class SavedPassengersRefreshRequested extends SavedPassengersEvent {
  const SavedPassengersRefreshRequested();
}

/// Loads a single saved passenger owned by the currently signed-in user.
class SavedPassengerByIdRequested extends SavedPassengersEvent {
  const SavedPassengerByIdRequested(this.passengerId);

  final String passengerId;

  @override
  List<Object?> get props => <Object?>[passengerId];
}

/// Adds a new saved Friend or Family passenger for the signed-in user.
class SavedPassengerAddRequested extends SavedPassengersEvent {
  const SavedPassengerAddRequested({
    required this.fullName,
    this.displayName,
    required this.mobile,
    this.email,
    this.relationshipLabel,
  });

  final String fullName;
  final String? displayName;
  final String mobile;
  final String? email;
  final String? relationshipLabel;

  @override
  List<Object?> get props => <Object?>[
    fullName,
    displayName,
    mobile,
    email,
    relationshipLabel,
  ];
}

/// Updates an existing saved Friend or Family passenger owned by the user.
class SavedPassengerUpdateRequested extends SavedPassengersEvent {
  const SavedPassengerUpdateRequested({
    required this.id,
    required this.fullName,
    this.displayName,
    required this.mobile,
    this.email,
    this.relationshipLabel,
  });

  final String id;
  final String fullName;
  final String? displayName;
  final String mobile;
  final String? email;
  final String? relationshipLabel;

  @override
  List<Object?> get props => <Object?>[
    id,
    fullName,
    displayName,
    mobile,
    email,
    relationshipLabel,
  ];
}

/// Deletes a saved passenger owned by the signed-in user.
class SavedPassengerDeleteRequested extends SavedPassengersEvent {
  const SavedPassengerDeleteRequested(this.passengerId);

  final String passengerId;

  @override
  List<Object?> get props => <Object?>[passengerId];
}
