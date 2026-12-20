import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/localization/bus_type_l10n.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_text_styles.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Authenticated My Tickets summary card aligned with `031236.png`.
///
/// Renders bus banner image, accessible status badge (icon + label), route,
/// departure timestamp, seats (including multi-leg connecting details),
/// QR readiness indicator, and a primary `View Ticket` action.
class MyTicketCard extends StatelessWidget {
  const MyTicketCard({
    super.key,
    required this.ticket,
    required this.localeCode,
    required this.l10n,
    required this.onViewTicket,
    this.canTrackJourney = false,
    this.onTrackJourney,
  });

  final MyTicketSummaryEntity ticket;
  final String localeCode;
  final AppLocalizations l10n;
  final VoidCallback onViewTicket;
  final bool canTrackJourney;
  final VoidCallback? onTrackJourney;

  String _pickBusPhotoAsset() {
    final photos = AppAssets.popularBusPhotos;
    final index = ticket.ticketNumber.hashCode.abs() % photos.length;
    return photos[index];
  }

  String _formatDateTime(DateTime dateTime) {
    return DateFormat.yMMMEd(localeCode).add_jm().format(dateTime);
  }

  ({String label, AppBadgeTone tone, IconData icon}) _resolveStatusBadge() {
    switch (ticket.category) {
      case MyTicketCategory.upcoming:
        return (
          label: l10n.myTicketsFilterUpcoming,
          tone: AppBadgeTone.success,
          icon: Icons.check_circle_outline_rounded,
        );
      case MyTicketCategory.completed:
        return (
          label: l10n.myTicketsFilterCompleted,
          tone: AppBadgeTone.success,
          icon: Icons.check_circle_outline_rounded,
        );
      case MyTicketCategory.history:
        return switch (ticket.ticketStatus) {
          TicketStatus.cancelled => (
            label: l10n.ticketStatusCancelled,
            tone: AppBadgeTone.error,
            icon: Icons.cancel_outlined,
          ),
          TicketStatus.invalidated => (
            label: l10n.ticketStatusInvalidated,
            tone: AppBadgeTone.error,
            icon: Icons.block_rounded,
          ),
          TicketStatus.revokedExchanged => (
            label: l10n.myTicketsTicketFlexRevokedStatus,
            tone: AppBadgeTone.warning,
            icon: Icons.swap_horiz_rounded,
          ),
          TicketStatus.expired => (
            label: l10n.ticketStatusExpired,
            tone: AppBadgeTone.warning,
            icon: Icons.schedule_rounded,
          ),
          TicketStatus.used || TicketStatus.partiallyUsed => (
            label: l10n.myTicketsFilterCompleted,
            tone: AppBadgeTone.info,
            icon: Icons.check_circle_outline_rounded,
          ),
          TicketStatus.issued => (
            label: l10n.ticketStatusIssued,
            tone: AppBadgeTone.neutral,
            icon: Icons.history_rounded,
          ),
        };
    }
  }

  String _resolveSeatsLine() {
    if (ticket.isConnecting && ticket.legs.length >= 2) {
      return l10n.connectingLegSeatsLabel(
        ticket.legs[0].seatNumber,
        ticket.legs[1].seatNumber,
      );
    }
    return l10n.myTicketsSeatsValue(ticket.seatNumbersSummary);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final firstLeg = ticket.legs.isNotEmpty ? ticket.legs.first : null;
    final lastLeg = ticket.legs.isNotEmpty ? ticket.legs.last : null;
    final statusBadge = _resolveStatusBadge();

    final routeText = firstLeg != null && lastLeg != null
        ? '${firstLeg.originName} → ${lastLeg.destinationName}'
        : ticket.ticketNumber;

    final operatorAndBusText = firstLeg != null
        ? '${firstLeg.operatorName} • ${firstLeg.busName} (${BusTypeL10n.resolve(l10n, firstLeg.busType)})'
        : ticket.bookingNumber;

    final transferPoint = firstLeg?.transferPoint;
    final bufferMinutes = firstLeg?.bufferMinutes;
    final transferText = transferPoint == null || transferPoint.isEmpty
        ? null
        : (bufferMinutes != null
              ? l10n.myTicketsTransferHubNote(transferPoint, bufferMinutes)
              : l10n.myTicketsTransferHubOnlyNote(transferPoint));

    return AppCard(
      key: Key('my_tickets_card_${ticket.ticketNumber}'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 132.h,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Image.asset(
                  _pickBusPhotoAsset(),
                  fit: BoxFit.cover,
                  semanticLabel: operatorAndBusText,
                  errorBuilder: (_, _, _) => Container(
                    color: colorScheme.primaryContainer,
                    child: Icon(
                      Icons.directions_bus_rounded,
                      size: 48.sp,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Color(0x66000000),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: AppSpacing.md.h,
                  left: AppSpacing.md.w,
                  right: AppSpacing.md.w,
                  child: Wrap(
                    spacing: AppSpacing.sm.w,
                    runSpacing: AppSpacing.xs.h,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      AppStatusBadge(
                        label: statusBadge.label,
                        tone: statusBadge.tone,
                        icon: statusBadge.icon,
                      ),
                      if (ticket.isConnecting)
                        AppStatusBadge(
                          label: l10n.filterConnecting,
                          tone: AppBadgeTone.info,
                          icon: Icons.alt_route_rounded,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(AppSpacing.lg.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  routeText,
                  style: AppTextStyles.cardTitle(context),
                ),
                AppSpacing.verticalXs,
                Wrap(
                  spacing: AppSpacing.sm.w,
                  runSpacing: AppSpacing.xs.h,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      operatorAndBusText,
                      style: AppTextStyles.bodySmall(context).copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (ticket.category == MyTicketCategory.upcoming ||
                        ticket.hasActiveQr)
                      AppStatusBadge(
                        label: ticket.hasActiveQr
                            ? l10n.myTicketsActiveQrAvailableLabel
                            : l10n.myTicketsNoActiveQrLabel,
                        tone: ticket.hasActiveQr
                            ? AppBadgeTone.info
                            : AppBadgeTone.warning,
                        icon: ticket.hasActiveQr
                            ? Icons.qr_code_2_rounded
                            : Icons.block_rounded,
                      ),
                  ],
                ),
                if (firstLeg != null) ...<Widget>[
                  AppSpacing.verticalSm,
                  _CardMetaRow(
                    icon: Icons.calendar_today_outlined,
                    text: _formatDateTime(firstLeg.departureAt),
                  ),
                ],
                AppSpacing.verticalXs,
                _CardMetaRow(
                  icon: Icons.person_outline_rounded,
                  text: _resolveSeatsLine(),
                ),
                if (ticket.isConnecting && transferText != null) ...<Widget>[
                  AppSpacing.verticalXs,
                  _CardMetaRow(
                    icon: Icons.swap_horiz_rounded,
                    text: transferText,
                    iconColor: AppColors.connectingAccent,
                  ),
                ],
                AppSpacing.verticalMd,
                AppPrimaryButton(
                  key: Key('my_tickets_view_ticket_${ticket.ticketNumber}'),
                  label: l10n.myTicketsViewTicketButton,
                  trailingIcon: Icons.arrow_forward_rounded,
                  onPressed: onViewTicket,
                ),
                if (canTrackJourney && onTrackJourney != null) ...<Widget>[
                  AppSpacing.verticalSm,
                  Semantics(
                    button: true,
                    label: l10n.trackJourneyButton,
                    child: AppSecondaryButton(
                      key: Key(
                        'my_tickets_track_journey_${ticket.ticketNumber}',
                      ),
                      label: l10n.trackJourneyButton,
                      leadingIcon: Icons.alt_route_rounded,
                      onPressed: onTrackJourney,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardMetaRow extends StatelessWidget {
  const _CardMetaRow({
    required this.icon,
    required this.text,
    this.iconColor,
  });

  final IconData icon;
  final String text;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.only(top: 2.h),
          child: Icon(
            icon,
            size: 16.sp,
            color: iconColor ?? colorScheme.primary,
          ),
        ),
        AppSpacing.horizontalSm,
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.bodyMedium(context).copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
