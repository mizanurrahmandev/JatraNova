import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

/// Supported journey shapes for persistent checkout drafts.
enum BookingJourneyType { direct, connecting }

/// Serializable checkout ownership snapshot stored inside [BookingDraftEntity]
/// (`Phase 2.4C Decisions 1 & 2`).
///
/// Enforces strict mutual exclusion between authenticated `userId` and
/// persistent `guestSessionId`.
class BookingDraftOwnerContext extends Equatable {
  const BookingDraftOwnerContext.authenticated(String this.userId)
    : ownerKind = SeatHoldOwnerKind.authenticated,
      guestSessionId = null;

  const BookingDraftOwnerContext.guest(String this.guestSessionId)
    : ownerKind = SeatHoldOwnerKind.guest,
      userId = null;

  factory BookingDraftOwnerContext.fromSeatHoldOwner(SeatHoldOwner owner) {
    if (owner.isAuthenticated && owner.userId != null) {
      return BookingDraftOwnerContext.authenticated(owner.userId!);
    }
    if (owner.isGuest && owner.guestSessionId != null) {
      return BookingDraftOwnerContext.guest(owner.guestSessionId!);
    }
    throw ArgumentError('SeatHoldOwner must have a valid owner identifier.');
  }

  final SeatHoldOwnerKind ownerKind;
  final String? userId;
  final String? guestSessionId;

  bool get isAuthenticated => ownerKind == SeatHoldOwnerKind.authenticated;
  bool get isGuest => ownerKind == SeatHoldOwnerKind.guest;

  SeatHoldOwner? toSeatHoldOwner() {
    if (isAuthenticated) {
      final trimmed = userId?.trim();
      if (trimmed == null || trimmed.isEmpty) {
        return null;
      }
      return SeatHoldOwner.authenticated(trimmed);
    }
    final trimmed = guestSessionId?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return SeatHoldOwner.guest(trimmed);
  }

  @override
  List<Object?> get props => <Object?>[ownerKind, userId, guestSessionId];
}

/// Passenger details for a single seat-occupying slot (`1..seatCount`).
///
/// Infants do not occupy seats and never produce entries here (`BK-01`).
/// Legal identity uses [fullName] rather than `displayName`.
class BookingDraftPassengerEntity extends Equatable {
  const BookingDraftPassengerEntity({
    required this.passengerGroupIndex,
    required this.fullName,
    required this.mobile,
    this.email,
    this.savedPassengerId,
  });

  final int passengerGroupIndex;
  final String fullName;
  final String mobile;
  final String? email;
  final String? savedPassengerId;

  BookingDraftPassengerEntity copyWith({
    int? passengerGroupIndex,
    String? fullName,
    String? mobile,
    String? Function()? email,
    String? Function()? savedPassengerId,
  }) {
    return BookingDraftPassengerEntity(
      passengerGroupIndex: passengerGroupIndex ?? this.passengerGroupIndex,
      fullName: fullName ?? this.fullName,
      mobile: mobile ?? this.mobile,
      email: email != null ? email() : this.email,
      savedPassengerId: savedPassengerId != null
          ? savedPassengerId()
          : this.savedPassengerId,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    passengerGroupIndex,
    fullName,
    mobile,
    email,
    savedPassengerId,
  ];
}

/// Persistent checkout draft (`Phase 2.4C Decision 1`, stored as JSON in
/// `SharedPreferences`).
///
/// **Security limitation (demo):** passenger identity and contact fields in
/// `SharedPreferences` are unencrypted at rest. Encryption keys, credential
/// hashes, and QR raw tokens are strictly prohibited here.
class BookingDraftEntity extends Equatable {
  const BookingDraftEntity({
    this.schemaVersion = currentSchemaVersion,
    required this.journeyType,
    required this.leg1TripId,
    this.leg2TripId,
    required this.passengerBreakdown,
    this.leg1SelectedSeatIds = const <String>[],
    this.leg2SelectedSeatIds = const <String>[],
    this.passengers = const <BookingDraftPassengerEntity>[],
    this.cachedHoldExpiry,
    this.ownerContext,
    required this.updatedAt,
  });

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final BookingJourneyType journeyType;
  final String leg1TripId;
  final String? leg2TripId;
  final PassengerBreakdown passengerBreakdown;
  final List<String> leg1SelectedSeatIds;
  final List<String> leg2SelectedSeatIds;
  final List<BookingDraftPassengerEntity> passengers;

  /// Cached UI metadata only; SQLite `trip_seats.hold_expiry` is authoritative.
  final DateTime? cachedHoldExpiry;

  final BookingDraftOwnerContext? ownerContext;
  final DateTime updatedAt;

  int get seatCount => passengerBreakdown.seatCount;
  int get infantCount => passengerBreakdown.infants;
  bool get isConnecting => journeyType == BookingJourneyType.connecting;
  bool get hasSelectedSeats =>
      leg1SelectedSeatIds.isNotEmpty || leg2SelectedSeatIds.isNotEmpty;

  bool get hasCompleteSeatSelectionForHolds {
    if (leg1SelectedSeatIds.length != seatCount) {
      return false;
    }
    if (isConnecting) {
      return leg2TripId != null &&
          leg2TripId!.trim().isNotEmpty &&
          leg2SelectedSeatIds.length == seatCount;
    }
    return leg2SelectedSeatIds.isEmpty;
  }

  Map<String, List<String>> get seatsByTrip {
    final result = <String, List<String>>{
      if (leg1SelectedSeatIds.isNotEmpty) leg1TripId: leg1SelectedSeatIds,
    };
    if (isConnecting &&
        leg2TripId != null &&
        leg2TripId!.trim().isNotEmpty &&
        leg2SelectedSeatIds.isNotEmpty) {
      result[leg2TripId!] = leg2SelectedSeatIds;
    }
    return Map<String, List<String>>.unmodifiable(result);
  }

  List<SeatHoldReleaseTarget> get tripReleaseTargets {
    final targets = <SeatHoldReleaseTarget>[
      if (leg1TripId.trim().isNotEmpty)
        SeatHoldReleaseTarget(tripId: leg1TripId.trim()),
    ];
    if (isConnecting && leg2TripId != null && leg2TripId!.trim().isNotEmpty) {
      targets.add(SeatHoldReleaseTarget(tripId: leg2TripId!.trim()));
    }
    return List<SeatHoldReleaseTarget>.unmodifiable(targets);
  }

  BookingDraftEntity copyWith({
    int? schemaVersion,
    BookingJourneyType? journeyType,
    String? leg1TripId,
    String? Function()? leg2TripId,
    PassengerBreakdown? passengerBreakdown,
    List<String>? leg1SelectedSeatIds,
    List<String>? leg2SelectedSeatIds,
    List<BookingDraftPassengerEntity>? passengers,
    DateTime? Function()? cachedHoldExpiry,
    BookingDraftOwnerContext? Function()? ownerContext,
    DateTime? updatedAt,
  }) {
    return BookingDraftEntity(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      journeyType: journeyType ?? this.journeyType,
      leg1TripId: leg1TripId ?? this.leg1TripId,
      leg2TripId: leg2TripId != null ? leg2TripId() : this.leg2TripId,
      passengerBreakdown: passengerBreakdown ?? this.passengerBreakdown,
      leg1SelectedSeatIds: leg1SelectedSeatIds ?? this.leg1SelectedSeatIds,
      leg2SelectedSeatIds: leg2SelectedSeatIds ?? this.leg2SelectedSeatIds,
      passengers: passengers ?? this.passengers,
      cachedHoldExpiry: cachedHoldExpiry != null
          ? cachedHoldExpiry()
          : this.cachedHoldExpiry,
      ownerContext: ownerContext != null ? ownerContext() : this.ownerContext,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Preserves journey details and passenger information while clearing all
  /// selected seats and cached hold expiry across all journey legs.
  BookingDraftEntity clearedSeatSelection({
    required DateTime updatedAt,
    BookingDraftOwnerContext? Function()? ownerContext,
    bool stripSavedPassengerIds = false,
  }) {
    final nextPassengers = stripSavedPassengerIds
        ? passengers
              .map(
                (BookingDraftPassengerEntity p) =>
                    p.copyWith(savedPassengerId: () => null),
              )
              .toList(growable: false)
        : passengers;

    return copyWith(
      leg1SelectedSeatIds: const <String>[],
      leg2SelectedSeatIds: const <String>[],
      passengers: nextPassengers,
      cachedHoldExpiry: () => null,
      ownerContext: ownerContext,
      updatedAt: updatedAt,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    schemaVersion,
    journeyType,
    leg1TripId,
    leg2TripId,
    passengerBreakdown,
    leg1SelectedSeatIds,
    leg2SelectedSeatIds,
    passengers,
    cachedHoldExpiry,
    ownerContext,
    updatedAt,
  ];
}

enum BookingDraftRestoreStatus {
  noDraft,
  restoredWithActiveHolds,
  restoredWithoutHolds,
  transitionedToGuestRequiresSeatSelection,
}

class BookingDraftRestoreResult extends Equatable {
  const BookingDraftRestoreResult({
    required this.status,
    this.draft,
    this.authoritativeHoldExpiry,
    this.holdValidationFailure,
    this.releasedPreviousHolds = true,
    this.releaseFailure,
  });

  const BookingDraftRestoreResult.noDraft()
    : status = BookingDraftRestoreStatus.noDraft,
      draft = null,
      authoritativeHoldExpiry = null,
      holdValidationFailure = null,
      releasedPreviousHolds = true,
      releaseFailure = null;

  final BookingDraftRestoreStatus status;
  final BookingDraftEntity? draft;
  final DateTime? authoritativeHoldExpiry;
  final Failure? holdValidationFailure;
  final bool releasedPreviousHolds;
  final Failure? releaseFailure;

  bool get hasValidHolds =>
      status == BookingDraftRestoreStatus.restoredWithActiveHolds &&
      authoritativeHoldExpiry != null &&
      draft != null &&
      draft!.hasCompleteSeatSelectionForHolds;

  @override
  List<Object?> get props => <Object?>[
    status,
    draft,
    authoritativeHoldExpiry,
    holdValidationFailure,
    releasedPreviousHolds,
    releaseFailure,
  ];
}

class AuthToGuestTransitionResult extends Equatable {
  const AuthToGuestTransitionResult({
    required this.draft,
    required this.guestOwner,
    required this.releasedAuthenticatedHolds,
    this.releaseFailure,
  });

  final BookingDraftEntity draft;
  final SeatHoldOwner guestOwner;
  final bool releasedAuthenticatedHolds;
  final Failure? releaseFailure;

  @override
  List<Object?> get props => <Object?>[
    draft,
    guestOwner,
    releasedAuthenticatedHolds,
    releaseFailure,
  ];
}
