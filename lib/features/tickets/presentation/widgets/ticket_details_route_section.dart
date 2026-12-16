import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class TicketDetailsRouteSection extends StatelessWidget {
  const TicketDetailsRouteSection({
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
    final dateFmt = DateFormat.yMMMd(localeCode);
    final timeFmt = DateFormat.jm(localeCode);
    final departureAt = details.departureAt;
    final arrivalAt = details.arrivalAt;
    final transferHub = details.transferPoint;
    final bufferMinutes = details.bufferMinutes;

    return AppCard(
      key: const Key('ticket_details_route_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.journeyDetailsTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          AppSpacing.verticalMd,
          _TimelineEndpoint(
            title: details.originName,
            subtitle: departureAt == null
                ? null
                : '${dateFmt.format(departureAt)} • ${timeFmt.format(departureAt)}',
            dotColor: colorScheme.primary,
            showConnectorBelow: true,
            connectorColor: colorScheme.outlineVariant,
          ),
          if (details.isConnecting &&
              transferHub != null &&
              transferHub.isNotEmpty) ...<Widget>[
            _TimelineTransferNode(
              label: bufferMinutes != null
                  ? l10n.myTicketsTransferHubNote(transferHub, bufferMinutes)
                  : l10n.myTicketsTransferHubOnlyNote(transferHub),
              connectorColor: colorScheme.outlineVariant,
            ),
          ],
          _TimelineEndpoint(
            title: details.destinationName,
            subtitle: arrivalAt == null
                ? null
                : '${dateFmt.format(arrivalAt)} • ${timeFmt.format(arrivalAt)}',
            dotColor: AppColors.secondary,
            showConnectorBelow: false,
            connectorColor: colorScheme.outlineVariant,
          ),
          if (departureAt != null && arrivalAt != null) ...<Widget>[
            AppSpacing.verticalMd,
            Divider(height: 1.0, color: colorScheme.outlineVariant),
            AppSpacing.verticalSm,
            Row(
              children: <Widget>[
                Icon(
                  Icons.schedule_rounded,
                  size: 16.0,
                  color: colorScheme.onSurfaceVariant,
                ),
                AppSpacing.horizontalSm,
                Expanded(
                  child: Text(
                    BookingL10nMapper.formatDuration(
                      l10n,
                      arrivalAt.difference(departureAt),
                      localeCode,
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TimelineEndpoint extends StatelessWidget {
  const _TimelineEndpoint({
    required this.title,
    this.subtitle,
    required this.dotColor,
    required this.showConnectorBelow,
    required this.connectorColor,
  });

  final String title;
  final String? subtitle;
  final Color dotColor;
  final bool showConnectorBelow;
  final Color connectorColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 24.0,
            child: Column(
              children: <Widget>[
                const SizedBox(height: 4.0),
                Container(
                  width: 12.0,
                  height: 12.0,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                if (showConnectorBelow)
                  Expanded(
                    child: Container(
                      width: 2.0,
                      margin: const EdgeInsets.symmetric(vertical: 4.0),
                      color: connectorColor,
                    ),
                  ),
              ],
            ),
          ),
          AppSpacing.horizontalSm,
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: showConnectorBelow ? AppSpacing.md : 0.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title.isEmpty ? '-' : title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2.0),
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineTransferNode extends StatelessWidget {
  const _TimelineTransferNode({
    required this.label,
    required this.connectorColor,
  });

  final String label;
  final Color connectorColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 24.0,
            child: Column(
              children: <Widget>[
                Container(width: 2.0, height: 6.0, color: connectorColor),
                Container(
                  width: 10.0,
                  height: 10.0,
                  decoration: BoxDecoration(
                    color: AppColors.connectingAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: Container(width: 2.0, color: connectorColor),
                ),
              ],
            ),
          ),
          AppSpacing.horizontalSm,
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: AppColors.connectingAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8.0),
                ),
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.connectingAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
