import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';

/// Typed route arguments for Bus Details (`RoutePath.busDetails`).
class BusDetailsArgs extends Equatable {
  const BusDetailsArgs({required this.tripId, required this.criteria});

  final String tripId;
  final SearchCriteria criteria;

  @override
  List<Object?> get props => <Object?>[tripId, criteria];
}

/// Typed route arguments for Connection Details (`RoutePath.connectionDetails`).
class ConnectionDetailsArgs extends Equatable {
  const ConnectionDetailsArgs({
    required this.leg1TripId,
    required this.leg2TripId,
    required this.criteria,
  });

  final String leg1TripId;
  final String leg2TripId;
  final SearchCriteria criteria;

  @override
  List<Object?> get props => <Object?>[leg1TripId, leg2TripId, criteria];
}

/// Typed route arguments for Seat Selection (`RoutePath.seatSelection`).
class SeatSelectionArgs extends Equatable {
  const SeatSelectionArgs({
    required this.isConnecting,
    required this.leg1TripId,
    this.leg2TripId,
    required this.requiredSeatCount,
    this.infantCount = 0,
  });

  final bool isConnecting;
  final String leg1TripId;
  final String? leg2TripId;
  final int requiredSeatCount;
  final int infantCount;

  @override
  List<Object?> get props => <Object?>[
    isConnecting,
    leg1TripId,
    leg2TripId,
    requiredSeatCount,
    infantCount,
  ];
}
