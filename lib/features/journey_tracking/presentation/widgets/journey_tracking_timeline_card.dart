import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_state_machine.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/widgets/journey_tracking_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Displays Direct single-leg timeline stages or Transit two-leg timelines with
/// the actual transfer hub, waiting status, and Leg 2 gating.
class JourneyTrackingTimelineCard extends StatelessWidget {
  const JourneyTrackingTimelineCard({
    super.key,
    required this.tracking,
    required this.l10n,
    required this.localeCode,
  });

  final JourneyTrackingEntity tracking;
  final AppLocalizations l10n;
  final String localeCode;

  static const List<TrackingLegStage> _leg1Milestones = <TrackingLegStage>[
    TrackingLegStage.scheduled,
    TrackingLegStage.boarding,
    TrackingLegStage.departed,
    TrackingLegStage.inTransit,
    TrackingLegStage.approachingNextStop,
    TrackingLegStage.arrivedAtTransferPoint,
    TrackingLegStage.transferWaiting,
    TrackingLegStage.completed,
  ];

  static const List<TrackingLegStage> _leg2Milestones = <TrackingLegStage>[
    TrackingLegStage.scheduled,
    TrackingLegStage.boarding,
    TrackingLegStage.departed,
    TrackingLegStage.inTransit,
    TrackingLegStage.approachingDestination,
    TrackingLegStage.completed,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (!tracking.isConnecting) {
      final leg = tracking.legs.isNotEmpty ? tracking.legs.first : null;
      return AppCard(
        key: const Key('journey_tracking_timeline_card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.timeline_rounded,
                  size: 20.sp,
                  color: colorScheme.primary,
                ),
                AppSpacing.horizontalSm,
                Expanded(
                  child: Text(
                    l10n.journeyProgressTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            if (leg != null) ...<Widget>[
              AppSpacing.verticalMd,
              _LegSummaryStrip(leg: leg, l10n: l10n),
            ],
            AppSpacing.verticalMd,
            _DirectStageTimeline(tracking: tracking, l10n: l10n),
          ],
        ),
      );
    }

    final leg1 = tracking.legs.isNotEmpty ? tracking.legs.first : null;
    final leg2 = tracking.legs.length > 1 ? tracking.legs[1] : null;
    final transferHub = leg1?.transferPoint ?? leg1?.destinationName ?? '--';

    return Column(
      key: const Key('journey_tracking_timeline_card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (leg1 != null)
          _TransitLegSectionCard(
            key: const Key('journey_tracking_leg_1_card'),
            leg: leg1,
            isLeg2: false,
            isActiveLeg: tracking.activeLegOrder == leg1.legOrder,
            isLocked: false,
            milestones: _leg1Milestones,
            l10n: l10n,
            localeCode: localeCode,
          ),
        if (leg1 != null) ...<Widget>[
          AppSpacing.verticalMd,
          _TransferHubSectionCard(
            transferHub: transferHub,
            tracking: tracking,
            leg1: leg1,
            l10n: l10n,
            localeCode: localeCode,
          ),
        ],
        if (leg2 != null) ...<Widget>[
          AppSpacing.verticalMd,
          _TransitLegSectionCard(
            key: const Key('journey_tracking_leg_2_card'),
            leg: leg2,
            isLeg2: true,
            isActiveLeg: tracking.activeLegOrder == leg2.legOrder,
            isLocked:
                leg1 != null &&
                !leg1.isCompleted &&
                leg2.legStage == TrackingLegStage.scheduled,
            milestones: _leg2Milestones,
            l10n: l10n,
            localeCode: localeCode,
          ),
        ],
      ],
    );
  }
}

class _LegSummaryStrip extends StatelessWidget {
  const _LegSummaryStrip({required this.leg, required this.l10n});

  final JourneyTrackingLegEntity leg;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final busTypeLabel = JourneyTrackingL10nMapper.resolveBusType(
      l10n,
      leg.busType,
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppSpacing.md.w),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Wrap(
        spacing: AppSpacing.md.w,
        runSpacing: AppSpacing.xs.h,
        children: <Widget>[
          Text(
            '${leg.operatorName} • ${leg.busName} ($busTypeLabel)',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          Text(
            '${l10n.boardingPointLabel}: ${leg.boardingPoint}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            '${l10n.seatLabel}: ${leg.seatNumber}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectStageTimeline extends StatelessWidget {
  const _DirectStageTimeline({required this.tracking, required this.l10n});

  final JourneyTrackingEntity tracking;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    const stages = JourneyTrackingStateMachine.directSequence;
    final activeIndex = stages.indexOf(tracking.underlyingActiveStage);
    final resolvedActiveIndex = activeIndex < 0 ? 0 : activeIndex;
    final isPausedOnDelay = tracking.stage == DemoTrackingStage.delayed;

    return Column(
      children: <Widget>[
        for (var i = 0; i < stages.length; i++)
          _TimelineStepRow(
            key: Key('tracking_stage_step_${stages[i].storageKey}'),
            label: JourneyTrackingL10nMapper.stageLabel(l10n, stages[i]),
            statusLabel: i == resolvedActiveIndex && isPausedOnDelay
                ? l10n.trackingStageDelayed
                : null,
            isCompleted: i < resolvedActiveIndex ||
                (tracking.stage == DemoTrackingStage.completed &&
                    i == resolvedActiveIndex),
            isCurrent:
                i == resolvedActiveIndex &&
                tracking.stage != DemoTrackingStage.completed,
            isPausedOnDelay: i == resolvedActiveIndex && isPausedOnDelay,
            isLast: i == stages.length - 1,
          ),
      ],
    );
  }
}

class _TransitLegSectionCard extends StatelessWidget {
  const _TransitLegSectionCard({
    super.key,
    required this.leg,
    required this.isLeg2,
    required this.isActiveLeg,
    required this.isLocked,
    required this.milestones,
    required this.l10n,
    required this.localeCode,
  });

  final JourneyTrackingLegEntity leg;
  final bool isLeg2;
  final bool isActiveLeg;
  final bool isLocked;
  final List<TrackingLegStage> milestones;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final legStageText = JourneyTrackingL10nMapper.legStageLabel(
      l10n,
      leg.legStage,
      isLeg2: isLeg2,
      isPausedOnDelay: leg.isPausedOnDelay,
    );
    final activeMilestoneIndex = milestones.indexOf(leg.legStage);
    final resolvedIndex = activeMilestoneIndex < 0 ? 0 : activeMilestoneIndex;

    return AppCard(
      borderColor: isActiveLeg
          ? colorScheme.primary.withValues(alpha: 0.65)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.sm.w,
            runSpacing: AppSpacing.xs.h,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.start,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.journeyLegLabel(leg.legOrder),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  AppSpacing.verticalXs,
                  Text(
                    '${leg.originName} → ${leg.destinationName}',
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
              Wrap(
                spacing: AppSpacing.xs.w,
                runSpacing: AppSpacing.xs.h,
                children: <Widget>[
                  if (isActiveLeg)
                    AppStatusBadge(
                      label: l10n.activeLegBadge,
                      tone: AppBadgeTone.info,
                    ),
                  AppStatusBadge(
                    label: legStageText,
                    tone: leg.isPausedOnDelay
                        ? AppBadgeTone.warning
                        : (leg.isCompleted
                              ? AppBadgeTone.success
                              : (isActiveLeg
                                    ? AppBadgeTone.info
                                    : AppBadgeTone.neutral)),
                  ),
                ],
              ),
            ],
          ),
          AppSpacing.verticalSm,
          _LegSummaryStrip(leg: leg, l10n: l10n),
          if (leg.delayMinutes > 0) ...<Widget>[
            AppSpacing.verticalSm,
            Row(
              children: <Widget>[
                Icon(
                  Icons.timelapse_rounded,
                  size: 15.sp,
                  color: AppColors.warning,
                ),
                AppSpacing.horizontalXs,
                Text(
                  JourneyTrackingL10nMapper.formatDelayBadge(
                    l10n,
                    leg.delayMinutes,
                    localeCode,
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.warning,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
          if (isLocked) ...<Widget>[
            AppSpacing.verticalSm,
            Container(
              key: const Key('journey_tracking_leg_2_locked_note'),
              width: double.infinity,
              padding: EdgeInsets.all(AppSpacing.sm.w),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 16.sp,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  AppSpacing.horizontalSm,
                  Expanded(
                    child: Text(
                      l10n.legLockedUntilLeg1Note,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          AppSpacing.verticalMd,
          for (var i = 0; i < milestones.length; i++)
            _TimelineStepRow(
              key: Key(
                'tracking_leg_${leg.legOrder}_step_${milestones[i].storageKey}',
              ),
              label: JourneyTrackingL10nMapper.legStageLabel(
                l10n,
                milestones[i],
                isLeg2: isLeg2,
                isPausedOnDelay:
                    i == resolvedIndex && leg.isPausedOnDelay && !leg.isCompleted,
              ),
              isCompleted:
                  i < resolvedIndex ||
                  (leg.isCompleted && i == resolvedIndex),
              isCurrent:
                  !isLocked && i == resolvedIndex && !leg.isCompleted,
              isPausedOnDelay:
                  !isLocked && i == resolvedIndex && leg.isPausedOnDelay,
              isLast: i == milestones.length - 1,
            ),
        ],
      ),
    );
  }
}

class _TransferHubSectionCard extends StatelessWidget {
  const _TransferHubSectionCard({
    required this.transferHub,
    required this.tracking,
    required this.leg1,
    required this.l10n,
    required this.localeCode,
  });

  final String transferHub;
  final JourneyTrackingEntity tracking;
  final JourneyTrackingLegEntity leg1;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final eta = tracking.etaSummary;
    final isTransferStage =
        tracking.underlyingActiveStage ==
            DemoTrackingStage.arrivedAtTransferPoint ||
        tracking.underlyingActiveStage == DemoTrackingStage.transferWaiting;
    final bufferMinutes =
        eta.remainingTransferBufferMinutes ?? leg1.bufferMinutes;

    return AppCard(
      key: const Key('journey_tracking_transfer_hub_card'),
      backgroundColor: AppColors.connectingAccent.withValues(
        alpha: isDark ? 0.16 : 0.08,
      ),
      borderColor: isTransferStage
          ? AppColors.connectingAccent
          : AppColors.connectingAccent.withValues(alpha: 0.35),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.transfer_within_a_station_rounded,
            size: 22.sp,
            color: AppColors.connectingAccent,
          ),
          AppSpacing.horizontalMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: AppSpacing.xs.w,
                  runSpacing: AppSpacing.xs.h,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      l10n.transferHubTitle,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.connectingAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (isTransferStage)
                      AppStatusBadge(
                        label: l10n.transferWaitingLabel,
                        tone: AppBadgeTone.info,
                      ),
                  ],
                ),
                AppSpacing.verticalXs,
                Text(
                  transferHub,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (bufferMinutes != null) ...<Widget>[
                  AppSpacing.verticalXs,
                  Text(
                    l10n.transferBufferRemaining(
                      JourneyTrackingL10nMapper.formatNumber(
                        bufferMinutes,
                        localeCode,
                      ),
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (eta.isTransferBufferImpacted) ...<Widget>[
                  AppSpacing.verticalXs,
                  Text(
                    l10n.transferBufferImpactedNote(transferHub),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isDark ? AppColors.warning : AppColors.accent,
                      fontWeight: FontWeight.w600,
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

class _TimelineStepRow extends StatelessWidget {
  const _TimelineStepRow({
    super.key,
    required this.label,
    required this.isCompleted,
    required this.isCurrent,
    required this.isPausedOnDelay,
    required this.isLast,
    this.statusLabel,
  });

  final String label;
  final String? statusLabel;
  final bool isCompleted;
  final bool isCurrent;
  final bool isPausedOnDelay;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final Color nodeColor;
    if (isPausedOnDelay) {
      nodeColor = AppColors.warning;
    } else if (isCompleted) {
      nodeColor = AppColors.success;
    } else if (isCurrent) {
      nodeColor = colorScheme.primary;
    } else {
      nodeColor = colorScheme.outlineVariant;
    }

    final Color lineColor = isCompleted
        ? AppColors.success.withValues(alpha: 0.65)
        : colorScheme.outlineVariant.withValues(alpha: 0.65);

    return Semantics(
      label: statusLabel != null ? '$label ($statusLabel)' : label,
      selected: isCurrent,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              width: 24.w,
              child: Column(
                children: <Widget>[
                  Container(
                    width: 18.w,
                    height: 18.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (isCompleted || isCurrent)
                          ? nodeColor
                          : Colors.transparent,
                      border: Border.all(
                        color: nodeColor,
                        width: isCurrent ? 2.5 : 2.0,
                      ),
                    ),
                    child: isCompleted
                        ? Icon(
                            Icons.check_rounded,
                            size: 12.sp,
                            color: AppColors.white,
                          )
                        : (isCurrent
                              ? Center(
                                  child: Container(
                                    width: 6.w,
                                    height: 6.w,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: AppColors.white,
                                    ),
                                  ),
                                )
                              : null),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: EdgeInsets.symmetric(vertical: 2.h),
                        color: lineColor,
                      ),
                    ),
                ],
              ),
            ),
            AppSpacing.horizontalSm,
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.md.h),
                child: Wrap(
                  spacing: AppSpacing.xs.w,
                  runSpacing: AppSpacing.xs.h,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: (isCurrent || isCompleted)
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: (isCurrent || isCompleted)
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (statusLabel != null)
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6.w,
                          vertical: 2.h,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.warningSurfaceDark
                              : AppColors.warningSurfaceLight,
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Text(
                          statusLabel!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isDark
                                ? AppColors.warning
                                : AppColors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
