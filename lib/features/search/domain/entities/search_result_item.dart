import 'package:equatable/equatable.dart';

/// Single point-to-point trip leg inside a direct or connecting search result.
class SearchTripLegEntity extends Equatable {
  const SearchTripLegEntity({
    required this.tripId,
    required this.operatorId,
    required this.operatorName,
    required this.busName,
    required this.busType,
    required this.originStopId,
    required this.originName,
    required this.destinationStopId,
    required this.destinationName,
    required this.departureAt,
    required this.arrivalAt,
    required this.fareMinor,
    required this.availableSeats,
  });

  final String tripId;
  final String operatorId;
  final String operatorName;
  final String busName;
  final String busType;
  final String originStopId;
  final String originName;
  final String destinationStopId;
  final String destinationName;
  final DateTime departureAt;
  final DateTime arrivalAt;
  final int fareMinor;
  final int availableSeats;

  Duration get duration => arrivalAt.difference(departureAt);

  @override
  List<Object?> get props => <Object?>[
    tripId,
    operatorId,
    operatorName,
    busName,
    busType,
    originStopId,
    originName,
    destinationStopId,
    destinationName,
    departureAt,
    arrivalAt,
    fareMinor,
    availableSeats,
  ];
}

/// Direct (1-leg) or same-operator connecting (2-leg) bus search result.
class SearchResultItem extends Equatable {
  const SearchResultItem({
    required this.id,
    required this.operatorId,
    required this.operatorName,
    required this.busType,
    required this.legs,
    required this.totalFareMinor,
    required this.minAvailableSeats,
    this.hubStopName,
    this.bufferMinutes,
  });

  final String id;
  final String operatorId;
  final String operatorName;
  final String busType;
  final List<SearchTripLegEntity> legs;
  final int totalFareMinor;
  final int minAvailableSeats;
  final String? hubStopName;
  final int? bufferMinutes;

  bool get isConnecting => legs.length > 1;
  DateTime get departureAt => legs.first.departureAt;
  DateTime get arrivalAt => legs.last.arrivalAt;
  Duration get totalDuration => arrivalAt.difference(departureAt);

  @override
  List<Object?> get props => <Object?>[
    id,
    operatorId,
    operatorName,
    busType,
    legs,
    totalFareMinor,
    minAvailableSeats,
    hubStopName,
    bufferMinutes,
  ];
}
