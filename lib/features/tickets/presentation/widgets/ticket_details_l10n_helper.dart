import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Pure presentation helpers mapping domain enums to localized strings and
/// [AppBadgeTone] values for Ticket Details widgets.
abstract final class TicketDetailsL10nHelper {
  static String ticketStatusLabel(AppLocalizations l10n, TicketStatus status) {
    return switch (status) {
      TicketStatus.issued => l10n.ticketStatusIssued,
      TicketStatus.used => l10n.ticketStatusUsed,
      TicketStatus.partiallyUsed => l10n.ticketStatusPartiallyUsed,
      TicketStatus.expired => l10n.ticketStatusExpired,
      TicketStatus.revokedExchanged => l10n.myTicketsTicketFlexRevokedStatus,
      TicketStatus.cancelled => l10n.ticketStatusCancelled,
      TicketStatus.invalidated => l10n.ticketStatusInvalidated,
    };
  }

  static AppBadgeTone ticketStatusTone(TicketStatus status) {
    return switch (status) {
      TicketStatus.issued => AppBadgeTone.success,
      TicketStatus.used => AppBadgeTone.info,
      TicketStatus.partiallyUsed || TicketStatus.expired => AppBadgeTone.warning,
      TicketStatus.revokedExchanged ||
      TicketStatus.cancelled ||
      TicketStatus.invalidated => AppBadgeTone.error,
    };
  }

  static String bookingStatusLabel(
    AppLocalizations l10n,
    BookingStatus status,
  ) {
    return switch (status) {
      BookingStatus.pendingPayment => l10n.ticketDetailsBookingStatusPendingPayment,
      BookingStatus.paymentFailed => l10n.ticketDetailsBookingStatusPaymentFailed,
      BookingStatus.paymentCancelled =>
        l10n.ticketDetailsBookingStatusPaymentCancelled,
      BookingStatus.confirmed => l10n.ticketDetailsBookingStatusConfirmed,
      BookingStatus.cancelled => l10n.ticketDetailsBookingStatusCancelled,
      BookingStatus.partiallyCancelled =>
        l10n.ticketDetailsBookingStatusPartiallyCancelled,
    };
  }

  static AppBadgeTone bookingStatusTone(BookingStatus status) {
    return switch (status) {
      BookingStatus.confirmed => AppBadgeTone.success,
      BookingStatus.partiallyCancelled ||
      BookingStatus.pendingPayment => AppBadgeTone.warning,
      BookingStatus.cancelled ||
      BookingStatus.paymentFailed ||
      BookingStatus.paymentCancelled => AppBadgeTone.error,
    };
  }

  static String bookingPaymentStatusLabel(
    AppLocalizations l10n,
    BookingPaymentStatus status,
  ) {
    return switch (status) {
      BookingPaymentStatus.pending => l10n.ticketDetailsPaymentStatusPending,
      BookingPaymentStatus.paid => l10n.ticketDetailsPaymentStatusPaid,
      BookingPaymentStatus.partiallyRefundedDemo =>
        l10n.ticketDetailsPaymentStatusPartiallyRefundedDemo,
      BookingPaymentStatus.refundedDemo =>
        l10n.ticketDetailsPaymentStatusRefundedDemo,
    };
  }

  static String attemptStatusLabel(
    AppLocalizations l10n,
    DemoPaymentAttemptStatus status,
  ) {
    return switch (status) {
      DemoPaymentAttemptStatus.pending =>
        l10n.ticketDetailsAttemptStatusPending,
      DemoPaymentAttemptStatus.success =>
        l10n.ticketDetailsAttemptStatusSuccess,
      DemoPaymentAttemptStatus.failed => l10n.ticketDetailsAttemptStatusFailed,
      DemoPaymentAttemptStatus.cancelled =>
        l10n.ticketDetailsAttemptStatusCancelled,
    };
  }

  static String paymentMethodLabel(
    AppLocalizations l10n,
    DemoPaymentMethod method,
  ) {
    return switch (method) {
      DemoPaymentMethod.mobileBanking => l10n.paymentMethodMobileBanking,
      DemoPaymentMethod.card => l10n.paymentMethodCard,
      DemoPaymentMethod.cashDemo => l10n.paymentMethodCashDemo,
    };
  }

  static String refundStatusLabel(
    AppLocalizations l10n,
    TicketRefundStatus status,
  ) {
    return switch (status) {
      TicketRefundStatus.refundPendingDemo =>
        l10n.ticketDetailsRefundStatusPendingDemo,
      TicketRefundStatus.refundCompletedDemo =>
        l10n.ticketDetailsRefundStatusCompletedDemo,
      TicketRefundStatus.noRefundApplicable =>
        l10n.ticketDetailsRefundStatusNone,
    };
  }

  static String ticketFlexStatusLabel(
    AppLocalizations l10n,
    TicketFlexStatus status,
  ) {
    return switch (status) {
      TicketFlexStatus.none => l10n.ticketDetailsFlexNone,
      TicketFlexStatus.pending => l10n.ticketDetailsFlexPending,
      TicketFlexStatus.approved => l10n.ticketDetailsFlexApproved,
      TicketFlexStatus.rejected => l10n.ticketDetailsFlexRejected,
      TicketFlexStatus.cancelled => l10n.ticketDetailsFlexCancelled,
      TicketFlexStatus.declined => l10n.ticketDetailsFlexDeclined,
      TicketFlexStatus.completed => l10n.ticketDetailsFlexCompleted,
    };
  }

  static AppBadgeTone ticketFlexTone(TicketFlexStatus status) {
    return switch (status) {
      TicketFlexStatus.none => AppBadgeTone.neutral,
      TicketFlexStatus.pending => AppBadgeTone.warning,
      TicketFlexStatus.approved || TicketFlexStatus.completed =>
        AppBadgeTone.info,
      TicketFlexStatus.rejected ||
      TicketFlexStatus.cancelled ||
      TicketFlexStatus.declined => AppBadgeTone.error,
    };
  }

  static String legStatusLabel(
    AppLocalizations l10n,
    TicketLegBoardingStatus status,
  ) {
    return switch (status) {
      TicketLegBoardingStatus.pending => l10n.legStatusPending,
      TicketLegBoardingStatus.boarded => l10n.legStatusBoarded,
      TicketLegBoardingStatus.missed => l10n.legStatusMissed,
      TicketLegBoardingStatus.cancelled => l10n.legStatusCancelled,
      TicketLegBoardingStatus.invalidated => l10n.legStatusInvalidated,
    };
  }

  static AppBadgeTone legStatusTone(TicketLegBoardingStatus status) {
    return switch (status) {
      TicketLegBoardingStatus.pending => AppBadgeTone.info,
      TicketLegBoardingStatus.boarded => AppBadgeTone.success,
      TicketLegBoardingStatus.missed => AppBadgeTone.warning,
      TicketLegBoardingStatus.cancelled ||
      TicketLegBoardingStatus.invalidated => AppBadgeTone.error,
    };
  }
}

/// Shared key-value row for Ticket Details summary cards.
class TicketDetailsKeyValueRow extends StatelessWidget {
  const TicketDetailsKeyValueRow({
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
