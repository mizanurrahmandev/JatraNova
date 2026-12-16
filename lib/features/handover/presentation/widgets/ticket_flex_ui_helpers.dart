import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:jatra_nova/features/handover/domain/services/handover_calculator.dart';
import 'package:jatra_nova/features/handover/domain/services/ticket_flex_eligibility_validator.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

enum TicketFlexBannerTone { success, warning, error, info }

/// Pure formatting & localization helpers for Ticket Flex and Notifications UI.
abstract final class TicketFlexUiHelpers {
  static const int maxOptionalMessageLength = 250;

  static String formatBdtFromMinor(int minorAmount, String languageCode) {
    final isBangla = languageCode.toLowerCase().startsWith('bn');
    final locale = isBangla ? 'bn_BD' : 'en_US';
    final whole = minorAmount ~/ 100;
    final poisha = minorAmount % 100;
    if (poisha == 0) {
      final formatted = NumberFormat.decimalPattern(locale).format(whole);
      return '৳ $formatted';
    }
    final formatted = NumberFormat(
      '#,##0.00',
      locale,
    ).format(minorAmount / 100);
    return '৳ $formatted';
  }

  static String formatDateTime(DateTime dt, String languageCode) {
    final isBangla = languageCode.toLowerCase().startsWith('bn');
    final locale = isBangla ? 'bn' : 'en';
    final local = dt.toLocal();
    return DateFormat('EEE, MMM d, y • h:mm a', locale).format(local);
  }

  static String statusLabel(AppLocalizations l10n, TicketFlexStatus status) {
    return switch (status) {
      TicketFlexStatus.none => l10n.ticketDetailsFlexNone,
      TicketFlexStatus.pending => l10n.ticketFlexStatusPending,
      TicketFlexStatus.approved => l10n.ticketFlexStatusApproved,
      TicketFlexStatus.rejected => l10n.ticketFlexStatusRejected,
      TicketFlexStatus.cancelled => l10n.ticketFlexStatusCancelled,
      TicketFlexStatus.declined => l10n.ticketFlexStatusRejected,
      TicketFlexStatus.completed => l10n.ticketFlexStatusCompleted,
    };
  }

  static AppBadgeTone statusTone(TicketFlexStatus status) {
    return switch (status) {
      TicketFlexStatus.none => AppBadgeTone.neutral,
      TicketFlexStatus.pending => AppBadgeTone.warning,
      TicketFlexStatus.approved => AppBadgeTone.info,
      TicketFlexStatus.completed => AppBadgeTone.success,
      TicketFlexStatus.rejected ||
      TicketFlexStatus.cancelled ||
      TicketFlexStatus.declined => AppBadgeTone.error,
    };
  }

  static String ineligibilityMessage(
    AppLocalizations l10n,
    TicketFlexIneligibilityReason? reason,
  ) {
    return switch (reason) {
      TicketFlexIneligibilityReason.unauthenticatedOwner ||
      TicketFlexIneligibilityReason.guestBookingNotAllowed =>
        l10n.ticketFlexSignInSubtitle,
      TicketFlexIneligibilityReason.connectingJourneyExcluded =>
        l10n.ticketFlexIneligibleConnecting,
      TicketFlexIneligibilityReason.ticketNotIssued =>
        l10n.ticketFlexIneligibleNotIssued,
      TicketFlexIneligibilityReason.bookingNotActive =>
        l10n.ticketFlexIneligibleBookingStatus,
      TicketFlexIneligibilityReason.ticketAlreadyCancelled =>
        l10n.ticketFlexIneligibleCancelled,
      TicketFlexIneligibilityReason.transferredReplacementTicket =>
        l10n.ticketFlexIneligibleTransferred,
      TicketFlexIneligibilityReason.activeRequestAlreadyExists =>
        l10n.ticketFlexIneligibleActiveRequest,
      TicketFlexIneligibilityReason.operatorExchangeDisabled =>
        l10n.ticketFlexIneligibleOperatorDisabled,
      TicketFlexIneligibilityReason.cutoffPassed ||
      TicketFlexIneligibilityReason.invalidCutoffPolicy =>
        l10n.ticketFlexIneligibleCutoffPassed,
      TicketFlexIneligibilityReason.invalidLegs ||
      null => l10n.ticketFlexIneligibleFallback,
    };
  }

  static String errorMessage(
    AppLocalizations l10n,
    FailureType? failureType,
    String? failureCode,
  ) {
    switch (failureCode) {
      case 'receiver_not_found':
        return l10n.ticketFlexErrorReceiverNotFound;
      case 'self_transfer_not_allowed':
        return l10n.ticketFlexErrorSelfTransfer;
      case 'cutoff_passed':
      case 'cutoff_expired':
        return l10n.ticketFlexErrorCutoffPassed;
      case 'active_request_exists':
      case 'active_request_already_exists':
      case 'request_not_pending':
      case 'request_not_approved':
      case 'request_not_cancellable':
        return l10n.ticketFlexErrorConflict;
      case 'receiver_name_required':
        return l10n.ticketFlexReceiverNameRequiredError;
      case 'optional_message_too_long':
        return l10n.ticketFlexOptionalMessageMaxError;
      case 'invalid_mobile':
      case 'invalid_receiver_mobile':
        return l10n.phoneInvalidError;
      case 'connecting_journey_ineligible':
        return l10n.ticketFlexIneligibleConnecting;
      case 'transferred_replacement_not_eligible':
        return l10n.ticketFlexIneligibleTransferred;
      case 'operator_exchange_disabled':
        return l10n.ticketFlexIneligibleOperatorDisabled;
      case 'ticket_number_required':
      case 'request_id_required':
      case 'notification_id_required':
        return l10n.ticketFlexErrorValidation;
      default:
        break;
    }

    return switch (failureType) {
      FailureType.unauthorized => l10n.ticketFlexSignInSubtitle,
      FailureType.conflict => l10n.ticketFlexErrorConflict,
      FailureType.notEligible => l10n.ticketFlexIneligibleInvalidState,
      FailureType.validation => l10n.ticketFlexErrorValidation,
      FailureType.notFound => l10n.ticketNotFoundSubtitle,
      FailureType.database ||
      FailureType.holdExpired ||
      FailureType.unknown ||
      null => l10n.errorGeneric,
    };
  }

  static String notificationCategoryLabel(
    AppLocalizations l10n,
    NotificationCategory category,
  ) {
    return switch (category) {
      NotificationCategory.booking => l10n.notificationsCategoryBooking,
      NotificationCategory.payment => l10n.notificationsCategoryPayment,
      NotificationCategory.reminder => l10n.notificationsCategoryReminder,
      NotificationCategory.delay => l10n.notificationsCategoryDelay,
      NotificationCategory.cancellation =>
        l10n.notificationsCategoryCancellation,
      NotificationCategory.exchange => l10n.notificationsCategoryExchange,
    };
  }

  static IconData notificationCategoryIcon(NotificationCategory category) {
    return switch (category) {
      NotificationCategory.booking => Icons.confirmation_number_outlined,
      NotificationCategory.payment => Icons.payments_outlined,
      NotificationCategory.reminder => Icons.alarm_outlined,
      NotificationCategory.delay => Icons.schedule_rounded,
      NotificationCategory.cancellation => Icons.cancel_outlined,
      NotificationCategory.exchange => Icons.swap_horiz_rounded,
    };
  }

  /// Normalizes a Bangladesh mobile number to canonical `+8801XXXXXXXXX` form,
  /// returning `null` if invalid.
  static String? normalizeBdMobile(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\s\-]'), '').trim();
    if (RegExp(r'^\+8801[3-9]\d{8}$').hasMatch(cleaned)) {
      return cleaned;
    }
    if (RegExp(r'^8801[3-9]\d{8}$').hasMatch(cleaned)) {
      return '+$cleaned';
    }
    if (RegExp(r'^01[3-9]\d{8}$').hasMatch(cleaned)) {
      return '+88$cleaned';
    }
    return null;
  }
}

/// Tinted inline feedback banner adapting to Light & Dark theme surfaces
/// (`references/global_ui_state_and_dialoge/Screenshot 2026-12-15 120530.png`).
class TicketFlexNoticeBanner extends StatelessWidget {
  const TicketFlexNoticeBanner({
    super.key,
    required this.tone,
    required this.message,
  });

  final TicketFlexBannerTone tone;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;

    final Color bg;
    final Color iconColor;
    final Color borderColor;
    final IconData icon;

    switch (tone) {
      case TicketFlexBannerTone.success:
        bg = isDark
            ? AppColors.successSurfaceDark
            : AppColors.successSurfaceLight;
        iconColor = AppColors.success;
        borderColor = AppColors.success.withValues(alpha: 0.45);
        icon = Icons.check_circle_rounded;
      case TicketFlexBannerTone.warning:
        bg = isDark
            ? AppColors.warningSurfaceDark
            : AppColors.warningSurfaceLight;
        iconColor = AppColors.warning;
        borderColor = AppColors.warning.withValues(alpha: 0.45);
        icon = Icons.warning_amber_rounded;
      case TicketFlexBannerTone.error:
        bg = isDark
            ? AppColors.destructiveSurfaceDark
            : AppColors.destructiveSurfaceLight;
        iconColor = AppColors.error;
        borderColor = AppColors.error.withValues(alpha: 0.45);
        icon = Icons.error_outline_rounded;
      case TicketFlexBannerTone.info:
        bg = isDark ? AppColors.darkIconBgBlue : AppColors.lightIconBgBlue;
        iconColor = colorScheme.secondary;
        borderColor = colorScheme.secondary.withValues(alpha: 0.35);
        icon = Icons.info_outline_rounded;
    }

    return Container(
      padding: EdgeInsets.all(AppSpacing.md.w),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20.0, color: iconColor),
          AppSpacing.horizontalSm,
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable key-value summary row inside Ticket Flex / Operator cards.
class TicketFlexKeyValueRow extends StatelessWidget {
  const TicketFlexKeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.isEmphasized = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool isEmphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: isEmphasized ? FontWeight.w700 : null,
              ),
            ),
          ),
          AppSpacing.horizontalSm,
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                color: valueColor ?? colorScheme.onSurface,
                fontWeight: isEmphasized ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Displays the authoritative 30% Operator / 50% Exchanger / 20% JatraNova
/// demo calculation (`references/ticket_flex/Screenshot 2026-12-15 032621.png`).
class TicketFlexRevenueSplitCard extends StatelessWidget {
  const TicketFlexRevenueSplitCard({
    super.key,
    required this.split,
    required this.l10n,
    required this.languageCode,
  });

  final TicketFlexRevenueSplit split;
  final AppLocalizations l10n;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final totalFormatted = TicketFlexUiHelpers.formatBdtFromMinor(
      split.originalTicketPriceMinor,
      languageCode,
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l10n.ticketFlexDemoSplitTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          AppSpacing.verticalXs,
          Text(
            l10n.ticketFlexDemoSplitSubtitle(totalFormatted),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          AppSpacing.verticalSm,
          TicketFlexKeyValueRow(
            label: l10n.ticketFlexSplitOperator,
            value: TicketFlexUiHelpers.formatBdtFromMinor(
              split.operatorShareMinor,
              languageCode,
            ),
          ),
          TicketFlexKeyValueRow(
            label: l10n.ticketFlexSplitExchanger,
            value: TicketFlexUiHelpers.formatBdtFromMinor(
              split.exchangerShareMinor,
              languageCode,
            ),
            valueColor: AppColors.success,
            isEmphasized: true,
          ),
          TicketFlexKeyValueRow(
            label: l10n.ticketFlexSplitPlatform,
            value: TicketFlexUiHelpers.formatBdtFromMinor(
              split.platformShareMinor,
              languageCode,
            ),
          ),
          const Divider(height: AppSpacing.lg),
          TicketFlexKeyValueRow(
            label: l10n.refundStatusOriginalTicketPriceLabel,
            value: totalFormatted,
            isEmphasized: true,
          ),
        ],
      ),
    );
  }
}
