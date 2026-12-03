import 'dart:convert';

import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';

class BookingDraftFormatException implements FormatException {
  const BookingDraftFormatException(this.message, [this.source]);

  @override
  final String message;

  @override
  final Object? source;

  @override
  int? get offset => null;

  @override
  String toString() => 'BookingDraftFormatException: $message';
}

class BookingDraftModel {
  const BookingDraftModel._();

  static String toJsonString(BookingDraftEntity entity) {
    return jsonEncode(toMap(entity));
  }

  static BookingDraftEntity fromJsonString(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (e) {
      throw BookingDraftFormatException('Malformed draft JSON.', e.source);
    }

    if (decoded is! Map<String, dynamic>) {
      throw const BookingDraftFormatException('Draft JSON must be an object.');
    }
    return fromMap(decoded);
  }

  static Map<String, Object?> toMap(BookingDraftEntity entity) {
    return <String, Object?>{
      'schema_version': entity.schemaVersion,
      'journey_type': entity.journeyType.name,
      'leg1_trip_id': entity.leg1TripId.trim(),
      'leg2_trip_id': entity.isConnecting ? entity.leg2TripId?.trim() : null,
      'passenger_breakdown': <String, int>{
        'adults': entity.passengerBreakdown.adults,
        'children': entity.passengerBreakdown.children,
        'infants': entity.passengerBreakdown.infants,
      },
      'seat_count': entity.seatCount,
      'infant_count': entity.infantCount,
      'leg1_selected_seat_ids': List<String>.unmodifiable(
        entity.leg1SelectedSeatIds,
      ),
      'leg2_selected_seat_ids': entity.isConnecting
          ? List<String>.unmodifiable(entity.leg2SelectedSeatIds)
          : const <String>[],
      'passengers': entity.passengers
          .map(
            (BookingDraftPassengerEntity p) => <String, Object?>{
              'passenger_group_index': p.passengerGroupIndex,
              'full_name': p.fullName,
              'mobile': p.mobile,
              'email': p.email,
              'saved_passenger_id': p.savedPassengerId,
            },
          )
          .toList(growable: false),
      'cached_hold_expiry_utc_ms': entity.cachedHoldExpiry
          ?.toUtc()
          .millisecondsSinceEpoch,
      'owner_context': entity.ownerContext == null
          ? null
          : <String, Object?>{
              'owner_kind': entity.ownerContext!.ownerKind.name,
              'user_id': entity.ownerContext!.userId,
              'guest_session_id': entity.ownerContext!.guestSessionId,
            },
      'updated_at_utc_ms': entity.updatedAt.toUtc().millisecondsSinceEpoch,
    };
  }

  static BookingDraftEntity fromMap(Map<String, dynamic> map) {
    final schemaVersion = _requireInt(map['schema_version'], 'schema_version');
    if (schemaVersion != BookingDraftEntity.currentSchemaVersion) {
      throw BookingDraftFormatException(
        'Unsupported draft schema version: $schemaVersion',
      );
    }

    final journeyRaw = _requireNonEmptyString(
      map['journey_type'],
      'journey_type',
    );
    final BookingJourneyType journeyType;
    if (journeyRaw == BookingJourneyType.direct.name) {
      journeyType = BookingJourneyType.direct;
    } else if (journeyRaw == BookingJourneyType.connecting.name) {
      journeyType = BookingJourneyType.connecting;
    } else {
      throw BookingDraftFormatException('Invalid journey_type: $journeyRaw');
    }

    final leg1TripId = _requireNonEmptyString(
      map['leg1_trip_id'],
      'leg1_trip_id',
    );
    final leg2Raw = map['leg2_trip_id'];
    final String? leg2TripId;
    if (journeyType == BookingJourneyType.connecting) {
      leg2TripId = _requireNonEmptyString(leg2Raw, 'leg2_trip_id');
      if (leg2TripId == leg1TripId) {
        throw const BookingDraftFormatException(
          'Connecting leg2_trip_id must differ from leg1_trip_id.',
        );
      }
    } else {
      if (leg2Raw != null) {
        throw const BookingDraftFormatException(
          'Direct journey must have null leg2_trip_id.',
        );
      }
      leg2TripId = null;
    }

    final breakdownRaw = map['passenger_breakdown'];
    if (breakdownRaw is! Map<String, dynamic>) {
      throw const BookingDraftFormatException(
        'passenger_breakdown must be an object.',
      );
    }
    final breakdown = PassengerBreakdown(
      adults: _requireInt(breakdownRaw['adults'], 'adults'),
      children: _requireInt(breakdownRaw['children'], 'children'),
      infants: _requireInt(breakdownRaw['infants'], 'infants'),
    );
    if (!breakdown.isValid) {
      throw const BookingDraftFormatException('Invalid passenger_breakdown.');
    }

    final seatCountRaw = _requireInt(map['seat_count'], 'seat_count');
    final infantCountRaw = _requireInt(map['infant_count'], 'infant_count');
    if (seatCountRaw != breakdown.seatCount ||
        infantCountRaw != breakdown.infants) {
      throw const BookingDraftFormatException(
        'seat_count or infant_count disagrees with passenger_breakdown.',
      );
    }

    final leg1Seats = _parseSeatIds(
      map['leg1_selected_seat_ids'],
      'leg1_selected_seat_ids',
    );
    final leg2Seats = _parseSeatIds(
      map['leg2_selected_seat_ids'],
      'leg2_selected_seat_ids',
    );
    if (journeyType == BookingJourneyType.direct && leg2Seats.isNotEmpty) {
      throw const BookingDraftFormatException(
        'Direct journey cannot contain leg2_selected_seat_ids.',
      );
    }

    final passengers = _parsePassengers(
      map['passengers'],
      maxSlot: breakdown.seatCount,
    );

    final cachedExpiryMs = _optionalInt(
      map['cached_hold_expiry_utc_ms'],
      'cached_hold_expiry_utc_ms',
    );
    final updatedAtMs = _requireInt(
      map['updated_at_utc_ms'],
      'updated_at_utc_ms',
    );
    final ownerContext = _parseOwnerContext(map['owner_context']);

    return BookingDraftEntity(
      schemaVersion: schemaVersion,
      journeyType: journeyType,
      leg1TripId: leg1TripId,
      leg2TripId: leg2TripId,
      passengerBreakdown: breakdown,
      leg1SelectedSeatIds: leg1Seats,
      leg2SelectedSeatIds: leg2Seats,
      passengers: passengers,
      cachedHoldExpiry: cachedExpiryMs != null
          ? DateTime.fromMillisecondsSinceEpoch(cachedExpiryMs, isUtc: true)
          : null,
      ownerContext: ownerContext,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtMs, isUtc: true),
    );
  }

  static List<String> _parseSeatIds(Object? raw, String field) {
    if (raw == null) {
      return const <String>[];
    }
    if (raw is! List<dynamic>) {
      throw BookingDraftFormatException('$field must be a list.');
    }
    final seen = <String>{};
    final result = <String>[];
    for (final item in raw) {
      final seatId = _requireNonEmptyString(item, '$field[]');
      if (!seen.add(seatId)) {
        throw BookingDraftFormatException('Duplicate seat ID in $field.');
      }
      result.add(seatId);
    }
    return List<String>.unmodifiable(result);
  }

  static List<BookingDraftPassengerEntity> _parsePassengers(
    Object? raw, {
    required int maxSlot,
  }) {
    if (raw == null) {
      return const <BookingDraftPassengerEntity>[];
    }
    if (raw is! List<dynamic>) {
      throw const BookingDraftFormatException('passengers must be a list.');
    }
    final seenSlots = <int>{};
    final result = <BookingDraftPassengerEntity>[];
    for (final item in raw) {
      if (item is! Map<String, dynamic>) {
        throw const BookingDraftFormatException(
          'Each passenger entry must be an object.',
        );
      }
      final slot = _requireInt(
        item['passenger_group_index'],
        'passenger_group_index',
      );
      if (slot < 1 || slot > maxSlot || !seenSlots.add(slot)) {
        throw BookingDraftFormatException(
          'Invalid or duplicate passenger_group_index: $slot',
        );
      }
      final fullName = _requireStringAllowEmptyOrTrimmed(
        item['full_name'],
        'full_name',
      );
      final mobile = _requireStringAllowEmptyOrTrimmed(
        item['mobile'],
        'mobile',
      );
      final email = _optionalTrimmedString(item['email'], 'email');
      final savedPassengerId = _optionalTrimmedString(
        item['saved_passenger_id'],
        'saved_passenger_id',
      );
      result.add(
        BookingDraftPassengerEntity(
          passengerGroupIndex: slot,
          fullName: fullName,
          mobile: mobile,
          email: email,
          savedPassengerId: savedPassengerId,
        ),
      );
    }
    result.sort(
      (BookingDraftPassengerEntity a, BookingDraftPassengerEntity b) =>
          a.passengerGroupIndex.compareTo(b.passengerGroupIndex),
    );
    return List<BookingDraftPassengerEntity>.unmodifiable(result);
  }

  static BookingDraftOwnerContext? _parseOwnerContext(Object? raw) {
    if (raw == null) {
      return null;
    }
    if (raw is! Map<String, dynamic>) {
      throw const BookingDraftFormatException(
        'owner_context must be an object.',
      );
    }
    final kindRaw = _requireNonEmptyString(raw['owner_kind'], 'owner_kind');
    final userId = _optionalTrimmedString(raw['user_id'], 'user_id');
    final guestSessionId = _optionalTrimmedString(
      raw['guest_session_id'],
      'guest_session_id',
    );
    if (kindRaw == SeatHoldOwnerKind.authenticated.name) {
      if (userId == null || guestSessionId != null) {
        throw const BookingDraftFormatException(
          'Authenticated owner_context must set only user_id.',
        );
      }
      return BookingDraftOwnerContext.authenticated(userId);
    }
    if (kindRaw == SeatHoldOwnerKind.guest.name) {
      if (guestSessionId == null || userId != null) {
        throw const BookingDraftFormatException(
          'Guest owner_context must set only guest_session_id.',
        );
      }
      return BookingDraftOwnerContext.guest(guestSessionId);
    }
    throw BookingDraftFormatException('Invalid owner_kind: $kindRaw');
  }

  static int _requireInt(Object? raw, String field) {
    if (raw is int) {
      return raw;
    }
    throw BookingDraftFormatException('$field must be an integer.');
  }

  static int? _optionalInt(Object? raw, String field) {
    if (raw == null) {
      return null;
    }
    if (raw is int) {
      return raw;
    }
    throw BookingDraftFormatException('$field must be an integer or null.');
  }

  static String _requireNonEmptyString(Object? raw, String field) {
    if (raw is! String) {
      throw BookingDraftFormatException('$field must be a string.');
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw BookingDraftFormatException('$field must not be empty.');
    }
    return trimmed;
  }

  static String _requireStringAllowEmptyOrTrimmed(Object? raw, String field) {
    if (raw is! String) {
      throw BookingDraftFormatException('$field must be a string.');
    }
    return raw.trim();
  }

  static String? _optionalTrimmedString(Object? raw, String field) {
    if (raw == null) {
      return null;
    }
    if (raw is! String) {
      throw BookingDraftFormatException('$field must be a string or null.');
    }
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
