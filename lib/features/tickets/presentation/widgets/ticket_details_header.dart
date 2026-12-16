import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_l10n_helper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class TicketDetailsHeader extends StatelessWidget {
  const TicketDetailsHeader({
    super.key,
    required this.details,
    required this.l10n,
    required this.onCopiedBookingId,
    required this.onCopiedTicketNumber,
  });

  final TicketDetailsEntity details;
  final AppLocalizations l10n;
  final VoidCallback onCopiedBookingId;
  final VoidCallback onCopiedTicketNumber;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusLabel = TicketDetailsL10nHelper.ticketStatusLabel(
      l10n,
      details.ticketStatus,
    );
    final statusTone = TicketDetailsL10nHelper.ticketStatusTone(
      details.ticketStatus,
    );

    return AppCard(
      key: const Key('ticket_details_header_card'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(16.0),
            ),
            child: Stack(
              children: <Widget>[
                SizedBox(
                  height: 148.0,
                  width: double.infinity,
                  child: Image.asset(
                    AppAssets.busPhoto1,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: colorScheme.primaryContainer,
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.directions_bus_rounded,
                        size: 48.0,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          AppColors.splashBackgroundFallback.withValues(alpha: 0.08),
                          AppColors.splashBackgroundFallback.withValues(alpha: 0.45),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: AppSpacing.md,
                  right: AppSpacing.md,
                  bottom: AppSpacing.md,
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      Semantics(
                        label: '${l10n.ticketStatusLabel}: $statusLabel',
                        child: AppStatusBadge(
                          key: const Key('ticket_details_status_badge'),
                          label: statusLabel,
                          tone: statusTone,
                        ),
                      ),
                      AppStatusBadge(
                        key: const Key('ticket_details_journey_type_badge'),
                        label: details.isConnecting
                            ? l10n.connectingJourneyBadge
                            : l10n.directJourneyBadge,
                        tone: details.isConnecting
                            ? AppBadgeTone.info
                            : AppBadgeTone.neutral,
                      ),
                      if (details.ticketFlexStatus != TicketFlexStatus.none)
                        AppStatusBadge(
                          key: const Key('ticket_details_flex_badge'),
                          label: TicketDetailsL10nHelper.ticketFlexStatusLabel(
                            l10n,
                            details.ticketFlexStatus,
                          ),
                          tone: TicketDetailsL10nHelper.ticketFlexTone(
                            details.ticketFlexStatus,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Text(
                  l10n.bookingIdLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                AppSpacing.verticalXs,
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Flexible(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SelectableText(
                          details.bookingNumber,
                          key: const Key('ticket_details_booking_number'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    AppSpacing.horizontalXs,
                    IconButton(
                      key: const Key('ticket_details_copy_booking_id_button'),
                      tooltip: l10n.copyBookingIdTooltip,
                      constraints: const BoxConstraints(
                        minWidth: 48.0,
                        minHeight: 48.0,
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 18.0),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: details.bookingNumber),
                        );
                        onCopiedBookingId();
                      },
                    ),
                  ],
                ),
                AppSpacing.verticalSm,
                Divider(height: 1.0, color: colorScheme.outlineVariant),
                AppSpacing.verticalSm,
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Flexible(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SelectableText(
                          '${l10n.ticketNumberLabel}: ${details.ticketNumber}',
                          key: const Key('ticket_details_ticket_number'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    AppSpacing.horizontalXs,
                    IconButton(
                      key: const Key('ticket_details_copy_ticket_number_button'),
                      tooltip: l10n.copyTicketNumberTooltip,
                      constraints: const BoxConstraints(
                        minWidth: 48.0,
                        minHeight: 48.0,
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 16.0),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: details.ticketNumber),
                        );
                        onCopiedTicketNumber();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
