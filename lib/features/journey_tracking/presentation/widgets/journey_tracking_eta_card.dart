import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/widgets/journey_tracking_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Displays authoritative scheduled timestamps alongside simulated demo departure,
/// estimated arrival, delay status, and Transit transfer-buffer impact.
class JourneyTrackingEtaCard extends StatelessWidget {
  const JourneyTrackingEtaCard({
    super.key,
    required this.tracking,
    required this.l10n,
    required this.localeCode,
  });

  final JourneyTrackingEntity tracking;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final eta = tracking.etaSummary;
    final hasEta = eta.availability != TrackingEtaAvailability.unavailable;
    final delayBadgeText = eta.isDelayed
        ? JourneyTrackingL10nMapper.formatDelayBadge(
            l10n,
            eta.totalEffectiveDelayMinutes,
            localeCode,
          )
        : l10n.onScheduleLabel;

    final scheduledDep = JourneyTrackingL10nMapper.formatDateTime(
      eta.scheduledDepartureAtUtc,
      localeCode,
    );
    final scheduledArr = JourneyTrackingL10nMapper.formatDateTime(
      eta.scheduledArrivalAtUtc,
      localeCode,
    );
    final estimatedDep = hasEta
        ? JourneyTrackingL10nMapper.formatDateTime(
            eta.simulatedDepartureAtUtc,
            localeCode,
          )
        : '--';
    final estimatedArr = hasEta
        ? JourneyTrackingL10nMapper.formatDateTime(
            eta.simulatedArrivalAtUtc,
            localeCode,
          )
        : '--';

    final transferHub = tracking.isConnecting && tracking.legs.isNotEmpty
        ? (tracking.legs.first.transferPoint ??
              tracking.legs.first.destinationName)
        : null;

    return AppCard(
      key: const Key('journey_tracking_eta_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.sm.w,
            runSpacing: AppSpacing.xs.h,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.schedule_rounded,
                    size: 20.sp,
                    color: colorScheme.primary,
                  ),
                  AppSpacing.horizontalSm,
                  Flexible(
                    child: Text(
                      l10n.estimatedArrivalLabel,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              AppStatusBadge(
                label: delayBadgeText,
                tone: eta.isDelayed
                    ? AppBadgeTone.warning
                    : AppBadgeTone.success,
                icon: eta.isDelayed
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_outline_rounded,
              ),
            ],
          ),
          AppSpacing.verticalMd,
          LayoutBuilder(
            builder: (context, constraints) {
              final useTwoColumns = constraints.maxWidth >= 320;
              final tiles = <Widget>[
                _EtaMetricTile(
                  label: l10n.scheduledDepartureLabel,
                  value: scheduledDep,
                  icon: Icons.departure_board_outlined,
                ),
                _EtaMetricTile(
                  label: l10n.scheduledArrivalLabel,
                  value: scheduledArr,
                  icon: Icons.flag_outlined,
                ),
                _EtaMetricTile(
                  label: l10n.estimatedDepartureLabel,
                  value: estimatedDep,
                  icon: Icons.play_circle_outline_rounded,
                  emphasize: eta.isDelayed,
                ),
                _EtaMetricTile(
                  label: l10n.estimatedArrivalLabel,
                  value: estimatedArr,
                  icon: Icons.access_time_filled_rounded,
                  emphasize: true,
                  isWarning: eta.isDelayed,
                ),
              ];

              if (!useTwoColumns) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (var i = 0; i < tiles.length; i++) ...<Widget>[
                      tiles[i],
                      if (i < tiles.length - 1) AppSpacing.verticalSm,
                    ],
                  ],
                );
              }

              return Column(
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(child: tiles[0]),
                      AppSpacing.horizontalSm,
                      Expanded(child: tiles[1]),
                    ],
                  ),
                  AppSpacing.verticalSm,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(child: tiles[2]),
                      AppSpacing.horizontalSm,
                      Expanded(child: tiles[3]),
                    ],
                  ),
                ],
              );
            },
          ),
          AppSpacing.verticalMd,
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.md.w,
              vertical: AppSpacing.sm.h,
            ),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.timelapse_rounded,
                  size: 16.sp,
                  color: eta.isDelayed
                      ? (isDark ? AppColors.warning : AppColors.accent)
                      : colorScheme.onSurfaceVariant,
                ),
                AppSpacing.horizontalSm,
                Expanded(
                  child: Text(
                    l10n.simulatedDelayLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                AppSpacing.horizontalSm,
                Flexible(
                  child: Text(
                    eta.isDelayed
                        ? JourneyTrackingL10nMapper.formatDelayBadge(
                            l10n,
                            eta.totalEffectiveDelayMinutes,
                            localeCode,
                          )
                        : l10n.onScheduleLabel,
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: eta.isDelayed
                          ? (isDark ? AppColors.warning : AppColors.accent)
                          : AppColors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (tracking.isConnecting &&
              eta.remainingTransferBufferMinutes != null) ...<Widget>[
            AppSpacing.verticalSm,
            Container(
              key: const Key('journey_tracking_transfer_buffer_banner'),
              width: double.infinity,
              padding: EdgeInsets.all(AppSpacing.md.w),
              decoration: BoxDecoration(
                color: eta.isTransferBufferImpacted
                    ? (isDark
                          ? AppColors.warningSurfaceDark
                          : AppColors.warningSurfaceLight)
                    : AppColors.connectingAccent.withValues(
                        alpha: isDark ? 0.16 : 0.08,
                      ),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: eta.isTransferBufferImpacted
                      ? AppColors.warning.withValues(alpha: 0.45)
                      : AppColors.connectingAccent.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        eta.isTransferBufferImpacted
                            ? Icons.warning_amber_rounded
                            : Icons.swap_horiz_rounded,
                        size: 16.sp,
                        color: eta.isTransferBufferImpacted
                            ? AppColors.warning
                            : AppColors.connectingAccent,
                      ),
                      AppSpacing.horizontalSm,
                      Expanded(
                        child: Text(
                          l10n.transferBufferRemaining(
                            JourneyTrackingL10nMapper.formatNumber(
                              eta.remainingTransferBufferMinutes!,
                              localeCode,
                            ),
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (eta.isTransferBufferImpacted &&
                      transferHub != null) ...<Widget>[
                    AppSpacing.verticalXs,
                    Text(
                      l10n.transferBufferImpactedNote(transferHub),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          AppSpacing.verticalSm,
          Text(
            l10n.trackingDemoDisclaimer,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _EtaMetricTile extends StatelessWidget {
  const _EtaMetricTile({
    required this.label,
    required this.value,
    required this.icon,
    this.emphasize = false,
    this.isWarning = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool emphasize;
  final bool isWarning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final accentColor = isWarning
        ? (isDark ? AppColors.warning : AppColors.accent)
        : colorScheme.primary;

    return Container(
      padding: EdgeInsets.all(AppSpacing.sm.w),
      decoration: BoxDecoration(
        color: emphasize
            ? accentColor.withValues(alpha: 0.08)
            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: emphasize
              ? accentColor.withValues(alpha: 0.32)
              : colorScheme.outlineVariant.withValues(alpha: 0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                icon,
                size: 14.sp,
                color: emphasize ? accentColor : colorScheme.onSurfaceVariant,
              ),
              AppSpacing.horizontalXs,
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.verticalXs,
          Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: emphasize ? FontWeight.w700 : FontWeight.w600,
              color: emphasize ? accentColor : colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
