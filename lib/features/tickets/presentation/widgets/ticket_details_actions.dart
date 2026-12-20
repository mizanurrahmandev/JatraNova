import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_l10n_helper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class TicketDetailsActions extends StatelessWidget {
  const TicketDetailsActions({
    super.key,
    required this.details,
    required this.l10n,
    required this.isExportingPdf,
    required this.onDownloadPdf,
    required this.onOpenETicket,
    this.canCancelTicket = false,
    this.onCancelTicket,
    this.showViewRefundStatus = false,
    this.onViewRefundStatus,
    this.canStartTicketFlex = false,
    this.onStartTicketFlex,
    this.showManageTicketFlex = false,
    this.onManageTicketFlex,
    this.canTrackJourney = false,
    this.onTrackJourney,
  });

  final TicketDetailsEntity details;
  final AppLocalizations l10n;
  final bool isExportingPdf;
  final VoidCallback onDownloadPdf;
  final VoidCallback onOpenETicket;
  final bool canCancelTicket;
  final VoidCallback? onCancelTicket;
  final bool showViewRefundStatus;
  final VoidCallback? onViewRefundStatus;
  final bool canStartTicketFlex;
  final VoidCallback? onStartTicketFlex;
  final bool showManageTicketFlex;
  final VoidCallback? onManageTicketFlex;
  final bool canTrackJourney;
  final VoidCallback? onTrackJourney;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final showETicketButton =
        details.canOpenETicket && !details.isRevokedFromTicketFlex;
    final showPdfButton =
        details.canExportPdf && !details.isRevokedFromTicketFlex;

    return Column(
      key: const Key('ticket_details_actions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          key: details.hasActiveQr
              ? const Key('ticket_details_qr_ready_banner')
              : const Key('ticket_details_qr_inactive_banner'),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: details.hasActiveQr
                ? colorScheme.primaryContainer.withValues(alpha: 0.35)
                : AppColors.warning.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12.0),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                details.hasActiveQr
                    ? Icons.qr_code_2_rounded
                    : Icons.info_outline_rounded,
                size: 20.0,
                color: details.hasActiveQr
                    ? colorScheme.primary
                    : AppColors.warning,
              ),
              AppSpacing.horizontalSm,
              Expanded(
                child: Text(
                  details.hasActiveQr
                      ? l10n.myTicketsActiveQrAvailableLabel
                      : l10n.ticketDetailsQrUnavailableHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showPdfButton) ...<Widget>[
          AppSpacing.verticalMd,
          Semantics(
            button: true,
            label: l10n.downloadPdfButton,
            child: AppSecondaryButton(
              key: const Key('ticket_details_download_pdf_button'),
              label: l10n.downloadPdfButton,
              leadingIcon: Icons.download_rounded,
              isLoading: isExportingPdf,
              onPressed: onDownloadPdf,
            ),
          ),
        ],
        if (showETicketButton) ...<Widget>[
          AppSpacing.verticalSm,
          Semantics(
            button: true,
            label: l10n.viewETicketButton,
            child: AppPrimaryButton(
              key: const Key('ticket_details_view_e_ticket_button'),
              label: l10n.viewETicketButton,
              leadingIcon: Icons.qr_code_2_rounded,
              onPressed: onOpenETicket,
            ),
          ),
        ],
        if (canTrackJourney && onTrackJourney != null) ...<Widget>[
          AppSpacing.verticalSm,
          Semantics(
            button: true,
            label: l10n.trackJourneyButton,
            child: AppSecondaryButton(
              key: const Key('ticket_details_track_journey_button'),
              label: l10n.trackJourneyButton,
              leadingIcon: Icons.alt_route_rounded,
              onPressed: onTrackJourney,
            ),
          ),
        ],
        if (showViewRefundStatus && onViewRefundStatus != null) ...<Widget>[
          AppSpacing.verticalSm,
          Semantics(
            button: true,
            label: l10n.ticketDetailsViewRefundStatusButton,
            child: AppPrimaryButton(
              key: const Key('ticket_details_view_refund_status_button'),
              label: l10n.ticketDetailsViewRefundStatusButton,
              leadingIcon: Icons.receipt_long_rounded,
              onPressed: onViewRefundStatus,
            ),
          ),
        ],
        if (canStartTicketFlex && onStartTicketFlex != null) ...<Widget>[
          AppSpacing.verticalSm,
          Semantics(
            button: true,
            label: l10n.ticketFlexStartCta,
            child: AppSecondaryButton(
              key: const Key('ticket_details_start_ticket_flex_button'),
              label: l10n.ticketFlexStartCta,
              leadingIcon: Icons.swap_horiz_rounded,
              onPressed: onStartTicketFlex,
            ),
          ),
        ],
        if (showManageTicketFlex && onManageTicketFlex != null) ...<Widget>[
          AppSpacing.verticalSm,
          Container(
            key: const Key('ticket_details_active_flex_banner'),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12.0),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.swap_horiz_rounded,
                  size: 20.0,
                  color: AppColors.warning,
                ),
                AppSpacing.horizontalSm,
                Expanded(
                  child: Text(
                    l10n.ticketDetailsActiveFlexBanner(
                      TicketDetailsL10nHelper.ticketFlexStatusLabel(
                        l10n,
                        details.ticketFlexStatus,
                      ),
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.verticalSm,
          Semantics(
            button: true,
            label: l10n.ticketDetailsViewFlexStatusButton,
            child: AppSecondaryButton(
              key: const Key('ticket_details_manage_ticket_flex_button'),
              label: l10n.ticketDetailsViewFlexStatusButton,
              leadingIcon: Icons.swap_horiz_rounded,
              onPressed: onManageTicketFlex,
            ),
          ),
        ],
        if (canCancelTicket && onCancelTicket != null) ...<Widget>[
          AppSpacing.verticalSm,
          Semantics(
            button: true,
            label: l10n.ticketDetailsCancelTicketButton,
            child: AppPrimaryButton(
              key: const Key('ticket_details_cancel_ticket_button'),
              label: l10n.ticketDetailsCancelTicketButton,
              leadingIcon: Icons.cancel_outlined,
              isDestructive: true,
              onPressed: onCancelTicket,
            ),
          ),
        ],
      ],
    );
  }
}
