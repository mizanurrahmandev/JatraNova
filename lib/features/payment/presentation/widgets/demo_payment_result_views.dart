import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_state.dart';
import 'package:jatra_nova/features/payment/presentation/widgets/demo_payment_selection_view.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class DemoPaymentSuccessView extends StatelessWidget {
  const DemoPaymentSuccessView({
    super.key,
    required this.state,
    required this.result,
    required this.l10n,
    required this.localeCode,
    required this.horizontalPadding,
    required this.verticalPadding,
    this.onViewETicket,
    required this.onGoToMyTickets,
    required this.onBackToHome,
  });

  final DemoPaymentState state;
  final DemoPaymentResult result;
  final AppLocalizations l10n;
  final String localeCode;
  final double horizontalPadding;
  final double verticalPadding;
  final void Function(ConfirmedTicketSummary ticket)? onViewETicket;
  final VoidCallback onGoToMyTickets;
  final VoidCallback onBackToHome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final localDeparture = result.departureAt.toLocal();
    final dateText = DateFormat.yMMMd(localeCode).format(localDeparture);
    final timeText = DateFormat.jm(localeCode).format(localDeparture);

    return SingleChildScrollView(
      key: const Key('demo_payment_success_view'),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 72.0,
                  height: 72.0,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.successSurfaceDark
                        : AppColors.successSurfaceLight,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 40.0,
                    color: AppColors.success,
                  ),
                ),
              ),
              AppSpacing.verticalMd,
              Text(
                l10n.paymentSuccessfulTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              AppSpacing.verticalXs,
              Text(
                l10n.paymentSuccessfulSubtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              AppSpacing.verticalLg,
              Container(
                key: const Key('demo_payment_booking_id_card'),
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.successSurfaceDark
                      : AppColors.successSurfaceLight,
                  borderRadius: BorderRadius.circular(12.0),
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        l10n.bookingIdLabel,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    AppSpacing.horizontalSm,
                    Expanded(
                      child: SelectableText(
                        result.bookingNumber,
                        key: const Key('demo_payment_committed_booking_number'),
                        textAlign: TextAlign.end,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              AppSpacing.verticalMd,
              AppCard(
                key: const Key('demo_payment_issued_tickets_card'),
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.issuedTicketNumbersTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    AppSpacing.verticalSm,
                    for (var i = 0; i < result.tickets.length; i++) ...<Widget>[
                      if (i > 0) AppSpacing.verticalSm,
                      _IssuedTicketTile(
                        ticket: result.tickets[i],
                        isConnecting: result.isConnecting,
                        l10n: l10n,
                        localeCode: localeCode,
                        onTap: onViewETicket == null
                            ? null
                            : () => onViewETicket!(result.tickets[i]),
                      ),
                    ],
                  ],
                ),
              ),
              if (!state.isAuthenticated) ...<Widget>[
                AppSpacing.verticalMd,
                _InfoNoticeBanner(
                  bannerKey: const Key('demo_payment_guest_lookup_notice'),
                  icon: Icons.badge_outlined,
                  message: l10n.guestLookupHintNotice,
                ),
              ],
              AppSpacing.verticalMd,
              AppCard(
                key: const Key('demo_payment_journey_details_card'),
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            l10n.journeyDetailsTitle,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        AppSpacing.horizontalSm,
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer.withValues(
                                alpha: 0.65,
                              ),
                              borderRadius: BorderRadius.circular(999.0),
                            ),
                            child: Text(
                              result.isConnecting
                                  ? l10n.connectingJourneyBadge
                                  : l10n.directJourneyBadge,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    AppSpacing.verticalSm,
                    Text(
                      '${result.originCity} → ${result.destinationCity}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    AppSpacing.verticalXs,
                    Text(
                      result.isConnecting && result.leg2BusName != null
                          ? '${result.leg1BusName} + ${result.leg2BusName}'
                          : result.leg1BusName,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (result.hubStopName != null &&
                        result.hubStopName!.isNotEmpty) ...<Widget>[
                      AppSpacing.verticalXs,
                      Text(
                        l10n.transferHubLabel(result.hubStopName!),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.connectingAccent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    AppSpacing.verticalSm,
                    Divider(height: 1.0, color: colorScheme.outlineVariant),
                    AppSpacing.verticalSm,
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '$dateText • $timeText',
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                        AppSpacing.horizontalSm,
                        Flexible(
                          child: Text(
                            BookingL10nMapper.formatBdt(
                              result.totalAmountMinor,
                              localeCode,
                            ),
                            textAlign: TextAlign.end,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              AppSpacing.verticalLg,
              if (result.tickets.isNotEmpty) ...<Widget>[
                AppPrimaryButton(
                  key: const Key('demo_payment_view_e_ticket_button'),
                  label: l10n.viewETicketButton,
                  leadingIcon: Icons.qr_code_2_rounded,
                  onPressed: onViewETicket == null
                      ? null
                      : () => onViewETicket!(result.tickets.first),
                ),
                AppSpacing.verticalSm,
              ],
              AppSecondaryButton(
                key: const Key('demo_payment_go_to_tickets_button'),
                label: l10n.goToMyTicketsButton,
                onPressed: onGoToMyTickets,
              ),
              AppSpacing.verticalSm,
              AppSecondaryButton(
                key: const Key('demo_payment_back_home_button'),
                label: l10n.backToHomeButton,
                onPressed: onBackToHome,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IssuedTicketTile extends StatelessWidget {
  const _IssuedTicketTile({
    required this.ticket,
    required this.isConnecting,
    required this.l10n,
    required this.localeCode,
    this.onTap,
  });

  final ConfirmedTicketSummary ticket;
  final bool isConnecting;
  final AppLocalizations l10n;
  final String localeCode;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final seatSummary = isConnecting && ticket.leg2SeatNumber != null
        ? '${l10n.legLabel(1)}: ${ticket.leg1SeatNumber} • ${l10n.legLabel(2)}: ${ticket.leg2SeatNumber}'
        : l10n.assignedSeatLabel(ticket.leg1SeatNumber);

    return InkWell(
      key: Key('demo_payment_ticket_tile_${ticket.ticketNumber}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(8.0),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SelectableText(
                    ticket.ticketNumber,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    ticket.holderName,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    seatSummary,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            AppSpacing.horizontalSm,
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  BookingL10nMapper.formatBdt(
                    ticket.originalTicketPriceMinor,
                    localeCode,
                  ),
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (onTap != null) ...<Widget>[
                  const SizedBox(height: 4.0),
                  Icon(
                    Icons.qr_code_2_rounded,
                    size: 18.0,
                    color: colorScheme.primary,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoNoticeBanner extends StatelessWidget {
  const _InfoNoticeBanner({
    required this.bannerKey,
    required this.icon,
    required this.message,
  });

  final Key bannerKey;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      key: bannerKey,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 20.0, color: colorScheme.primary),
          AppSpacing.horizontalSm,
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DemoPaymentFailureResultView extends StatelessWidget {
  const DemoPaymentFailureResultView({
    super.key,
    required this.state,
    required this.isCancelled,
    required this.l10n,
    required this.localeCode,
    required this.horizontalPadding,
    required this.verticalPadding,
    required this.onTryAgain,
    required this.onGoToHome,
  });

  final DemoPaymentState state;
  final bool isCancelled;
  final AppLocalizations l10n;
  final String localeCode;
  final double horizontalPadding;
  final double verticalPadding;
  final VoidCallback onTryAgain;
  final VoidCallback onGoToHome;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final accentColor = isCancelled ? AppColors.warning : AppColors.error;
    final surfaceColor = isCancelled
        ? (isDark
              ? AppColors.warningSurfaceDark
              : AppColors.warningSurfaceLight)
        : (isDark
              ? AppColors.destructiveSurfaceDark
              : AppColors.destructiveSurfaceLight);

    final String detailText;
    if (state.bannerFailure != null) {
      detailText = BookingL10nMapper.resolveFailureMessage(
        l10n,
        state.bannerFailure,
      );
    } else if (isCancelled) {
      detailText = l10n.paymentCancelledDetailBanner;
    } else {
      detailText = l10n.paymentFailedDetailBanner;
    }

    return Column(
      key: Key(
        isCancelled
            ? 'demo_payment_cancelled_view'
            : 'demo_payment_failed_view',
      ),
      children: <Widget>[
        if (state.hasActiveHold)
          DemoPaymentHoldTimerBar(
            remainingSeconds: state.remainingHoldSeconds,
            localeCode: localeCode,
            l10n: l10n,
          ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 72.0,
                        height: 72.0,
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isCancelled
                              ? Icons.cancel_outlined
                              : Icons.close_rounded,
                          size: 40.0,
                          color: accentColor,
                        ),
                      ),
                    ),
                    AppSpacing.verticalMd,
                    Text(
                      isCancelled
                          ? l10n.paymentCancelledTitle
                          : l10n.paymentFailedTitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    AppSpacing.verticalSm,
                    Text(
                      isCancelled
                          ? l10n.paymentCancelledSubtitle
                          : l10n.paymentFailedSubtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    AppSpacing.verticalLg,
                    Container(
                      key: const Key('demo_payment_error_detail_banner'),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(12.0),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            Icons.info_outline_rounded,
                            size: 20.0,
                            color: accentColor,
                          ),
                          AppSpacing.horizontalSm,
                          Expanded(
                            child: Text(
                              detailText,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppSpacing.verticalXl,
                    AppPrimaryButton(
                      key: const Key('demo_payment_try_again_button'),
                      label: l10n.tryAgainButton,
                      onPressed: onTryAgain,
                    ),
                    AppSpacing.verticalSm,
                    AppSecondaryButton(
                      key: const Key('demo_payment_go_home_button'),
                      label: l10n.goToHomeButton,
                      onPressed: onGoToHome,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
