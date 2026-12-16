import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_fare_summary.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

enum BookingReviewStatus {
  initial,
  loading,
  loaded,
  readyForPayment,
  holdExpired,
  requiresSeatSelection,
  failure,
}

/// Immutable display snapshot for one seat-occupying passenger on Booking Review.
class BookingReviewPassengerItem extends Equatable {
  const BookingReviewPassengerItem({
    required this.passengerGroupIndex,
    required this.passengerType,
    required this.fullName,
    required this.mobile,
    this.email,
    this.savedPassengerId,
    required this.leg1SeatId,
    required this.leg1SeatNumber,
    this.leg2SeatId,
    this.leg2SeatNumber,
  });

  final int passengerGroupIndex;
  final BookingPassengerType passengerType;
  final String fullName;
  final String mobile;
  final String? email;
  final String? savedPassengerId;
  final String leg1SeatId;
  final String leg1SeatNumber;
  final String? leg2SeatId;
  final String? leg2SeatNumber;

  @override
  List<Object?> get props => <Object?>[
    passengerGroupIndex,
    passengerType,
    fullName,
    mobile,
    email,
    savedPassengerId,
    leg1SeatId,
    leg1SeatNumber,
    leg2SeatId,
    leg2SeatNumber,
  ];
}

class BookingReviewState extends Equatable {
  const BookingReviewState({
    this.status = BookingReviewStatus.initial,
    this.args,
    this.languageCode = 'en',
    this.isConnecting = false,
    this.leg1Trip,
    this.leg2Trip,
    this.connectionDetails,
    this.passengerBreakdown = const PassengerBreakdown(),
    this.passengers = const <BookingReviewPassengerItem>[],
    this.fareSummary,
    this.isAuthenticated = false,
    this.activeHoldExpiry,
    this.remainingHoldSeconds = 0,
    this.isSubmitting = false,
    this.bannerFailure,
    this.fatalFailure,
  });

  final BookingReviewStatus status;
  final BookingReviewArgs? args;
  final String languageCode;
  final bool isConnecting;
  final TripDetailsEntity? leg1Trip;
  final TripDetailsEntity? leg2Trip;
  final ConnectionDetailsEntity? connectionDetails;
  final PassengerBreakdown passengerBreakdown;
  final List<BookingReviewPassengerItem> passengers;
  final BookingFareSummary? fareSummary;
  final bool isAuthenticated;
  final DateTime? activeHoldExpiry;
  final int remainingHoldSeconds;
  final bool isSubmitting;
  final Failure? bannerFailure;
  final Failure? fatalFailure;

  int get seatCount => passengerBreakdown.seatCount;
  int get infantCount => passengerBreakdown.infants;
  bool get hasActiveHold => activeHoldExpiry != null && remainingHoldSeconds > 0;

  List<String> get leg1SeatNumbers => passengers
      .map((BookingReviewPassengerItem p) => p.leg1SeatNumber)
      .toList(growable: false);

  List<String> get leg2SeatNumbers => isConnecting
      ? passengers
            .map((BookingReviewPassengerItem p) => p.leg2SeatNumber)
            .whereType<String>()
            .toList(growable: false)
      : const <String>[];

  Map<String, List<String>> get seatsByTrip {
    final leg1Id = args?.leg1TripId.trim() ?? '';
    if (leg1Id.isEmpty || args == null || args!.leg1SelectedSeatIds.isEmpty) {
      return const <String, List<String>>{};
    }
    final map = <String, List<String>>{leg1Id: args!.leg1SelectedSeatIds};
    final leg2Id = args!.leg2TripId?.trim() ?? '';
    if (isConnecting &&
        leg2Id.isNotEmpty &&
        args!.leg2SelectedSeatIds.isNotEmpty) {
      map[leg2Id] = args!.leg2SelectedSeatIds;
    }
    return Map<String, List<String>>.unmodifiable(map);
  }

  BookingReviewState copyWith({
    BookingReviewStatus? status,
    BookingReviewArgs? Function()? args,
    String? languageCode,
    bool? isConnecting,
    TripDetailsEntity? Function()? leg1Trip,
    TripDetailsEntity? Function()? leg2Trip,
    ConnectionDetailsEntity? Function()? connectionDetails,
    PassengerBreakdown? passengerBreakdown,
    List<BookingReviewPassengerItem>? passengers,
    BookingFareSummary? Function()? fareSummary,
    bool? isAuthenticated,
    DateTime? Function()? activeHoldExpiry,
    int? remainingHoldSeconds,
    bool? isSubmitting,
    Failure? Function()? bannerFailure,
    Failure? Function()? fatalFailure,
  }) {
    return BookingReviewState(
      status: status ?? this.status,
      args: args != null ? args() : this.args,
      languageCode: languageCode ?? this.languageCode,
      isConnecting: isConnecting ?? this.isConnecting,
      leg1Trip: leg1Trip != null ? leg1Trip() : this.leg1Trip,
      leg2Trip: leg2Trip != null ? leg2Trip() : this.leg2Trip,
      connectionDetails: connectionDetails != null
          ? connectionDetails()
          : this.connectionDetails,
      passengerBreakdown: passengerBreakdown ?? this.passengerBreakdown,
      passengers: passengers ?? this.passengers,
      fareSummary: fareSummary != null ? fareSummary() : this.fareSummary,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      activeHoldExpiry: activeHoldExpiry != null
          ? activeHoldExpiry()
          : this.activeHoldExpiry,
      remainingHoldSeconds: remainingHoldSeconds ?? this.remainingHoldSeconds,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      bannerFailure: bannerFailure != null
          ? bannerFailure()
          : this.bannerFailure,
      fatalFailure: fatalFailure != null ? fatalFailure() : this.fatalFailure,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    args,
    languageCode,
    isConnecting,
    leg1Trip,
    leg2Trip,
    connectionDetails,
    passengerBreakdown,
    passengers,
    fareSummary,
    isAuthenticated,
    activeHoldExpiry,
    remainingHoldSeconds,
    isSubmitting,
    bannerFailure,
    fatalFailure,
  ];
}
