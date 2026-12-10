import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_text_styles.dart';

/// Semantic visual variants for [AppStatusBadge].
enum AppBadgeTone { info, neutral, success, warning, error }

/// High-contrast, solid-fill status pill badge for Light and Dark themes.
class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({
    super.key,
    required this.label,
    this.tone = AppBadgeTone.info,
    this.icon,
  });

  final String label;
  final AppBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colors = _resolveColors(isDark: isDark);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.sm.w,
        vertical: AppSpacing.xs.h,
      ),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(999.r),
        border: colors.border != null
            ? Border.all(color: colors.border!)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13.sp, color: colors.foreground),
            AppSpacing.horizontalXs,
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption(
                context,
              ).copyWith(fontWeight: FontWeight.w700, color: colors.foreground),
            ),
          ),
        ],
      ),
    );
  }

  ({Color background, Color foreground, Color? border}) _resolveColors({
    required bool isDark,
  }) {
    return switch (tone) {
      AppBadgeTone.info => (
        background: isDark
            ? AppColors.darkNavSelectedPill
            : AppColors.lightIconBgBlue,
        foreground: isDark ? AppColors.darkTextPrimary : AppColors.primary,
        border: isDark ? AppColors.darkCardBorder : null,
      ),
      AppBadgeTone.neutral => (
        background: isDark
            ? AppColors.darkSurfaceSecondary
            : AppColors.lightScaffold,
        foreground: isDark
            ? AppColors.darkTextSecondary
            : AppColors.lightTextSecondary,
        border: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
      ),
      AppBadgeTone.success => (
        background: isDark
            ? AppColors.successSurfaceDark
            : AppColors.successSurfaceLight,
        foreground: isDark ? AppColors.success : AppColors.lightTextPrimary,
        border: isDark ? AppColors.success : AppColors.accent,
      ),
      AppBadgeTone.warning => (
        background: isDark
            ? AppColors.warningSurfaceDark
            : AppColors.warningSurfaceLight,
        foreground: isDark ? AppColors.warning : AppColors.lightTextPrimary,
        border: AppColors.warning,
      ),
      AppBadgeTone.error => (
        background: isDark
            ? AppColors.destructiveSurfaceDark
            : AppColors.destructiveSurfaceLight,
        foreground: isDark ? AppColors.error : AppColors.lightTextPrimary,
        border: AppColors.error,
      ),
    };
  }
}
