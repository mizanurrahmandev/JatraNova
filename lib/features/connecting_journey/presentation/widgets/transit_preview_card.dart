import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/localization/bus_type_l10n.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Live two-leg Transit corridor card backed by real SQLite [SearchResultItem]
/// data, inspired by the vertical timeline hierarchy in `033448.png` and
/// `033523.png` while preserving the approved same-operator rule.
class TransitPreviewCard extends StatelessWidget {
  const TransitPreviewCard({
    super.key,
    required this.item,
    required this.l10n,
    required this.localeCode,
    required this.onTap,
  });

  final SearchResultItem item;
  final AppLocalizations l10n;
  final String localeCode;
  final VoidCallback onTap;

  String _formatDuration(Duration duration) {
    final numFmt = NumberFormat('#', localeCode);
    final totalMinutes = duration.inMinutes < 0 ? 0 : duration.inMinutes;
    return l10n.durationHoursMinutes(
      numFmt.format(totalMinutes ~/ 60),
      numFmt.format(totalMinutes % 60),
    );
  }

  String _formatBdt(int minorAmount) {
    final major = minorAmount ~/ AppConstants.poishaPerTaka;
    final fmt = NumberFormat('#,##0', localeCode);
    return '৳ ${fmt.format(major)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final timeFmt = DateFormat.jm(localeCode);
    final coachLabel = BusTypeL10n.resolve(l10n, item.busType);

    return AppCard(
      key: Key('transit_preview_card_${item.id}'),
      onTap: onTap,
      padding: EdgeInsets.all(AppSpacing.lg.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 6.w,
                  runSpacing: 6.h,
                  children: <Widget>[
                    _Badge(
                      label: '${l10n.transitChipTwoBuses} • ${l10n.transitChipOneBooking}',
                      bg: AppColors.connectingAccent,
                      fg: AppColors.white,
                    ),
                    _Badge(
                      label: coachLabel,
                      bg: isDark
                          ? AppColors.darkSurfaceSecondary
                          : AppColors.lightIconBgBlue,
                      fg: isDark ? colorScheme.onSurface : AppColors.primary,
                    ),
                  ],
                ),
              ),
              AppSpacing.horizontalSm,
              _Badge(
                label: l10n.seatsCountBadge(item.minAvailableSeats),
                bg: isDark
                    ? AppColors.successSurfaceDark
                    : AppColors.successSurfaceLight,
                fg: isDark ? AppColors.success : AppColors.lightTextPrimary,
                border: isDark ? AppColors.success : AppColors.accent,
              ),
            ],
          ),
          AppSpacing.verticalSm,
          Text(
            item.operatorName,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          AppSpacing.verticalSm,
          if (item.legs.isNotEmpty)
            _LegTimelineRow(
              legOrder: 1,
              routeText:
                  '${item.legs.first.originName} → ${item.legs.first.destinationName}',
              timeText:
                  '${timeFmt.format(item.legs.first.departureAt)} – ${timeFmt.format(item.legs.first.arrivalAt)}',
              dotColor: AppColors.secondary,
            ),
          if (item.hubStopName != null && item.bufferMinutes != null) ...<Widget>[
            Padding(
              padding: EdgeInsets.only(left: 5.w, top: 4.h, bottom: 4.h),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 2.w,
                    height: 22.h,
                    color: AppColors.connectingAccent.withValues(alpha: 0.45),
                  ),
                  AppSpacing.horizontalMd,
                  Flexible(
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurfaceSecondary
                            : AppColors.connectingAccent.withValues(
                                alpha: 0.1,
                              ),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Text(
                        l10n.viaHubWait(
                          item.hubStopName!,
                          _formatDuration(
                            Duration(minutes: item.bufferMinutes!),
                          ),
                        ),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: isDark
                              ? colorScheme.onSurface
                              : AppColors.connectingAccent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (item.legs.length >= 2)
            _LegTimelineRow(
              legOrder: 2,
              routeText:
                  '${item.legs[1].originName} → ${item.legs[1].destinationName}',
              timeText:
                  '${timeFmt.format(item.legs[1].departureAt)} – ${timeFmt.format(item.legs[1].arrivalAt)}',
              dotColor: AppColors.connectingAccent,
            ),
          AppSpacing.verticalMd,
          Divider(height: 1.0, color: colorScheme.outlineVariant),
          AppSpacing.verticalSm,
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.totalDurationLabel(
                        _formatDuration(item.totalDuration),
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      l10n.transitTapToViewDetails,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                _formatBdt(item.totalFareMinor),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.primary,
                ),
              ),
              AppSpacing.horizontalXs,
              Icon(
                Icons.chevron_right_rounded,
                size: 20.sp,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegTimelineRow extends StatelessWidget {
  const _LegTimelineRow({
    required this.legOrder,
    required this.routeText,
    required this.timeText,
    required this.dotColor,
  });

  final int legOrder;
  final String routeText;
  final String timeText;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.only(top: 4.h),
          child: Container(
            width: 12.r,
            height: 12.r,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
        ),
        AppSpacing.horizontalSm,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${l10n.legLabel(legOrder)} • $routeText',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
              Text(
                timeText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.bg,
    required this.fg,
    this.border,
  });

  final String label;
  final Color bg;
  final Color fg;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999.r),
        border: border != null ? Border.all(color: border!) : null,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
