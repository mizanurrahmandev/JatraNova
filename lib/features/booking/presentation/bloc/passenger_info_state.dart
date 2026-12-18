import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/authentication/domain/entities/user_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

enum PassengerInfoStatus {
  initial,
  loading,
  loaded,
  validated,
  holdExpired,
  requiresSeatSelection,
  failure,
}

/// Destination selected when Passenger Details finishes validation.
enum PassengerInfoNextDestination { payment, review }

/// Read-only passenger classification derived strictly from the preserved
/// Search [PassengerBreakdown] (`BK-01`).
enum BookingPassengerType { adult, child }

/// Immutable representation of a single seat-occupying passenger slot (`1..4`).
class PassengerSlotState extends Equatable {
  const PassengerSlotState({
    required this.passengerGroupIndex,
    required this.passengerType,
    required this.isReadOnly,
    this.fullName = '',
    this.mobile = '',
    this.email,
    this.savedPassengerId,
    this.isDraftSnapshot = false,
    required this.leg1SeatId,
    required this.leg1SeatNumber,
    this.leg2SeatId,
    this.leg2SeatNumber,
  });

  final int passengerGroupIndex;
  final BookingPassengerType passengerType;
  final bool isReadOnly;
  final String fullName;
  final String mobile;
  final String? email;
  final String? savedPassengerId;

  /// True when this slot preserves a previously captured draft snapshot whose
  /// referenced Saved Passenger may have been edited after draft creation.
  final bool isDraftSnapshot;

  final String leg1SeatId;
  final String leg1SeatNumber;
  final String? leg2SeatId;
  final String? leg2SeatNumber;

  bool get hasAssignedSavedPassenger =>
      savedPassengerId != null && savedPassengerId!.trim().isNotEmpty;

  BookingDraftPassengerEntity toDraftPassenger() {
    final trimmedEmail = email?.trim();
    final trimmedSavedId = savedPassengerId?.trim();
    return BookingDraftPassengerEntity(
      passengerGroupIndex: passengerGroupIndex,
      fullName: fullName,
      mobile: mobile,
      email: (trimmedEmail == null || trimmedEmail.isEmpty)
          ? null
          : trimmedEmail,
      savedPassengerId: (trimmedSavedId == null || trimmedSavedId.isEmpty)
          ? null
          : trimmedSavedId,
    );
  }

  PassengerSlotState copyWith({
    int? passengerGroupIndex,
    BookingPassengerType? passengerType,
    bool? isReadOnly,
    String? fullName,
    String? mobile,
    String? Function()? email,
    String? Function()? savedPassengerId,
    bool? isDraftSnapshot,
    String? leg1SeatId,
    String? leg1SeatNumber,
    String? Function()? leg2SeatId,
    String? Function()? leg2SeatNumber,
  }) {
    return PassengerSlotState(
      passengerGroupIndex: passengerGroupIndex ?? this.passengerGroupIndex,
      passengerType: passengerType ?? this.passengerType,
      isReadOnly: isReadOnly ?? this.isReadOnly,
      fullName: fullName ?? this.fullName,
      mobile: mobile ?? this.mobile,
      email: email != null ? email() : this.email,
      savedPassengerId: savedPassengerId != null
          ? savedPassengerId()
          : this.savedPassengerId,
      isDraftSnapshot: isDraftSnapshot ?? this.isDraftSnapshot,
      leg1SeatId: leg1SeatId ?? this.leg1SeatId,
      leg1SeatNumber: leg1SeatNumber ?? this.leg1SeatNumber,
      leg2SeatId: leg2SeatId != null ? leg2SeatId() : this.leg2SeatId,
      leg2SeatNumber: leg2SeatNumber != null
          ? leg2SeatNumber()
          : this.leg2SeatNumber,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    passengerGroupIndex,
    passengerType,
    isReadOnly,
    fullName,
    mobile,
    email,
    savedPassengerId,
    isDraftSnapshot,
    leg1SeatId,
    leg1SeatNumber,
    leg2SeatId,
    leg2SeatNumber,
  ];
}

class PassengerInfoState extends Equatable {
  const PassengerInfoState({
    this.status = PassengerInfoStatus.initial,
    this.args,
    this.languageCode = 'en',
    this.isConnecting = false,
    this.leg1TripId = '',
    this.leg2TripId,
    this.leg1Trip,
    this.leg2Trip,
    this.connectionDetails,
    this.passengerBreakdown = const PassengerBreakdown(),
    this.slots = const <PassengerSlotState>[],
    this.isAuthenticated = false,
    this.authenticatedUser,
    this.availableSavedPassengers = const <SavedPassengerEntity>[],
    this.slotErrors = const <int, Failure>{},
    this.submissionFailure,
    this.bannerFailure,
    this.fatalFailure,
    this.draftRestored = false,
    this.activeHoldExpiry,
    this.remainingHoldSeconds = 0,
    this.isSubmitting = false,
    this.validatedPassengers = const <BookingDraftPassengerEntity>[],
    this.validatedDestination = PassengerInfoNextDestination.payment,
  });

  final PassengerInfoStatus status;
  final PassengerInfoArgs? args;
  final String languageCode;
  final bool isConnecting;
  final String leg1TripId;
  final String? leg2TripId;
  final TripDetailsEntity? leg1Trip;
  final TripDetailsEntity? leg2Trip;
  final ConnectionDetailsEntity? connectionDetails;
  final PassengerBreakdown passengerBreakdown;
  final List<PassengerSlotState> slots;
  final bool isAuthenticated;
  final UserEntity? authenticatedUser;
  final List<SavedPassengerEntity> availableSavedPassengers;
  final Map<int, Failure> slotErrors;
  final Failure? submissionFailure;
  final Failure? bannerFailure;
  final Failure? fatalFailure;
  final bool draftRestored;
  final DateTime? activeHoldExpiry;
  final int remainingHoldSeconds;
  final bool isSubmitting;
  final List<BookingDraftPassengerEntity> validatedPassengers;
  final PassengerInfoNextDestination validatedDestination;

  int get seatCount => passengerBreakdown.seatCount;
  int get infantCount => passengerBreakdown.infants;
  bool get hasActiveHold => activeHoldExpiry != null && remainingHoldSeconds > 0;
  bool get isPassenger1ReadOnly => isAuthenticated && authenticatedUser != null;
  bool get isValidated =>
      status == PassengerInfoStatus.validated &&
      validatedPassengers.length == seatCount &&
      slotErrors.isEmpty &&
      submissionFailure == null;

  List<String> get leg1SelectedSeatIds => slots
      .map((PassengerSlotState s) => s.leg1SeatId)
      .where((String id) => id.isNotEmpty)
      .toList(growable: false);

  List<String> get leg2SelectedSeatIds => isConnecting
      ? slots
            .map((PassengerSlotState s) => s.leg2SeatId ?? '')
            .where((String id) => id.isNotEmpty)
            .toList(growable: false)
      : const <String>[];

  List<String> get leg1SelectedSeatNumbers => slots
      .map((PassengerSlotState s) => s.leg1SeatNumber)
      .where((String num) => num.isNotEmpty)
      .toList(growable: false);

  List<String> get leg2SelectedSeatNumbers => isConnecting
      ? slots
            .map((PassengerSlotState s) => s.leg2SeatNumber ?? '')
            .where((String num) => num.isNotEmpty)
            .toList(growable: false)
      : const <String>[];

  Map<String, List<String>> get seatsByTrip {
    final result = <String, List<String>>{
      if (leg1TripId.trim().isNotEmpty && leg1SelectedSeatIds.isNotEmpty)
        leg1TripId.trim(): leg1SelectedSeatIds,
    };
    if (isConnecting &&
        leg2TripId != null &&
        leg2TripId!.trim().isNotEmpty &&
        leg2SelectedSeatIds.isNotEmpty) {
      result[leg2TripId!.trim()] = leg2SelectedSeatIds;
    }
    return Map<String, List<String>>.unmodifiable(result);
  }

  PassengerInfoState copyWith({
    PassengerInfoStatus? status,
    PassengerInfoArgs? Function()? args,
    String? languageCode,
    bool? isConnecting,
    String? leg1TripId,
    String? Function()? leg2TripId,
    TripDetailsEntity? Function()? leg1Trip,
    TripDetailsEntity? Function()? leg2Trip,
    ConnectionDetailsEntity? Function()? connectionDetails,
    PassengerBreakdown? passengerBreakdown,
    List<PassengerSlotState>? slots,
    bool? isAuthenticated,
    UserEntity? Function()? authenticatedUser,
    List<SavedPassengerEntity>? availableSavedPassengers,
    Map<int, Failure>? slotErrors,
    Failure? Function()? submissionFailure,
    Failure? Function()? bannerFailure,
    Failure? Function()? fatalFailure,
    bool? draftRestored,
    DateTime? Function()? activeHoldExpiry,
    int? remainingHoldSeconds,
    bool? isSubmitting,
    List<BookingDraftPassengerEntity>? validatedPassengers,
    PassengerInfoNextDestination? validatedDestination,
  }) {
    return PassengerInfoState(
      status: status ?? this.status,
      args: args != null ? args() : this.args,
      languageCode: languageCode ?? this.languageCode,
      isConnecting: isConnecting ?? this.isConnecting,
      leg1TripId: leg1TripId ?? this.leg1TripId,
      leg2TripId: leg2TripId != null ? leg2TripId() : this.leg2TripId,
      leg1Trip: leg1Trip != null ? leg1Trip() : this.leg1Trip,
      leg2Trip: leg2Trip != null ? leg2Trip() : this.leg2Trip,
      connectionDetails: connectionDetails != null
          ? connectionDetails()
          : this.connectionDetails,
      passengerBreakdown: passengerBreakdown ?? this.passengerBreakdown,
      slots: slots ?? this.slots,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      authenticatedUser: authenticatedUser != null
          ? authenticatedUser()
          : this.authenticatedUser,
      availableSavedPassengers:
          availableSavedPassengers ?? this.availableSavedPassengers,
      slotErrors: slotErrors ?? this.slotErrors,
      submissionFailure: submissionFailure != null
          ? submissionFailure()
          : this.submissionFailure,
      bannerFailure: bannerFailure != null
          ? bannerFailure()
          : this.bannerFailure,
      fatalFailure: fatalFailure != null ? fatalFailure() : this.fatalFailure,
      draftRestored: draftRestored ?? this.draftRestored,
      activeHoldExpiry: activeHoldExpiry != null
          ? activeHoldExpiry()
          : this.activeHoldExpiry,
      remainingHoldSeconds: remainingHoldSeconds ?? this.remainingHoldSeconds,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      validatedPassengers: validatedPassengers ?? this.validatedPassengers,
      validatedDestination: validatedDestination ?? this.validatedDestination,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    args,
    languageCode,
    isConnecting,
    leg1TripId,
    leg2TripId,
    leg1Trip,
    leg2Trip,
    connectionDetails,
    passengerBreakdown,
    slots,
    isAuthenticated,
    authenticatedUser,
    availableSavedPassengers,
    slotErrors,
    submissionFailure,
    bannerFailure,
    fatalFailure,
    draftRestored,
    activeHoldExpiry,
    remainingHoldSeconds,
    isSubmitting,
    validatedPassengers,
    validatedDestination,
  ];
}
