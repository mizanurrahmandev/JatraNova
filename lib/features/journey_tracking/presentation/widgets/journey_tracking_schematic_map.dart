import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/widgets/journey_tracking_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Responsive offline schematic route progress card powered by [CustomPainter].
///
/// Renders Direct (`Origin → Destination`) and Transit
/// (`Origin → Transfer Hub → Destination`) progress strictly from
/// [JourneyTrackingEntity] without GPS, map tiles, or invented stops.
class JourneyTrackingSchematicMap extends StatelessWidget {
  const JourneyTrackingSchematicMap({
    super.key,
    required this.tracking,
    required this.l10n,
  });

  final JourneyTrackingEntity tracking;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final leg1 = tracking.legs.first;
    final leg2 = tracking.isConnecting && tracking.legs.length >= 2
        ? tracking.legs[1]
        : null;

    final originName = leg1.originName;
    final destinationName = leg2 != null ? leg2.destinationName : leg1.destinationName;
    final transferHubName = tracking.isConnecting
        ? (leg1.transferPoint?.trim().isNotEmpty == true
              ? leg1.transferPoint!.trim()
              : leg1.destinationName)
        : null;

    final progress = tracking.locationSnapshot.progressRatio.clamp(0.0, 1.0);
    final stageText = JourneyTrackingL10nMapper.stageLabel(l10n, tracking.stage);
    final nextStopText = tracking.locationSnapshot.nextStopName;
    final semanticSummary = nextStopText != null && nextStopText.isNotEmpty
        ? '${l10n.trackingSchematicMapTitle}: $originName → ${transferHubName != null ? '$transferHubName → ' : ''}$destinationName. ${l10n.currentStageLabel}: $stageText. ${l10n.nextStopLabel}: $nextStopText.'
        : '${l10n.trackingSchematicMapTitle}: $originName → ${transferHubName != null ? '$transferHubName → ' : ''}$destinationName. ${l10n.currentStageLabel}: $stageText.';

    return Semantics(
      key: const Key('journey_tracking_schematic_semantics'),
      container: true,
      label: semanticSummary,
      child: AppCard(
        key: const Key('journey_tracking_schematic_map'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.alt_route_rounded,
                  size: 18.0,
                  color: colorScheme.primary,
                ),
                AppSpacing.horizontalSm,
                Expanded(
                  child: Text(
                    l10n.trackingSchematicMapTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            AppSpacing.verticalMd,
            SizedBox(
              height: 56.0,
              width: double.infinity,
              child: CustomPaint(
                key: const Key('journey_tracking_schematic_canvas'),
                painter: _JourneySchematicMapPainter(
                  progressRatio: progress,
                  isConnecting: tracking.isConnecting,
                  isDelayed: tracking.isDelayed,
                  isCompleted: tracking.isCompleted,
                  isScheduled: tracking.stage == DemoTrackingStage.scheduled,
                  leg1Completed: leg1.isCompleted,
                  completedColor: AppColors.success,
                  activeColor: tracking.isDelayed
                      ? AppColors.warning
                      : colorScheme.primary,
                  upcomingColor: colorScheme.outlineVariant,
                  surfaceColor: colorScheme.surface,
                  haloColor: (tracking.isDelayed
                          ? AppColors.warning
                          : colorScheme.primary)
                      .withValues(alpha: 0.22),
                  hubAccentColor: AppColors.connectingAccent,
                ),
              ),
            ),
            AppSpacing.verticalXs,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Semantics(
                    label: originName,
                    child: _StopMarkerLabel(
                      key: const Key('schematic_origin_label'),
                      title: originName,
                      subtitle: leg1.boardingPoint,
                      textAlign: TextAlign.start,
                    ),
                  ),
                ),
                if (transferHubName != null) ...<Widget>[
                  AppSpacing.horizontalSm,
                  Expanded(
                    child: Semantics(
                      label: '${l10n.transferHubTitle}: $transferHubName',
                      child: _StopMarkerLabel(
                        key: const Key('schematic_transfer_hub_label'),
                        title: transferHubName,
                        subtitle: l10n.transferHubTitle,
                        textAlign: TextAlign.center,
                        highlightColor: AppColors.connectingAccent,
                      ),
                    ),
                  ),
                ],
                AppSpacing.horizontalSm,
                Expanded(
                  child: Semantics(
                    label: destinationName,
                    child: _StopMarkerLabel(
                      key: const Key('schematic_destination_label'),
                      title: destinationName,
                      subtitle: leg2?.dropOffPoint ?? leg1.dropOffPoint,
                      textAlign: TextAlign.end,
                    ),
                  ),
                ),
              ],
            ),
            AppSpacing.verticalMd,
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                _LegendDotLabel(
                  color: AppColors.success,
                  label: l10n.trackingSchematicCompleted,
                ),
                _LegendDotLabel(
                  color: tracking.isDelayed
                      ? AppColors.warning
                      : colorScheme.primary,
                  label: l10n.trackingSchematicActive,
                ),
                _LegendDotLabel(
                  color: colorScheme.outlineVariant,
                  label: l10n.trackingSchematicUpcoming,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StopMarkerLabel extends StatelessWidget {
  const _StopMarkerLabel({
    super.key,
    required this.title,
    required this.subtitle,
    required this.textAlign,
    this.highlightColor,
  });

  final String title;
  final String subtitle;
  final TextAlign textAlign;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: switch (textAlign) {
        TextAlign.start || TextAlign.left => CrossAxisAlignment.start,
        TextAlign.end || TextAlign.right => CrossAxisAlignment.end,
        _ => CrossAxisAlignment.center,
      },
      children: <Widget>[
        Text(
          title,
          textAlign: textAlign,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: highlightColor ?? colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2.0),
        Text(
          subtitle,
          textAlign: textAlign,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _LegendDotLabel extends StatelessWidget {
  const _LegendDotLabel({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8.0,
          height: 8.0,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6.0),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _JourneySchematicMapPainter extends CustomPainter {
  const _JourneySchematicMapPainter({
    required this.progressRatio,
    required this.isConnecting,
    required this.isDelayed,
    required this.isCompleted,
    required this.isScheduled,
    required this.leg1Completed,
    required this.completedColor,
    required this.activeColor,
    required this.upcomingColor,
    required this.surfaceColor,
    required this.haloColor,
    required this.hubAccentColor,
  });

  final double progressRatio;
  final bool isConnecting;
  final bool isDelayed;
  final bool isCompleted;
  final bool isScheduled;
  final bool leg1Completed;
  final Color completedColor;
  final Color activeColor;
  final Color upcomingColor;
  final Color surfaceColor;
  final Color haloColor;
  final Color hubAccentColor;

  @override
  void paint(Canvas canvas, Size size) {
    const horizontalInset = 18.0;
    final startX = horizontalInset;
    final endX = math.max(horizontalInset + 1.0, size.width - horizontalInset);
    final midX = (startX + endX) / 2.0;
    final centerY = size.height / 2.0;
    final span = endX - startX;
    final progressX = startX + span * progressRatio.clamp(0.0, 1.0);

    // 1. Base dashed upcoming line across the full track.
    final upcomingPaint = Paint()
      ..color = upcomingColor
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const dashWidth = 7.0;
    const dashSpace = 6.0;
    var cursor = startX;
    while (cursor < endX) {
      final segEnd = math.min(cursor + dashWidth, endX);
      canvas.drawLine(
        Offset(cursor, centerY),
        Offset(segEnd, centerY),
        upcomingPaint,
      );
      cursor += dashWidth + dashSpace;
    }

    // 2. Solid completed/progressed line up to progressX.
    if (progressX > startX) {
      final progressedPaint = Paint()
        ..color = isCompleted
            ? completedColor
            : (isDelayed ? activeColor : completedColor)
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(startX, centerY),
        Offset(progressX, centerY),
        progressedPaint,
      );
    }

    // 3. Draw endpoint nodes (origin, optional transfer hub, destination).
    _drawEndpointNode(
      canvas: canvas,
      center: Offset(startX, centerY),
      radius: 7.5,
      fillColor: isScheduled ? surfaceColor : completedColor,
      borderColor: isScheduled ? activeColor : completedColor,
    );

    if (isConnecting) {
      final hubReached = leg1Completed || progressRatio >= 0.50;
      _drawEndpointNode(
        canvas: canvas,
        center: Offset(midX, centerY),
        radius: 8.5,
        fillColor: hubReached ? completedColor : surfaceColor,
        borderColor: hubReached ? completedColor : hubAccentColor,
      );
    }

    _drawEndpointNode(
      canvas: canvas,
      center: Offset(endX, centerY),
      radius: 7.5,
      fillColor: isCompleted ? completedColor : surfaceColor,
      borderColor: isCompleted ? completedColor : upcomingColor,
    );

    // 4. Current active marker indicator at progressX.
    if (!isCompleted) {
      final markerCenter = Offset(progressX, centerY);
      canvas.drawCircle(
        markerCenter,
        14.0,
        Paint()..color = haloColor,
      );
      canvas.drawCircle(
        markerCenter,
        8.5,
        Paint()..color = activeColor,
      );
      canvas.drawCircle(
        markerCenter,
        3.5,
        Paint()..color = surfaceColor,
      );
    }
  }

  void _drawEndpointNode({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required Color fillColor,
    required Color borderColor,
  }) {
    canvas.drawCircle(center, radius, Paint()..color = fillColor);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = borderColor
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _JourneySchematicMapPainter oldDelegate) {
    return oldDelegate.progressRatio != progressRatio ||
        oldDelegate.isConnecting != isConnecting ||
        oldDelegate.isDelayed != isDelayed ||
        oldDelegate.isCompleted != isCompleted ||
        oldDelegate.isScheduled != isScheduled ||
        oldDelegate.leg1Completed != leg1Completed ||
        oldDelegate.completedColor != completedColor ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.upcomingColor != upcomingColor ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.haloColor != haloColor ||
        oldDelegate.hubAccentColor != hubAccentColor;
  }
}
