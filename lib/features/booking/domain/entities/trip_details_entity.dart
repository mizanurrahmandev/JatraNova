import 'package:equatable/equatable.dart';

/// Cancellation refund percentages parsed from `bus_operators.cancellation_policy_json`.
class CancellationPolicyEntity extends Equatable {
  const CancellationPolicyEntity({
    required this.gte24HoursPercent,
    required this.gte6HoursPercent,
    required this.lt6HoursPercent,
  });

  final int gte24HoursPercent;
  final int gte6HoursPercent;
  final int lt6HoursPercent;

  @override
  List<Object?> get props => <Object?>[
    gte24HoursPercent,
    gte6HoursPercent,
    lt6HoursPercent,
  ];
}

/// Bus operator metadata and Ticket Exchange / cancellation policy details.
class TripOperatorEntity extends Equatable {
  const TripOperatorEntity({
    required this.id,
    required this.name,
    this.logoPath,
    required this.isVerified,
    required this.allowsExchange,
    required this.exchangeCutoffMinutes,
    required this.cancellationPolicy,
  });

  final String id;
  final String name;
  final String? logoPath;
  final bool isVerified;
  final bool allowsExchange;
  final int exchangeCutoffMinutes;
  final CancellationPolicyEntity cancellationPolicy;

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    logoPath,
    isVerified,
    allowsExchange,
    exchangeCutoffMinutes,
    cancellationPolicy,
  ];
}

/// Endpoint summary combining city stop info with the trip's localized
/// boarding or drop-off point.
class TripStopPointEntity extends Equatable {
  const TripStopPointEntity({
    required this.stopId,
    required this.cityCode,
    required this.cityName,
    required this.terminalPoint,
  });

  final String stopId;
  final String cityCode;
  final String cityName;
  final String terminalPoint;

  @override
  List<Object?> get props => <Object?>[
    stopId,
    cityCode,
    cityName,
    terminalPoint,
  ];
}

/// Full point-to-point trip and policy details for Bus Details & Seat Selection.
///
/// Money values ([fareMinor]) are represented as integer poisha (100 poisha = ৳1).
class TripDetailsEntity extends Equatable {
  const TripDetailsEntity({
    required this.tripId,
    required this.routeId,
    required this.operator,
    required this.busName,
    required this.busType,
    required this.origin,
    required this.destination,
    required this.departureAt,
    required this.arrivalAt,
    required this.facilities,
    required this.fareMinor,
    required this.totalSeats,
    required this.availableSeats,
  });

  final String tripId;
  final String routeId;
  final TripOperatorEntity operator;
  final String busName;
  final String busType;
  final TripStopPointEntity origin;
  final TripStopPointEntity destination;
  final DateTime departureAt;
  final DateTime arrivalAt;
  final List<String> facilities;
  final int fareMinor;
  final int totalSeats;
  final int availableSeats;

  Duration get duration => arrivalAt.difference(departureAt);

  @override
  List<Object?> get props => <Object?>[
    tripId,
    routeId,
    operator,
    busName,
    busType,
    origin,
    destination,
    departureAt,
    arrivalAt,
    facilities,
    fareMinor,
    totalSeats,
    availableSeats,
  ];
}

/// Validated two-leg same-operator Connecting Journey details loaded from
/// `trips`, `bus_operators`, `stops`, `connection_rules`, and `trip_seats`.
///
/// All monetary fields ([totalFareMinor]) remain integer poisha.
class ConnectionDetailsEntity extends Equatable {
  const ConnectionDetailsEntity({
    required this.operator,
    required this.leg1,
    required this.leg2,
    required this.hubStopId,
    required this.hubStopName,
    required this.transferInstructions,
    required this.minBufferMinutes,
    required this.maxBufferMinutes,
    required this.bufferMinutes,
    required this.totalFareMinor,
    required this.minAvailableSeats,
  });

  final TripOperatorEntity operator;
  final TripDetailsEntity leg1;
  final TripDetailsEntity leg2;
  final String hubStopId;
  final String hubStopName;
  final String transferInstructions;
  final int minBufferMinutes;
  final int maxBufferMinutes;
  final int bufferMinutes;
  final int totalFareMinor;
  final int minAvailableSeats;

  Duration get totalDuration => leg2.arrivalAt.difference(leg1.departureAt);

  @override
  List<Object?> get props => <Object?>[
    operator,
    leg1,
    leg2,
    hubStopId,
    hubStopName,
    transferInstructions,
    minBufferMinutes,
    maxBufferMinutes,
    bufferMinutes,
    totalFareMinor,
    minAvailableSeats,
  ];
}
