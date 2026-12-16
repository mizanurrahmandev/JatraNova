import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/localization/bus_type_l10n.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_l10n_helper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class TicketDetailsJourneySection extends StatelessWidget {
  const TicketDetailsJourneySection({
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
    final legs = details.legs;
    return Column(
      key: const Key('ticket_details_journey_section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < legs.length; i++) ...<Widget>[
          if (i > 0) AppSpacing.verticalMd,
          _TicketDetailsLegCard(
            leg: legs[i],
            isConnecting: details.isConnecting,
            l10n: l10n,
            localeCode: localeCode,
          ),
        ],
      ],
    );
  }
}

class _TicketDetailsLegCard extends StatelessWidget {
  const _TicketDetailsLegCard({
    required this.leg,
    required this.isConnecting,
    required this.l10n,
    required this.localeCode,
  });

  final GuestTicketLegEntity leg;
  final bool isConnecting;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateFmt = DateFormat.yMMMd(localeCode).add_jm();
    final legStatusText = TicketDetailsL10nHelper.legStatusLabel(
      l10n,
      leg.boardingStatus,
    );

    return AppCard(
      key: Key('ticket_details_leg_card_${leg.legOrder}'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.directions_bus_rounded,
                size: 20.0,
                color: colorScheme.primary,
              ),
              AppSpacing.horizontalSm,
              Expanded(
                child: Text(
                  isConnecting
                      ? l10n.journeyLegLabel(leg.legOrder)
                      : l10n.ticketDetailsOperatorCoachTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              AppSpacing.horizontalSm,
              AppStatusBadge(
                key: Key('ticket_details_leg_status_${leg.legOrder}'),
                label: legStatusText,
                tone: TicketDetailsL10nHelper.legStatusTone(leg.boardingStatus),
              ),
            ],
          ),
          AppSpacing.verticalSm,
          Text(
            leg.operatorName,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2.0),
          Text(
            '${leg.busName} • ${BusTypeL10n.resolve(l10n, leg.busType)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          if (isConnecting) ...<Widget>[
            AppSpacing.verticalXs,
            Text(
              '${leg.originName} → ${leg.destinationName}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          AppSpacing.verticalMd,
          Divider(height: 1.0, color: colorScheme.outlineVariant),
          AppSpacing.verticalSm,
          Row(
            children: <Widget>[
              Icon(
                Icons.event_seat_rounded,
                size: 18.0,
                color: colorScheme.primary,
              ),
              AppSpacing.horizontalSm,
              Expanded(
                child: Text(
                  l10n.seatLabel,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                leg.seatNumber,
                key: Key('ticket_details_leg_seat_${leg.legOrder}'),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          AppSpacing.verticalXs,
          TicketDetailsKeyValueRow(
            label: l10n.boardingPointLabel,
            value: leg.boardingPoint,
          ),
          TicketDetailsKeyValueRow(
            label: l10n.dropOffPointLabel,
            value: leg.dropOffPoint,
          ),
          TicketDetailsKeyValueRow(
            label: l10n.departureLabel,
            value: dateFmt.format(leg.departureAt),
          ),
          TicketDetailsKeyValueRow(
            label: l10n.arrivalLabel,
            value: dateFmt.format(leg.arrivalAt),
          ),
          if (leg.transferPoint != null &&
              leg.transferPoint!.isNotEmpty) ...<Widget>[
            AppSpacing.verticalSm,
            Container(
              key: Key('ticket_details_leg_transfer_${leg.legOrder}'),
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.connectingAccent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8.0),
              ),
              child: Text(
                leg.bufferMinutes != null
                    ? '${l10n.ticketDetailsTransferSummary(leg.transferPoint!)} • ${BookingL10nMapper.formatDuration(l10n, Duration(minutes: leg.bufferMinutes!), localeCode)}'
                    : l10n.ticketDetailsTransferSummary(leg.transferPoint!),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: AppColors.connectingAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
