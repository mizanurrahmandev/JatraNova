import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

enum TicketBannerTone { success, warning, error, info }

/// Safe failure/ineligibility message mapping and shared UI feedback components
/// for Ticket Cancellation and Demo Refund Status screens (`Phase 2.6A Step 5`).
abstract final class TicketCancellationUiHelpers {
  static const int maxReasonLength = 250;

  static String ineligibilityMessage(
    AppLocalizations l10n,
    CancellationIneligibilityReason? reason,
  ) {
    return switch (reason) {
      CancellationIneligibilityReason.alreadyCancelled =>
        l10n.cancelTicketErrorAlreadyCancelled,
      CancellationIneligibilityReason.activeTicketFlexRequest =>
        l10n.cancelTicketErrorActiveFlex,
      CancellationIneligibilityReason.transferredReplacementTicket =>
        l10n.cancelTicketErrorTransferredTicket,
      CancellationIneligibilityReason.departurePassed =>
        l10n.cancelTicketErrorDeparturePassed,
      CancellationIneligibilityReason.ticketNotIssued ||
      CancellationIneligibilityReason.bookingNotActive ||
      CancellationIneligibilityReason.missingLegs ||
      null => l10n.cancelTicketErrorGeneric,
    };
  }

  static String cancellationFailureMessage(
    AppLocalizations l10n,
    FailureType? failureType,
    String? failureCode,
  ) {
    switch (failureCode) {
      case 'ticket_already_cancelled':
      case 'cancellation_already_exists':
        return l10n.cancelTicketErrorAlreadyCancelled;
      case 'active_ticket_flex_request':
        return l10n.cancelTicketErrorActiveFlex;
      case 'transferred_replacement_not_cancellable':
        return l10n.cancelTicketErrorTransferredTicket;
      case 'departure_passed':
        return l10n.cancelTicketErrorDeparturePassed;
      case 'cancellation_reason_too_long':
        return l10n.cancelTicketReasonTooLongError(maxReasonLength);
      default:
        break;
    }
    return switch (failureType) {
      FailureType.notFound => l10n.cancelTicketErrorNotFound,
      FailureType.conflict => l10n.cancelTicketErrorConflict,
      FailureType.notEligible => l10n.cancelTicketErrorGeneric,
      FailureType.validation => l10n.errorValidation,
      FailureType.unauthorized => l10n.cancelTicketSignInSubtitle,
      FailureType.holdExpired => l10n.cancelTicketErrorConflict,
      FailureType.database ||
      FailureType.unknown ||
      null => l10n.cancelTicketPreviewLoadFailed,
    };
  }

  static String refundFailureMessage(
    AppLocalizations l10n,
    FailureType? failureType,
    String? failureCode,
  ) {
    switch (failureCode) {
      case 'refund_already_completed':
        return l10n.refundStatusAlreadyCompletedError;
      case 'no_refund_applicable':
      case 'cancellation_not_refundable':
        return l10n.refundStatusNoRefundBanner;
      case 'cancellation_record_not_found':
        return l10n.refundStatusNotFoundError;
      default:
        break;
    }
    return switch (failureType) {
      FailureType.notFound => l10n.refundStatusNotFoundError,
      FailureType.conflict => l10n.refundStatusAlreadyCompletedError,
      FailureType.unauthorized => l10n.refundStatusSignInSubtitle,
      FailureType.notEligible ||
      FailureType.validation ||
      FailureType.holdExpired ||
      FailureType.database ||
      FailureType.unknown ||
      null => l10n.refundStatusLoadFailed,
    };
  }
}

/// Tinted inline status banner matching the global `120530.png` banner style
/// for Light and Dark modes without using hardcoded hex literals.
class TicketDemoNoticeBanner extends StatelessWidget {
  const TicketDemoNoticeBanner({
    super.key,
    required this.tone,
    required this.message,
  });

  final TicketBannerTone tone;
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
      case TicketBannerTone.success:
        bg = isDark
            ? AppColors.successSurfaceDark
            : AppColors.successSurfaceLight;
        iconColor = AppColors.success;
        borderColor = AppColors.success.withValues(alpha: 0.45);
        icon = Icons.check_circle_rounded;
      case TicketBannerTone.warning:
        bg = isDark
            ? AppColors.warningSurfaceDark
            : AppColors.warningSurfaceLight;
        iconColor = AppColors.warning;
        borderColor = AppColors.warning.withValues(alpha: 0.45);
        icon = Icons.warning_amber_rounded;
      case TicketBannerTone.error:
        bg = isDark
            ? AppColors.destructiveSurfaceDark
            : AppColors.destructiveSurfaceLight;
        iconColor = AppColors.error;
        borderColor = AppColors.error.withValues(alpha: 0.45);
        icon = Icons.cancel_rounded;
      case TicketBannerTone.info:
        bg = isDark ? AppColors.darkIconBgBlue : AppColors.lightIconBgBlue;
        iconColor = colorScheme.secondary;
        borderColor = colorScheme.secondary.withValues(alpha: 0.35);
        icon = Icons.info_outline_rounded;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: iconColor, size: 22.sp),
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

/// Circular badge illustration matching `031318.png` and `031330.png` cleanly
/// across Light and Dark themes using project `AppColors` tokens.
class TicketStatusCircleBadge extends StatelessWidget {
  const TicketStatusCircleBadge({
    super.key,
    required this.mainIcon,
    required this.badgeIcon,
    required this.haloColor,
    required this.mainColor,
    required this.badgeColor,
  });

  final IconData mainIcon;
  final IconData badgeIcon;
  final Color haloColor;
  final Color mainColor;
  final Color badgeColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      excludeSemantics: true,
      child: SizedBox(
        width: 112.w,
        height: 112.w,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Container(
              width: 96.w,
              height: 96.w,
              decoration: BoxDecoration(
                color: haloColor,
                shape: BoxShape.circle,
              ),
              child: Icon(mainIcon, size: 46.sp, color: mainColor),
            ),
            Positioned(
              right: 6.w,
              bottom: 6.w,
              child: Container(
                width: 34.w,
                height: 34.w,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: colorScheme.surface, width: 2.5),
                ),
                child: Icon(badgeIcon, size: 18.sp, color: colorScheme.onError),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
