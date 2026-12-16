import 'dart:ui' show Locale;

import 'package:intl/intl.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/bus_type_l10n.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Shared localization and formatting utilities for Phase 2.4B Booking UI.
abstract final class BookingL10nMapper {
  static String formatBdt(int minorAmount, String localeCode) {
    final major = minorAmount ~/ 100;
    final poisha = minorAmount % 100;
    final intFmt = NumberFormat('#,##0', localeCode);
    if (poisha == 0) {
      return '৳${intFmt.format(major)}';
    }
    final decFmt = NumberFormat('#,##0.00', localeCode);
    return '৳${decFmt.format(minorAmount / 100)}';
  }

  static String formatDuration(
    AppLocalizations l10n,
    Duration duration,
    String localeCode,
  ) {
    final numFmt = NumberFormat('#', localeCode);
    final totalMinutes = duration.inMinutes < 0 ? 0 : duration.inMinutes;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    return l10n.durationHoursMinutes(
      numFmt.format(hours),
      numFmt.format(minutes),
    );
  }

  static String formatCountdown(int remainingSeconds, String localeCode) {
    final clamped = remainingSeconds < 0 ? 0 : remainingSeconds;
    final minutes = clamped ~/ 60;
    final seconds = clamped % 60;
    final twoDigits = NumberFormat('00', localeCode);
    final minFmt = NumberFormat('0', localeCode);
    return '${minFmt.format(minutes)}:${twoDigits.format(seconds)}';
  }

  static String resolveBusType(AppLocalizations l10n, String busType) {
    return BusTypeL10n.resolve(l10n, busType);
  }

  static String resolveFacility(AppLocalizations l10n, String key) {
    return switch (key.trim().toLowerCase()) {
      'ac' => l10n.facilityAc,
      'wifi' => l10n.facilityWifi,
      'charging_point' => l10n.facilityChargingPoint,
      'water' => l10n.facilityWater,
      'reclining_seat' => l10n.facilityRecliningSeat,
      _ => key,
    };
  }

  static String resolveDeckLabel(AppLocalizations l10n, String labelKey) {
    return switch (labelKey.trim().toLowerCase()) {
      'lower_deck' => l10n.layoutDeckLower,
      'upper_deck' => l10n.layoutDeckUpper,
      _ => l10n.layoutDeckMain,
    };
  }

  /// Locale-aware deck label resolution:
  /// 1. Exact active locale (e.g. `bn_BD` or `bn`)
  /// 2. Language-only match (e.g. `bn`)
  /// 3. Existing `labelKey` application localization mapping (`lower_deck`,
  ///    `upper_deck`, `main_deck`)
  /// 4. Safe human-readable fallback
  static String resolveDeckLabelForLocale(
    AppLocalizations l10n,
    Locale locale,
    DeckLayout deck,
  ) {
    final localized = _resolveLocalizedMapEntry(deck.localizedLabels, locale);
    if (localized != null) {
      return localized;
    }

    final normalizedKey = deck.labelKey.trim().toLowerCase();
    switch (normalizedKey) {
      case 'lower_deck':
        return l10n.layoutDeckLower;
      case 'upper_deck':
        return l10n.layoutDeckUpper;
      case 'main_deck':
        return l10n.layoutDeckMain;
    }

    if (normalizedKey.isNotEmpty) {
      return humanizeLayoutKey(deck.labelKey);
    }
    return l10n.layoutDeckMain;
  }

  /// Locale-aware decorative element label resolution:
  /// 1. Exact active locale
  /// 2. Language-only match
  /// 3. Existing built-in element localization mapping
  /// 4. Safe human-readable fallback from `elementTypeKey`
  static String resolveElementLabelForLocale(
    AppLocalizations l10n,
    Locale locale,
    LayoutElement element,
  ) {
    final localized = _resolveLocalizedMapEntry(
      element.localizedLabels,
      locale,
    );
    if (localized != null) {
      return localized;
    }

    switch (element.elementTypeKey.trim().toLowerCase()) {
      case 'driver':
        return l10n.layoutDriverLabel;
      case 'door':
        return l10n.layoutDoorLabel;
      case 'stairs':
        return l10n.layoutStairsLabel;
      case 'toilet':
        return l10n.layoutToiletLabel;
      case 'aisle':
        return l10n.layoutAisleLabel;
    }

    final humanized = humanizeLayoutKey(element.elementTypeKey);
    if (humanized.isNotEmpty) {
      return humanized;
    }
    return l10n.layoutAisleLabel;
  }

  /// Formats a snake_case or kebab-case layout key into a readable title.
  static String humanizeLayoutKey(String rawKey) {
    final parts = rawKey
        .trim()
        .split(RegExp(r'[_\-\s]+'))
        .where((String part) => part.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) {
      return '';
    }
    return parts
        .map(
          (String part) =>
              '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  static String? _resolveLocalizedMapEntry(
    Map<String, String> labels,
    Locale locale,
  ) {
    if (labels.isEmpty) {
      return null;
    }

    final normalized = <String, String>{};
    for (final entry in labels.entries) {
      final k = _normalizeLocaleTag(entry.key);
      final v = entry.value.trim();
      if (k.isNotEmpty && v.isNotEmpty) {
        normalized[k] = v;
      }
    }
    if (normalized.isEmpty) {
      return null;
    }

    final language = locale.languageCode.trim().toLowerCase();
    final country = locale.countryCode?.trim().toLowerCase() ?? '';
    final script = locale.scriptCode?.trim().toLowerCase() ?? '';

    final exactCandidates = <String>[
      _normalizeLocaleTag(locale.toLanguageTag()),
      if (script.isNotEmpty && country.isNotEmpty)
        '${language}_${script}_$country',
      if (script.isNotEmpty) '${language}_$script',
      if (country.isNotEmpty) '${language}_$country',
      language,
    ];

    for (final candidate in exactCandidates) {
      if (candidate.isEmpty) continue;
      final hit = normalized[candidate];
      if (hit != null) {
        return hit;
      }
    }

    if (language.isNotEmpty) {
      for (final entry in normalized.entries) {
        if (entry.key == language || entry.key.startsWith('${language}_')) {
          return entry.value;
        }
      }
    }

    return null;
  }

  static String _normalizeLocaleTag(String raw) =>
      raw.trim().toLowerCase().replaceAll('-', '_');

  static String resolveSeatStatusLabel(
    AppLocalizations l10n,
    SeatAvailabilityStatus status, {
    required bool isSelected,
  }) {
    if (isSelected) {
      return l10n.legendSelected;
    }
    return switch (status) {
      SeatAvailabilityStatus.available => l10n.legendAvailable,
      SeatAvailabilityStatus.booked => l10n.legendBooked,
      SeatAvailabilityStatus.blocked => l10n.legendBlocked,
      SeatAvailabilityStatus.heldBySelf => l10n.legendHeldBySelf,
      SeatAvailabilityStatus.heldByOther => l10n.legendHeldByOther,
    };
  }

  static String resolveFailureMessage(AppLocalizations l10n, Failure? failure) {
    if (failure == null) {
      return l10n.errorGeneric;
    }
    if (failure.type == FailureType.holdExpired) {
      return l10n.errorHoldExpired;
    }
    if (failure.type == FailureType.conflict) {
      return switch (failure.code) {
        'seat_unavailable' ||
        'hold_ownership_conflict' => l10n.seatSelectionConflictError,
        'payment_amount_mismatch' => l10n.paymentAmountMismatchError,
        'payment_idempotency_conflict' => l10n.paymentIdempotencyConflictError,
        _ => l10n.errorConflict,
      };
    }
    if (failure.type == FailureType.validation) {
      return switch (failure.code) {
        'seat_selection_incomplete' ||
        'invalid_passenger_info_seat_selection' =>
          l10n.seatSelectionIncompleteError,
        'duplicate_saved_passenger' => l10n.duplicateSavedPassengerError,
        'saved_passenger_required' =>
          l10n.savedPassengerSelectionRequiredError,
        'invalid_saved_passenger_reference' ||
        'saved_passenger_mismatch' ||
        'saved_passenger_not_found' => l10n.savedPassengerNotFoundError,
        'unowned_saved_passenger_reference' => l10n.unownedSavedPassengerError,
        'authenticated_passenger_1_mismatch' ||
        'passenger_1_saved_id_not_allowed' =>
          l10n.authenticatedPassengerMismatchError,
        'guest_saved_passenger_not_allowed' =>
          l10n.guestSavedPassengerNotAllowedError,
        'booking_review_invalid_args' => l10n.bookingReviewInvalidDraftError,
        'booking_review_missing_data' => l10n.bookingReviewMissingTripDataError,
        'demo_payment_invalid_args' => l10n.demoPaymentInvalidArgsError,
        'full_name_required' => l10n.fullNameRequiredError,
        'full_name_too_short' => l10n.fullNameTooShortError,
        'full_name_too_long' => l10n.fullNameTooLongError,
        'mobile_required' => l10n.phoneRequiredError,
        'mobile_invalid' => l10n.phoneInvalidError,
        'email_invalid' => l10n.emailInvalidError,
        'passenger_slot_count_mismatch' => l10n.passengerInfoRequiredError,
        _ => l10n.errorValidation,
      };
    }
    if (failure.type == FailureType.notFound &&
        failure.code == 'saved_passenger_not_found') {
      return l10n.savedPassengerNotFoundError;
    }
    return switch (failure.type) {
      FailureType.notFound => l10n.errorNotFound,
      FailureType.notEligible => l10n.errorNotEligible,
      FailureType.unauthorized => l10n.errorUnauthorized,
      FailureType.database => l10n.errorDatabase,
      _ => l10n.errorGeneric,
    };
  }
}
