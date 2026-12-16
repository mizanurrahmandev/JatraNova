import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/localization/bus_type_l10n.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/qr_matrix_widget.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class ETicketHeroQrCard extends StatelessWidget {
  const ETicketHeroQrCard({
    super.key,
    required this.ticket,
    required this.l10n,
    required this.localeCode,
    required this.onCopiedBookingId,
  });

  final ETicketEntity ticket;
  final AppLocalizations l10n;
  final String localeCode;
  final VoidCallback onCopiedBookingId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final firstLeg = ticket.legs.isNotEmpty ? ticket.legs.first : null;
    final lastLeg = ticket.legs.isNotEmpty ? ticket.legs.last : null;
    final routeTitle = (firstLeg != null && lastLeg != null)
        ? '${firstLeg.originName} → ${lastLeg.destinationName}'
        : '';
    final departureText = firstLeg != null
        ? '${DateFormat.yMMMd(localeCode).format(firstLeg.departureAt)} • ${DateFormat.jm(localeCode).format(firstLeg.departureAt)}'
        : '';

    return AppCard(
      key: const Key('e_ticket_hero_qr_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (ticket.hasValidQr)
            QrMatrixWidget(
              matrix: ticket.qrMatrix!,
              semanticLabel: l10n.qrCodeSemanticLabel,
            )
          else
            _QrUnavailableBox(
              qrState: ticket.qrState,
              l10n: l10n,
            ),
          AppSpacing.verticalLg,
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
                child: SelectableText(
                  ticket.bookingNumber,
                  key: const Key('e_ticket_booking_number'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                key: const Key('e_ticket_copy_booking_id_button'),
                tooltip: l10n.copyBookingIdTooltip,
                icon: const Icon(Icons.copy_rounded, size: 18.0),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: ticket.bookingNumber));
                  onCopiedBookingId();
                },
              ),
            ],
          ),
          AppSpacing.verticalXs,
          Text(
            '${l10n.ticketNumberLabel}: ${ticket.ticketNumber}',
            key: const Key('e_ticket_ticket_number'),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          AppSpacing.verticalSm,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            alignment: WrapAlignment.center,
            children: <Widget>[
              AppStatusBadge(
                key: const Key('e_ticket_status_badge'),
                label: _resolveTicketStatusLabel(l10n, ticket.ticketStatus),
                tone: _resolveTicketStatusTone(ticket.ticketStatus),
              ),
              AppStatusBadge(
                label: ticket.isConnecting
                    ? l10n.connectingJourneyBadge
                    : l10n.directJourneyBadge,
                tone: ticket.isConnecting
                    ? AppBadgeTone.info
                    : AppBadgeTone.neutral,
              ),
            ],
          ),
          if (routeTitle.isNotEmpty) ...<Widget>[
            AppSpacing.verticalMd,
            Divider(height: 1.0, color: colorScheme.outlineVariant),
            AppSpacing.verticalMd,
            Icon(
              Icons.directions_bus_rounded,
              size: 22.0,
              color: colorScheme.primary,
            ),
            AppSpacing.verticalXs,
            Text(
              routeTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            if (departureText.isNotEmpty) ...<Widget>[
              AppSpacing.verticalXs,
              Text(
                departureText,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
          if (ticket.hasValidQr) ...<Widget>[
            AppSpacing.verticalMd,
            Container(
              key: const Key('e_ticket_show_qr_notice'),
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.32),
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.info_outline_rounded,
                    size: 20.0,
                    color: colorScheme.primary,
                  ),
                  AppSpacing.horizontalSm,
                  Expanded(
                    child: Text(
                      l10n.showQrToBusStaffNotice,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QrUnavailableBox extends StatelessWidget {
  const _QrUnavailableBox({
    required this.qrState,
    required this.l10n,
  });

  final ETicketQrState qrState;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final message = switch (qrState) {
      ETicketQrState.revokedOrMissing => l10n.qrRevokedOrMissingMessage,
      ETicketQrState.decryptionFailed => l10n.qrDecryptFailedMessage,
      ETicketQrState.notEligibleStatus => l10n.qrNotEligibleStatusMessage,
      ETicketQrState.valid => '',
    };

    return Container(
      key: const Key('e_ticket_qr_unavailable_banner'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.destructiveSurfaceDark
            : AppColors.destructiveSurfaceLight,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.qr_code_2_rounded,
            size: 40.0,
            color: AppColors.error,
          ),
          AppSpacing.verticalSm,
          Text(
            l10n.qrUnavailableTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              color: AppColors.error,
              fontWeight: FontWeight.w800,
            ),
          ),
          AppSpacing.verticalXs,
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class ETicketPassengerSummaryCard extends StatelessWidget {
  const ETicketPassengerSummaryCard({
    super.key,
    required this.ticket,
    required this.l10n,
    required this.localeCode,
  });

  final ETicketEntity ticket;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return AppCard(
      key: const Key('e_ticket_passenger_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.ticketSummaryTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          AppSpacing.verticalSm,
          Divider(height: 1.0, color: colorScheme.outlineVariant),
          AppSpacing.verticalSm,
          _DetailRow(
            label: l10n.passengerNameLabel,
            value: ticket.holderName,
          ),
          _DetailRow(
            label: l10n.phoneHint,
            value: ticket.maskedHolderMobile,
          ),
          _DetailRow(
            label: l10n.ticketPriceLabel,
            value: BookingL10nMapper.formatBdt(
              ticket.originalTicketPriceMinor,
              localeCode,
            ),
          ),
          _DetailRow(
            label: l10n.issuedAtLabel,
            value: DateFormat.yMMMd(
              localeCode,
            ).add_jm().format(ticket.issuedAt),
          ),
        ],
      ),
    );
  }
}

class ETicketLegCard extends StatelessWidget {
  const ETicketLegCard({
    super.key,
    required this.leg,
    required this.isConnecting,
    required this.l10n,
    required this.localeCode,
  });

  final ETicketLegEntity leg;
  final bool isConnecting;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateFmt = DateFormat.yMMMd(localeCode).add_jm();

    return AppCard(
      key: Key('e_ticket_leg_card_${leg.legOrder}'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  isConnecting
                      ? l10n.journeyLegLabel(leg.legOrder)
                      : l10n.journeyDetailsTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              AppSpacing.horizontalSm,
              AppStatusBadge(
                label: _resolveLegStatusLabel(l10n, leg.boardingStatus),
                tone: _resolveLegTone(leg.boardingStatus),
              ),
            ],
          ),
          AppSpacing.verticalXs,
          Text(
            '${leg.originName} → ${leg.destinationName}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.primary,
            ),
          ),
          AppSpacing.verticalSm,
          Divider(height: 1.0, color: colorScheme.outlineVariant),
          AppSpacing.verticalSm,
          _DetailRow(label: leg.operatorName, value: leg.busName),
          _DetailRow(
            label: l10n.busTypeSection,
            value: BusTypeL10n.resolve(l10n, leg.busType),
          ),
          _DetailRow(label: l10n.seatLabel, value: leg.seatNumber),
          _DetailRow(
            label: l10n.boardingPointLabel,
            value: leg.boardingPoint,
          ),
          _DetailRow(label: l10n.dropOffPointLabel, value: leg.dropOffPoint),
          _DetailRow(
            label: l10n.departureLabel,
            value: dateFmt.format(leg.departureAt),
          ),
          _DetailRow(
            label: l10n.arrivalLabel,
            value: dateFmt.format(leg.arrivalAt),
          ),
          if (leg.transferPoint != null &&
              leg.transferPoint!.isNotEmpty) ...<Widget>[
            AppSpacing.verticalSm,
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.connectingAccent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8.0),
              ),
              child: Text(
                leg.bufferMinutes != null
                    ? '${l10n.transferHubLabel(leg.transferPoint!)} • ${BookingL10nMapper.formatDuration(l10n, Duration(minutes: leg.bufferMinutes!), localeCode)}'
                    : l10n.transferHubLabel(leg.transferPoint!),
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

class ETicketSafeJourneyBanner extends StatelessWidget {
  const ETicketSafeJourneyBanner({
    super.key,
    required this.l10n,
  });

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const Key('e_ticket_safe_journey_banner'),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[AppColors.heroGradientStart, AppColors.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14.0),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(10.0),
            child: Image.asset(
              AppAssets.busPhoto1,
              width: 72.0,
              height: 52.0,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 72.0,
                height: 52.0,
                color: AppColors.white.withValues(alpha: 0.15),
                child: const Icon(
                  Icons.directions_bus_rounded,
                  color: AppColors.white,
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
                  l10n.haveASafeJourneyBanner,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2.0),
                Text(
                  l10n.demoTicketNotice,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.white.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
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
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _resolveTicketStatusLabel(AppLocalizations l10n, TicketStatus status) {
  return switch (status) {
    TicketStatus.issued => l10n.ticketStatusIssued,
    TicketStatus.used => l10n.ticketStatusUsed,
    TicketStatus.partiallyUsed => l10n.ticketStatusPartiallyUsed,
    TicketStatus.expired => l10n.ticketStatusExpired,
    TicketStatus.revokedExchanged => l10n.ticketStatusRevokedExchanged,
    TicketStatus.cancelled => l10n.ticketStatusCancelled,
    TicketStatus.invalidated => l10n.ticketStatusInvalidated,
  };
}

AppBadgeTone _resolveTicketStatusTone(TicketStatus status) {
  return switch (status) {
    TicketStatus.issued => AppBadgeTone.success,
    TicketStatus.used => AppBadgeTone.info,
    TicketStatus.partiallyUsed || TicketStatus.expired => AppBadgeTone.warning,
    TicketStatus.revokedExchanged ||
    TicketStatus.cancelled ||
    TicketStatus.invalidated => AppBadgeTone.error,
  };
}

String _resolveLegStatusLabel(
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

AppBadgeTone _resolveLegTone(TicketLegBoardingStatus status) {
  return switch (status) {
    TicketLegBoardingStatus.pending => AppBadgeTone.info,
    TicketLegBoardingStatus.boarded => AppBadgeTone.success,
    TicketLegBoardingStatus.missed => AppBadgeTone.warning,
    TicketLegBoardingStatus.cancelled ||
    TicketLegBoardingStatus.invalidated => AppBadgeTone.error,
  };
}
