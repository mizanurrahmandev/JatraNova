import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_l10n_helper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class TicketDetailsPassengerSection extends StatelessWidget {
  const TicketDetailsPassengerSection({
    super.key,
    required this.details,
    required this.l10n,
  });

  final TicketDetailsEntity details;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final seatSummary = details.isConnecting
        ? details.legs
              .map(
                (leg) => l10n.ticketDetailsConnectingLegSeat(
                  leg.legOrder,
                  leg.seatNumber,
                ),
              )
              .join(' • ')
        : details.seatNumbersSummary;

    return AppCard(
      key: const Key('ticket_details_passenger_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.info_outline_rounded,
                size: 20.0,
                color: colorScheme.primary,
              ),
              AppSpacing.horizontalSm,
              Expanded(
                child: Text(
                  l10n.ticketDetailsPassengerInfoTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.verticalSm,
          Divider(height: 1.0, color: colorScheme.outlineVariant),
          AppSpacing.verticalSm,
          TicketDetailsKeyValueRow(
            label: l10n.passengerNameLabel,
            value: details.holderName,
          ),
          TicketDetailsKeyValueRow(
            label: l10n.phoneHint,
            value: details.holderMobile,
          ),
          if (details.holderEmail != null && details.holderEmail!.isNotEmpty)
            TicketDetailsKeyValueRow(
              label: l10n.ticketDetailsEmailLabel,
              value: details.holderEmail!,
            ),
          if (seatSummary.isNotEmpty)
            TicketDetailsKeyValueRow(
              label: l10n.seatLabel,
              value: seatSummary,
            ),
        ],
      ),
    );
  }
}
