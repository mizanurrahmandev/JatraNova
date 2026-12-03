import 'package:intl/intl.dart';
import 'package:jatra_nova/core/error/failure.dart';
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
    return switch (busType.trim().toLowerCase()) {
      'ac_business' => l10n.acBusinessLabel,
      'ac_sleeper' => l10n.acSleeperLabel,
      'non_ac' => l10n.busTypeNonAc,
      'ac' => l10n.busTypeAc,
      _ => busType.replaceAll('_', ' ').toUpperCase(),
    };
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
        _ => l10n.errorConflict,
      };
    }
    if (failure.type == FailureType.validation) {
      return switch (failure.code) {
        'seat_selection_incomplete' => l10n.seatSelectionIncompleteError,
        _ => l10n.errorValidation,
      };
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
