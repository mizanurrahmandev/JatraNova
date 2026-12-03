import 'dart:convert';

import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';

/// Hand-written SQLite row model for joined `trips` + `bus_operators` +
/// `stops` records.
class TripDetailsModel {
  const TripDetailsModel({
    required this.tripId,
    required this.routeId,
    required this.operatorId,
    required this.operatorNameEn,
    required this.operatorNameBn,
    this.operatorLogoPath,
    required this.isOperatorVerified,
    required this.allowsExchange,
    required this.exchangeCutoffMinutes,
    required this.cancellationPolicyJson,
    required this.busNameEn,
    required this.busNameBn,
    required this.busType,
    required this.originStopId,
    required this.originCityCode,
    required this.originNameEn,
    required this.originNameBn,
    required this.boardingPointEn,
    required this.boardingPointBn,
    required this.destinationStopId,
    required this.destinationCityCode,
    required this.destinationNameEn,
    required this.destinationNameBn,
    required this.dropOffPointEn,
    required this.dropOffPointBn,
    required this.departureAtUtcMs,
    required this.arrivalAtUtcMs,
    this.facilitiesJson,
    required this.fareMinor,
    required this.totalSeats,
    required this.availableSeats,
  });

  factory TripDetailsModel.fromMap(Map<String, Object?> map) {
    return TripDetailsModel(
      tripId: map['trip_id']! as String,
      routeId: map['route_id']! as String,
      operatorId: map['operator_id']! as String,
      operatorNameEn: map['operator_name_en']! as String,
      operatorNameBn: map['operator_name_bn']! as String,
      operatorLogoPath: map['operator_logo_path'] as String?,
      isOperatorVerified: (map['operator_is_verified'] as int? ?? 0) == 1,
      allowsExchange: (map['operator_allows_exchange'] as int? ?? 0) == 1,
      exchangeCutoffMinutes:
          map['operator_exchange_cutoff_minutes'] as int? ?? 120,
      cancellationPolicyJson:
          map['operator_cancellation_policy_json']! as String,
      busNameEn: map['bus_name_en']! as String,
      busNameBn: map['bus_name_bn']! as String,
      busType: map['bus_type']! as String,
      originStopId: map['origin_stop_id']! as String,
      originCityCode: map['origin_city_code']! as String,
      originNameEn: map['origin_name_en']! as String,
      originNameBn: map['origin_name_bn']! as String,
      boardingPointEn: map['boarding_point_en']! as String,
      boardingPointBn: map['boarding_point_bn']! as String,
      destinationStopId: map['destination_stop_id']! as String,
      destinationCityCode: map['destination_city_code']! as String,
      destinationNameEn: map['destination_name_en']! as String,
      destinationNameBn: map['destination_name_bn']! as String,
      dropOffPointEn: map['drop_off_point_en']! as String,
      dropOffPointBn: map['drop_off_point_bn']! as String,
      departureAtUtcMs: map['departure_at']! as int,
      arrivalAtUtcMs: map['arrival_at']! as int,
      facilitiesJson: map['facilities_json'] as String?,
      fareMinor: map['fare_minor']! as int,
      totalSeats: map['total_seats']! as int,
      availableSeats: (map['available_seats'] as num).toInt(),
    );
  }

  final String tripId;
  final String routeId;
  final String operatorId;
  final String operatorNameEn;
  final String operatorNameBn;
  final String? operatorLogoPath;
  final bool isOperatorVerified;
  final bool allowsExchange;
  final int exchangeCutoffMinutes;
  final String cancellationPolicyJson;
  final String busNameEn;
  final String busNameBn;
  final String busType;
  final String originStopId;
  final String originCityCode;
  final String originNameEn;
  final String originNameBn;
  final String boardingPointEn;
  final String boardingPointBn;
  final String destinationStopId;
  final String destinationCityCode;
  final String destinationNameEn;
  final String destinationNameBn;
  final String dropOffPointEn;
  final String dropOffPointBn;
  final int departureAtUtcMs;
  final int arrivalAtUtcMs;
  final String? facilitiesJson;
  final int fareMinor;
  final int totalSeats;
  final int availableSeats;

  static String _pickText(String en, String bn, String languageCode) {
    final preferBn = languageCode == 'bn';
    final primary = preferBn ? bn : en;
    final fallback = preferBn ? en : bn;
    return primary.isNotEmpty ? primary : fallback;
  }

  static List<String> _parseFacilities(String? rawJson) {
    if (rawJson == null || rawJson.trim().isEmpty) {
      return const <String>[];
    }
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is List) {
        return List<String>.unmodifiable(
          decoded
              .whereType<String>()
              .map((String e) => e.trim())
              .where((String e) => e.isNotEmpty),
        );
      }
    } on FormatException {
      return const <String>[];
    }
    return const <String>[];
  }

  static CancellationPolicyEntity _parseCancellationPolicy(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map) {
        return CancellationPolicyEntity(
          gte24HoursPercent: (decoded['gte_24h'] as num?)?.toInt() ?? 100,
          gte6HoursPercent: (decoded['gte_6h'] as num?)?.toInt() ?? 75,
          lt6HoursPercent: (decoded['lt_6h'] as num?)?.toInt() ?? 0,
        );
      }
    } on FormatException {
      // Fallback to approved baseline tiers if operator JSON is malformed.
    }
    return const CancellationPolicyEntity(
      gte24HoursPercent: 100,
      gte6HoursPercent: 75,
      lt6HoursPercent: 0,
    );
  }

  TripDetailsEntity toEntity({required String languageCode}) {
    return TripDetailsEntity(
      tripId: tripId,
      routeId: routeId,
      operator: TripOperatorEntity(
        id: operatorId,
        name: _pickText(operatorNameEn, operatorNameBn, languageCode),
        logoPath: operatorLogoPath,
        isVerified: isOperatorVerified,
        allowsExchange: allowsExchange,
        exchangeCutoffMinutes: exchangeCutoffMinutes,
        cancellationPolicy: _parseCancellationPolicy(cancellationPolicyJson),
      ),
      busName: _pickText(busNameEn, busNameBn, languageCode),
      busType: busType,
      origin: TripStopPointEntity(
        stopId: originStopId,
        cityCode: originCityCode,
        cityName: _pickText(originNameEn, originNameBn, languageCode),
        terminalPoint: _pickText(
          boardingPointEn,
          boardingPointBn,
          languageCode,
        ),
      ),
      destination: TripStopPointEntity(
        stopId: destinationStopId,
        cityCode: destinationCityCode,
        cityName: _pickText(destinationNameEn, destinationNameBn, languageCode),
        terminalPoint: _pickText(dropOffPointEn, dropOffPointBn, languageCode),
      ),
      departureAt: DateTime.fromMillisecondsSinceEpoch(
        departureAtUtcMs,
        isUtc: true,
      ).toLocal(),
      arrivalAt: DateTime.fromMillisecondsSinceEpoch(
        arrivalAtUtcMs,
        isUtc: true,
      ).toLocal(),
      facilities: _parseFacilities(facilitiesJson),
      fareMinor: fareMinor,
      totalSeats: totalSeats,
      availableSeats: availableSeats,
    );
  }
}

/// Hand-written SQLite model for `connection_rules` rows.
class ConnectionRuleModel {
  const ConnectionRuleModel({
    required this.id,
    required this.hubStopId,
    this.operatorId,
    required this.minBufferMinutes,
    required this.maxBufferMinutes,
    required this.transferInstructionsEn,
    required this.transferInstructionsBn,
  });

  factory ConnectionRuleModel.fromMap(Map<String, Object?> map) {
    return ConnectionRuleModel(
      id: map['id']! as String,
      hubStopId: map['hub_stop_id']! as String,
      operatorId: map['operator_id'] as String?,
      minBufferMinutes: map['min_buffer_minutes']! as int,
      maxBufferMinutes: map['max_buffer_minutes']! as int,
      transferInstructionsEn: map['transfer_instructions_en']! as String,
      transferInstructionsBn: map['transfer_instructions_bn']! as String,
    );
  }

  final String id;
  final String hubStopId;
  final String? operatorId;
  final int minBufferMinutes;
  final int maxBufferMinutes;
  final String transferInstructionsEn;
  final String transferInstructionsBn;

  String localizedInstructions(String languageCode) {
    final preferBn = languageCode == 'bn';
    final primary = preferBn ? transferInstructionsBn : transferInstructionsEn;
    final fallback = preferBn ? transferInstructionsEn : transferInstructionsBn;
    return primary.isNotEmpty ? primary : fallback;
  }
}
