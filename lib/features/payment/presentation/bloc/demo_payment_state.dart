import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_fare_summary.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_args.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

enum DemoPaymentViewStatus {
  initial,
  loading,
  ready,
  processing,
  confirmed,
  failed,
  cancelled,
  holdExpired,
  requiresSeatSelection,
  failure,
}

class DemoPaymentState extends Equatable {
  const DemoPaymentState({
    this.status = DemoPaymentViewStatus.initial,
    this.args,
    this.languageCode = AppConstants.defaultLanguageCode,
    this.bookingId,
    this.bookingNumber,
    this.currentIdempotencyKey,
    this.selectedMethod = DemoPaymentMethod.mobileBanking,
    this.selectedOutcome = DemoPaymentOutcome.success,
    this.isConnecting = false,
    this.isAuthenticated = false,
    this.passengerBreakdown,
    this.leg1Trip,
    this.leg2Trip,
    this.connectionDetails,
    this.leg1SeatNumbers = const <String>[],
    this.leg2SeatNumbers = const <String>[],
    this.fareSummary,
    this.activeHoldExpiry,
    this.remainingHoldSeconds = 0,
    this.result,
    this.bannerFailure,
    this.fatalFailure,
  });

  final DemoPaymentViewStatus status;
  final DemoPaymentArgs? args;
  final String languageCode;
  final String? bookingId;
  final String? bookingNumber;
  final String? currentIdempotencyKey;
  final DemoPaymentMethod selectedMethod;
  final DemoPaymentOutcome selectedOutcome;
  final bool isConnecting;
  final bool isAuthenticated;
  final PassengerBreakdown? passengerBreakdown;
  final TripDetailsEntity? leg1Trip;
  final TripDetailsEntity? leg2Trip;
  final ConnectionDetailsEntity? connectionDetails;
  final List<String> leg1SeatNumbers;
  final List<String> leg2SeatNumbers;
  final BookingFareSummary? fareSummary;
  final DateTime? activeHoldExpiry;
  final int remainingHoldSeconds;
  final DemoPaymentResult? result;
  final Failure? bannerFailure;
  final Failure? fatalFailure;

  bool get isProcessing => status == DemoPaymentViewStatus.processing;
  bool get hasActiveHold =>
      activeHoldExpiry != null && remainingHoldSeconds > 0;
  bool get canSubmit =>
      status == DemoPaymentViewStatus.ready &&
      hasActiveHold &&
      fareSummary != null &&
      bookingId != null &&
      currentIdempotencyKey != null;

  DemoPaymentState copyWith({
    DemoPaymentViewStatus? status,
    DemoPaymentArgs? Function()? args,
    String? languageCode,
    String? Function()? bookingId,
    String? Function()? bookingNumber,
    String? Function()? currentIdempotencyKey,
    DemoPaymentMethod? selectedMethod,
    DemoPaymentOutcome? selectedOutcome,
    bool? isConnecting,
    bool? isAuthenticated,
    PassengerBreakdown? Function()? passengerBreakdown,
    TripDetailsEntity? Function()? leg1Trip,
    TripDetailsEntity? Function()? leg2Trip,
    ConnectionDetailsEntity? Function()? connectionDetails,
    List<String>? leg1SeatNumbers,
    List<String>? leg2SeatNumbers,
    BookingFareSummary? Function()? fareSummary,
    DateTime? Function()? activeHoldExpiry,
    int? remainingHoldSeconds,
    DemoPaymentResult? Function()? result,
    Failure? Function()? bannerFailure,
    Failure? Function()? fatalFailure,
  }) {
    return DemoPaymentState(
      status: status ?? this.status,
      args: args != null ? args() : this.args,
      languageCode: languageCode ?? this.languageCode,
      bookingId: bookingId != null ? bookingId() : this.bookingId,
      bookingNumber: bookingNumber != null
          ? bookingNumber()
          : this.bookingNumber,
      currentIdempotencyKey: currentIdempotencyKey != null
          ? currentIdempotencyKey()
          : this.currentIdempotencyKey,
      selectedMethod: selectedMethod ?? this.selectedMethod,
      selectedOutcome: selectedOutcome ?? this.selectedOutcome,
      isConnecting: isConnecting ?? this.isConnecting,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      passengerBreakdown: passengerBreakdown != null
          ? passengerBreakdown()
          : this.passengerBreakdown,
      leg1Trip: leg1Trip != null ? leg1Trip() : this.leg1Trip,
      leg2Trip: leg2Trip != null ? leg2Trip() : this.leg2Trip,
      connectionDetails: connectionDetails != null
          ? connectionDetails()
          : this.connectionDetails,
      leg1SeatNumbers: leg1SeatNumbers ?? this.leg1SeatNumbers,
      leg2SeatNumbers: leg2SeatNumbers ?? this.leg2SeatNumbers,
      fareSummary: fareSummary != null ? fareSummary() : this.fareSummary,
      activeHoldExpiry: activeHoldExpiry != null
          ? activeHoldExpiry()
          : this.activeHoldExpiry,
      remainingHoldSeconds: remainingHoldSeconds ?? this.remainingHoldSeconds,
      result: result != null ? result() : this.result,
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
    bookingId,
    bookingNumber,
    currentIdempotencyKey,
    selectedMethod,
    selectedOutcome,
    isConnecting,
    isAuthenticated,
    passengerBreakdown,
    leg1Trip,
    leg2Trip,
    connectionDetails,
    leg1SeatNumbers,
    leg2SeatNumbers,
    fareSummary,
    activeHoldExpiry,
    remainingHoldSeconds,
    result,
    bannerFailure,
    fatalFailure,
  ];
}
