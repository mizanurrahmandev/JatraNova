import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_l10n_helper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class TicketDetailsFareSection extends StatelessWidget {
  const TicketDetailsFareSection({
    super.key,
    required this.details,
    required this.l10n,
    required this.localeCode,
  });

  final TicketDetailsEntity details;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateFmt = DateFormat.yMMMd(localeCode).add_jm();
    final payment = details.paymentSummary;
    final cancellation = details.cancellationSummary;

    return AppCard(
      key: const Key('ticket_details_fare_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.fareBreakdownTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          AppSpacing.verticalSm,
          Divider(height: 1.0, color: colorScheme.outlineVariant),
          AppSpacing.verticalSm,
          TicketDetailsKeyValueRow(
            label: l10n.ticketPriceLabel,
            value: BookingL10nMapper.formatBdt(
              details.originalTicketPriceMinor,
              localeCode,
            ),
            valueColor: colorScheme.primary,
            isEmphasized: true,
          ),
          if (details.bookingTotalAmountMinor !=
              details.originalTicketPriceMinor)
            TicketDetailsKeyValueRow(
              label: l10n.ticketDetailsBookingTotalLabel,
              value: BookingL10nMapper.formatBdt(
                details.bookingTotalAmountMinor,
                localeCode,
              ),
            ),
          TicketDetailsKeyValueRow(
            label: l10n.ticketDetailsBookingStatusLabel,
            value: TicketDetailsL10nHelper.bookingStatusLabel(
              l10n,
              details.bookingStatus,
            ),
          ),
          TicketDetailsKeyValueRow(
            label: l10n.ticketDetailsPaymentStatusLabel,
            value: TicketDetailsL10nHelper.bookingPaymentStatusLabel(
              l10n,
              details.bookingPaymentStatus,
            ),
          ),
          if (payment != null) ...<Widget>[
            TicketDetailsKeyValueRow(
              label: l10n.paymentMethodTitle,
              value: TicketDetailsL10nHelper.paymentMethodLabel(
                l10n,
                payment.method,
              ),
            ),
            TicketDetailsKeyValueRow(
              label: l10n.ticketDetailsPaymentAttemptLabel,
              value: TicketDetailsL10nHelper.attemptStatusLabel(
                l10n,
                payment.attemptStatus,
              ),
            ),
            if (payment.completedAt != null)
              TicketDetailsKeyValueRow(
                label: l10n.ticketDetailsPaidAtLabel,
                value: dateFmt.format(payment.completedAt!),
              ),
          ],
          TicketDetailsKeyValueRow(
            label: l10n.issuedAtLabel,
            value: dateFmt.format(details.issuedAt),
          ),
          TicketDetailsKeyValueRow(
            label: l10n.ticketDetailsBookedAtLabel,
            value: dateFmt.format(details.bookingCreatedAt),
          ),
          if (details.ticketFlexStatus != TicketFlexStatus.none)
            TicketDetailsKeyValueRow(
              label: l10n.ticketDetailsTicketFlexStatusLabel,
              value: TicketDetailsL10nHelper.ticketFlexStatusLabel(
                l10n,
                details.ticketFlexStatus,
              ),
            ),
          if (cancellation != null) ...<Widget>[
            AppSpacing.verticalSm,
            Divider(height: 1.0, color: colorScheme.outlineVariant),
            AppSpacing.verticalSm,
            Text(
              l10n.ticketDetailsRefundInfoTitle,
              key: const Key('ticket_details_refund_section_title'),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
              ),
            ),
            AppSpacing.verticalXs,
            TicketDetailsKeyValueRow(
              label: l10n.ticketDetailsRefundAmountLabel(
                cancellation.refundPercentage,
              ),
              value: BookingL10nMapper.formatBdt(
                cancellation.refundAmountMinor,
                localeCode,
              ),
              valueColor: AppColors.warning,
              isEmphasized: true,
            ),
            TicketDetailsKeyValueRow(
              label: l10n.ticketDetailsRefundStatusLabel,
              value: TicketDetailsL10nHelper.refundStatusLabel(
                l10n,
                cancellation.refundStatus,
              ),
            ),
            TicketDetailsKeyValueRow(
              label: l10n.ticketDetailsCancelledAtLabel,
              value: dateFmt.format(cancellation.cancelledAt),
            ),
            if (cancellation.reason != null &&
                cancellation.reason!.isNotEmpty)
              TicketDetailsKeyValueRow(
                label: l10n.ticketDetailsCancelReasonLabel,
                value: cancellation.reason!,
              ),
          ],
        ],
      ),
    );
  }
}
