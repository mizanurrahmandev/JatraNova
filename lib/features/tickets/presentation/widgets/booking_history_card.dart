import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_l10n_helper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Booking-level history card aligned with `Screenshot 2026-12-15 031352.png`
/// and JatraNova's shared [AppCard] / [AppStatusBadge] system.
class BookingHistoryCard extends StatelessWidget {
  const BookingHistoryCard({
    super.key,
    required this.entry,
    required this.localeCode,
    required this.l10n,
    required this.onViewDetails,
  });

  final BookingHistoryEntryEntity entry;
  final String localeCode;
  final AppLocalizations l10n;
  final VoidCallback onViewDetails;

  String _pickBusPhotoAsset() {
    final photos = AppAssets.popularBusPhotos;
    final index = entry.bookingNumber.hashCode.abs() % photos.length;
    return photos[index];
  }

  ({String label, AppBadgeTone tone, IconData icon}) _resolvePrimaryBadge() {
    return switch (entry.category) {
      BookingHistoryCategory.upcoming => (
        label: l10n.myTicketsFilterUpcoming,
        tone: AppBadgeTone.info,
        icon: Icons.schedule_rounded,
      ),
      BookingHistoryCategory.completed => (
        label: l10n.myTicketsFilterCompleted,
        tone: AppBadgeTone.success,
        icon: Icons.check_circle_outline_rounded,
      ),
      BookingHistoryCategory.cancelled => (
        label: l10n.ticketStatusCancelled,
        tone: AppBadgeTone.error,
        icon: Icons.cancel_outlined,
      ),
      BookingHistoryCategory.ticketFlex => (
        label: l10n.ticketDetailsFlexCompleted,
        tone: AppBadgeTone.warning,
        icon: Icons.swap_horiz_rounded,
      ),
      BookingHistoryCategory.otherHistory => (
        label: l10n.bookingHistoryOtherStatus,
        tone: AppBadgeTone.neutral,
        icon: Icons.history_rounded,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final badge = _resolvePrimaryBadge();
    final dateTimeFmt = DateFormat.yMMMd(localeCode).add_jm();
    final departureAt = entry.departureAt;
    final routeTitle = entry.routeSummary.isEmpty
        ? entry.bookingNumber
        : entry.routeSummary;
    final secondaryFlex =
        entry.hasTicketFlexActivity &&
            entry.category != BookingHistoryCategory.ticketFlex &&
            entry.ticketFlexSummary != null
        ? entry.ticketFlexSummary!
        : null;
    final bookingStatusText = TicketDetailsL10nHelper.bookingStatusLabel(
      l10n,
      entry.bookingStatus,
    );
    final paymentStatusText = TicketDetailsL10nHelper.bookingPaymentStatusLabel(
      l10n,
      entry.bookingPaymentStatus,
    );
    final transferHub = entry.transferPoint;
    final bufferMinutes = entry.bufferMinutes;

    return AppCard(
      key: Key('booking_history_card_${entry.bookingNumber}'),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Semantics(
                label: '${l10n.ticketDetailsBookingStatusLabel}: ${badge.label}',
                child: AppStatusBadge(
                  key: Key('booking_history_status_${entry.bookingNumber}'),
                  label: badge.label,
                  tone: badge.tone,
                  icon: badge.icon,
                ),
              ),
              if (entry.isConnecting)
                AppStatusBadge(
                  key: Key('booking_history_connecting_${entry.bookingNumber}'),
                  label: l10n.connectingJourneyBadge,
                  tone: AppBadgeTone.info,
                ),
              if (secondaryFlex != null &&
                  secondaryFlex.status != TicketFlexStatus.none)
                AppStatusBadge(
                  key: Key('booking_history_flex_${entry.bookingNumber}'),
                  label: TicketDetailsL10nHelper.ticketFlexStatusLabel(
                    l10n,
                    secondaryFlex.status,
                  ),
                  tone: TicketDetailsL10nHelper.ticketFlexTone(
                    secondaryFlex.status,
                  ),
                ),
            ],
          ),
          AppSpacing.verticalMd,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(12.0),
                child: SizedBox(
                  width: 84.0,
                  height: 64.0,
                  child: Image.asset(
                    _pickBusPhotoAsset(),
                    fit: BoxFit.cover,
                    semanticLabel: entry.operatorSummary.isNotEmpty
                        ? entry.operatorSummary
                        : routeTitle,
                    errorBuilder: (_, _, _) => Container(
                      color: colorScheme.primaryContainer,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.directions_bus_rounded,
                        size: 28.0,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
              AppSpacing.horizontalMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      routeTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      departureAt != null
                          ? dateTimeFmt.format(departureAt)
                          : dateTimeFmt.format(entry.createdAt),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (entry.operatorSummary.isNotEmpty ||
                        entry.coachSummary.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4.0),
                      Text(
                        <String>[
                          if (entry.operatorSummary.isNotEmpty)
                            entry.operatorSummary,
                          if (entry.coachSummary.isNotEmpty) entry.coachSummary,
                        ].join(' • '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          AppSpacing.verticalSm,
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                '${entry.bookingNumber} • $bookingStatusText • $paymentStatusText',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                BookingL10nMapper.formatBdt(entry.totalAmountMinor, localeCode),
                key: Key('booking_history_amount_${entry.bookingNumber}'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
          if (entry.seatSummary.isNotEmpty) ...<Widget>[
            AppSpacing.verticalXs,
            Text(
              l10n.myTicketsSeatsValue(entry.seatSummary),
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (transferHub != null && transferHub.isNotEmpty) ...<Widget>[
            AppSpacing.verticalXs,
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: AppColors.connectingAccent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8.0),
              ),
              child: Text(
                bufferMinutes != null
                    ? l10n.myTicketsTransferHubNote(transferHub, bufferMinutes)
                    : l10n.myTicketsTransferHubOnlyNote(transferHub),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.connectingAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          if (entry.cancellationSummary != null) ...<Widget>[
            AppSpacing.verticalXs,
            Text(
              '${TicketDetailsL10nHelper.refundStatusLabel(l10n, entry.cancellationSummary!.refundStatus)} • ${BookingL10nMapper.formatBdt(entry.cancellationSummary!.totalRefundAmountMinor, localeCode)}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.warning,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          AppSpacing.verticalSm,
          Divider(height: 1.0, color: colorScheme.outlineVariant),
          SizedBox(
            width: double.infinity,
            child: Semantics(
              button: true,
              label: '${l10n.ticketDetailsViewDetailsButton} ${entry.bookingNumber}',
              child: TextButton(
                key: Key('booking_history_view_details_${entry.bookingNumber}'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44.0),
                ),
                onPressed: onViewDetails,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      l10n.ticketDetailsViewDetailsButton,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    AppSpacing.horizontalXs,
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 18.0,
                      color: colorScheme.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
