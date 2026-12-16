import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

enum SeatSelectionStatus { initial, loading, loaded, holdConfirmed, failure }

class SeatSelectionState extends Equatable {
  const SeatSelectionState({
    this.status = SeatSelectionStatus.initial,
    this.isConnecting = false,
    this.leg1TripId = '',
    this.leg2TripId,
    this.requiredSeatCount = 1,
    this.infantCount = 0,
    this.passengerBreakdown,
    this.languageCode = 'en',
    this.leg1Trip,
    this.leg2Trip,
    this.connectionDetails,
    this.leg1Layout,
    this.leg2Layout,
    this.leg1SeatMap,
    this.leg2SeatMap,
    this.leg1SeatByCode = const <String, TripSeatEntity>{},
    this.leg2SeatByCode = const <String, TripSeatEntity>{},
    this.selectedLeg1SeatIds = const <String>[],
    this.selectedLeg2SeatIds = const <String>[],
    this.activeLegIndex = 0,
    this.leg1ActiveDeckIndex = 0,
    this.leg2ActiveDeckIndex = 0,
    this.isSubmitting = false,
    this.isRefreshing = false,
    this.activeHoldExpiry,
    this.remainingHoldSeconds = 0,
    this.inlineNoticeCode,
    this.holdReleasedNotice = false,
    this.bannerFailure,
    this.fatalFailure,
  });

  final SeatSelectionStatus status;
  final bool isConnecting;
  final String leg1TripId;
  final String? leg2TripId;
  final int requiredSeatCount;
  final int infantCount;
  final PassengerBreakdown? passengerBreakdown;
  final String languageCode;
  final TripDetailsEntity? leg1Trip;
  final TripDetailsEntity? leg2Trip;
  final ConnectionDetailsEntity? connectionDetails;
  final BusLayout? leg1Layout;
  final BusLayout? leg2Layout;
  final TripSeatMapEntity? leg1SeatMap;
  final TripSeatMapEntity? leg2SeatMap;
  final Map<String, TripSeatEntity> leg1SeatByCode;
  final Map<String, TripSeatEntity> leg2SeatByCode;
  final List<String> selectedLeg1SeatIds;
  final List<String> selectedLeg2SeatIds;
  final int activeLegIndex;
  final int leg1ActiveDeckIndex;
  final int leg2ActiveDeckIndex;
  final bool isSubmitting;
  final bool isRefreshing;
  final DateTime? activeHoldExpiry;
  final int remainingHoldSeconds;
  final String? inlineNoticeCode;
  final bool holdReleasedNotice;
  final Failure? bannerFailure;
  final Failure? fatalFailure;

  bool get isInitialLoading =>
      status == SeatSelectionStatus.initial ||
      status == SeatSelectionStatus.loading;

  bool get isSelectionComplete => isConnecting
      ? selectedLeg1SeatIds.length == requiredSeatCount &&
            selectedLeg2SeatIds.length == requiredSeatCount
      : selectedLeg1SeatIds.length == requiredSeatCount;

  bool get hasActiveHold =>
      activeHoldExpiry != null && remainingHoldSeconds > 0;

  int get perPassengerFareMinor => isConnecting
      ? (connectionDetails?.totalFareMinor ?? 0)
      : (leg1Trip?.fareMinor ?? 0);

  int get estimatedTotalFareMinor => perPassengerFareMinor * requiredSeatCount;

  List<String> selectedSeatNumbersForLeg(int legIndex) {
    final ids = legIndex == 0 ? selectedLeg1SeatIds : selectedLeg2SeatIds;
    final map = legIndex == 0 ? leg1SeatMap : leg2SeatMap;
    if (map == null || ids.isEmpty) {
      return const <String>[];
    }
    final byId = <String, String>{
      for (final s in map.seats) s.id: s.seatNumber,
    };
    return ids
        .map((String id) => byId[id])
        .whereType<String>()
        .toList(growable: false);
  }

  SeatSelectionState copyWith({
    SeatSelectionStatus? status,
    bool? isConnecting,
    String? leg1TripId,
    String? Function()? leg2TripId,
    int? requiredSeatCount,
    int? infantCount,
    PassengerBreakdown? Function()? passengerBreakdown,
    String? languageCode,
    TripDetailsEntity? Function()? leg1Trip,
    TripDetailsEntity? Function()? leg2Trip,
    ConnectionDetailsEntity? Function()? connectionDetails,
    BusLayout? Function()? leg1Layout,
    BusLayout? Function()? leg2Layout,
    TripSeatMapEntity? Function()? leg1SeatMap,
    TripSeatMapEntity? Function()? leg2SeatMap,
    Map<String, TripSeatEntity>? leg1SeatByCode,
    Map<String, TripSeatEntity>? leg2SeatByCode,
    List<String>? selectedLeg1SeatIds,
    List<String>? selectedLeg2SeatIds,
    int? activeLegIndex,
    int? leg1ActiveDeckIndex,
    int? leg2ActiveDeckIndex,
    bool? isSubmitting,
    bool? isRefreshing,
    DateTime? Function()? activeHoldExpiry,
    int? remainingHoldSeconds,
    String? Function()? inlineNoticeCode,
    bool? holdReleasedNotice,
    Failure? Function()? bannerFailure,
    Failure? Function()? fatalFailure,
  }) {
    return SeatSelectionState(
      status: status ?? this.status,
      isConnecting: isConnecting ?? this.isConnecting,
      leg1TripId: leg1TripId ?? this.leg1TripId,
      leg2TripId: leg2TripId != null ? leg2TripId() : this.leg2TripId,
      requiredSeatCount: requiredSeatCount ?? this.requiredSeatCount,
      infantCount: infantCount ?? this.infantCount,
      passengerBreakdown: passengerBreakdown != null
          ? passengerBreakdown()
          : this.passengerBreakdown,
      languageCode: languageCode ?? this.languageCode,
      leg1Trip: leg1Trip != null ? leg1Trip() : this.leg1Trip,
      leg2Trip: leg2Trip != null ? leg2Trip() : this.leg2Trip,
      connectionDetails: connectionDetails != null
          ? connectionDetails()
          : this.connectionDetails,
      leg1Layout: leg1Layout != null ? leg1Layout() : this.leg1Layout,
      leg2Layout: leg2Layout != null ? leg2Layout() : this.leg2Layout,
      leg1SeatMap: leg1SeatMap != null ? leg1SeatMap() : this.leg1SeatMap,
      leg2SeatMap: leg2SeatMap != null ? leg2SeatMap() : this.leg2SeatMap,
      leg1SeatByCode: leg1SeatByCode ?? this.leg1SeatByCode,
      leg2SeatByCode: leg2SeatByCode ?? this.leg2SeatByCode,
      selectedLeg1SeatIds: selectedLeg1SeatIds ?? this.selectedLeg1SeatIds,
      selectedLeg2SeatIds: selectedLeg2SeatIds ?? this.selectedLeg2SeatIds,
      activeLegIndex: activeLegIndex ?? this.activeLegIndex,
      leg1ActiveDeckIndex: leg1ActiveDeckIndex ?? this.leg1ActiveDeckIndex,
      leg2ActiveDeckIndex: leg2ActiveDeckIndex ?? this.leg2ActiveDeckIndex,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      activeHoldExpiry: activeHoldExpiry != null
          ? activeHoldExpiry()
          : this.activeHoldExpiry,
      remainingHoldSeconds: remainingHoldSeconds ?? this.remainingHoldSeconds,
      inlineNoticeCode: inlineNoticeCode != null
          ? inlineNoticeCode()
          : this.inlineNoticeCode,
      holdReleasedNotice: holdReleasedNotice ?? this.holdReleasedNotice,
      bannerFailure: bannerFailure != null
          ? bannerFailure()
          : this.bannerFailure,
      fatalFailure: fatalFailure != null ? fatalFailure() : this.fatalFailure,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    isConnecting,
    leg1TripId,
    leg2TripId,
    requiredSeatCount,
    infantCount,
    passengerBreakdown,
    languageCode,
    leg1Trip,
    leg2Trip,
    connectionDetails,
    leg1Layout,
    leg2Layout,
    leg1SeatMap,
    leg2SeatMap,
    leg1SeatByCode,
    leg2SeatByCode,
    selectedLeg1SeatIds,
    selectedLeg2SeatIds,
    activeLegIndex,
    leg1ActiveDeckIndex,
    leg2ActiveDeckIndex,
    isSubmitting,
    isRefreshing,
    activeHoldExpiry,
    remainingHoldSeconds,
    inlineNoticeCode,
    holdReleasedNotice,
    bannerFailure,
    fatalFailure,
  ];
}
