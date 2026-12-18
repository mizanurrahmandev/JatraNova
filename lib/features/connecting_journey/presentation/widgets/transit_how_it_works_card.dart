import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_text_styles.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Concise visual explanation of JatraNova's Same-Operator Transit model
/// (`Bus 1 → Transfer Hub → Bus 2`) styled with unified design tokens.
class TransitHowItWorksCard extends StatelessWidget {
  const TransitHowItWorksCard({super.key, required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final accentTint = isDark
        ? AppColors.darkSurfaceSecondary
        : AppColors.connectingAccent.withValues(alpha: 0.08);
    final accentBorder = AppColors.connectingAccent.withValues(
      alpha: isDark ? 0.55 : 0.28,
    );

    return AppCard(
      key: const Key('transit_how_it_works_card'),
      padding: EdgeInsets.all(AppSpacing.lg.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
            decoration: BoxDecoration(
              color: AppColors.connectingAccent,
              borderRadius: BorderRadius.circular(999.r),
            ),
            child: Text(
              l10n.transitGuideBadge,
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          AppSpacing.verticalSm,
          Text(l10n.transitGuideTitle, style: AppTextStyles.cardTitle(context)),
          AppSpacing.verticalMd,
          Container(
            key: const Key('transit_flow_diagram'),
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
            decoration: BoxDecoration(
              color: accentTint,
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(color: accentBorder),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _FlowStepNode(
                    icon: Icons.directions_bus_rounded,
                    label: l10n.transitNodeBus1,
                    isHighlight: false,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 16.sp,
                    color: AppColors.connectingAccent,
                  ),
                ),
                Expanded(
                  child: _FlowStepNode(
                    icon: Icons.transfer_within_a_station_rounded,
                    label: l10n.transitNodeHub,
                    isHighlight: true,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 16.sp,
                    color: AppColors.connectingAccent,
                  ),
                ),
                Expanded(
                  child: _FlowStepNode(
                    icon: Icons.directions_bus_filled_rounded,
                    label: l10n.transitNodeBus2,
                    isHighlight: false,
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.verticalMd,
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: <Widget>[
              _SummaryChip(
                label: l10n.transitChipTwoBuses,
                isDark: isDark,
                colorScheme: colorScheme,
              ),
              _SummaryChip(
                label: l10n.transitChipOneBooking,
                isDark: isDark,
                colorScheme: colorScheme,
              ),
              _SummaryChip(
                label: l10n.transitChipOneCheckout,
                isDark: isDark,
                colorScheme: colorScheme,
              ),
              _SummaryChip(
                label: l10n.transitChipMasterTicketPerPassenger,
                isDark: isDark,
                colorScheme: colorScheme,
              ),
            ],
          ),
          AppSpacing.verticalMd,
          _RuleBullet(
            icon: Icons.verified_outlined,
            text: l10n.transitRuleSameOperator,
          ),
          AppSpacing.verticalXs,
          _RuleBullet(
            icon: Icons.schedule_rounded,
            text: l10n.transitRuleBufferWindow,
          ),
          AppSpacing.verticalXs,
          _RuleBullet(
            icon: Icons.confirmation_number_outlined,
            text: l10n.transitRuleMasterTicket,
          ),
        ],
      ),
    );
  }
}

class _FlowStepNode extends StatelessWidget {
  const _FlowStepNode({
    required this.icon,
    required this.label,
    required this.isHighlight,
  });

  final IconData icon;
  final String label;
  final bool isHighlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final circleBg = isHighlight
        ? AppColors.connectingAccent
        : (isDark ? colorScheme.surface : AppColors.white);
    final iconColor = isHighlight
        ? AppColors.white
        : (isDark ? colorScheme.onSurface : AppColors.primary);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 36.r,
          height: 36.r,
          decoration: BoxDecoration(
            color: circleBg,
            shape: BoxShape.circle,
            border: isHighlight
                ? null
                : Border.all(color: colorScheme.outlineVariant),
          ),
          child: Icon(icon, size: 18.sp, color: iconColor),
        ),
        SizedBox(height: 6.h),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w600,
            color: isHighlight
                ? (isDark ? colorScheme.onSurface : AppColors.connectingAccent)
                : colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.label,
    required this.isDark,
    required this.colorScheme,
  });

  final String label;
  final bool isDark;
  final ColorScheme colorScheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: isDark
            ? colorScheme.primaryContainer.withValues(alpha: 0.45)
            : AppColors.lightIconBgBlue,
        borderRadius: BorderRadius.circular(999.r),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: isDark ? colorScheme.onSurface : AppColors.primary,
        ),
      ),
    );
  }
}

class _RuleBullet extends StatelessWidget {
  const _RuleBullet({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.only(top: 2.h),
          child: Icon(icon, size: 16.sp, color: AppColors.connectingAccent),
        ),
        AppSpacing.horizontalSm,
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
