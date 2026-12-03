import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';

/// Rounded container card for grouping profile and settings menu rows.
class ProfileMenuCard extends StatelessWidget {
  const ProfileMenuCard({
    super.key,
    required this.children,
    this.header,
    this.padding,
  });

  final Widget? header;
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: colorScheme.outlineVariant),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: AppColors.profileCardShadow,
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding ?? EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (header != null) ...<Widget>[
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg.w,
                  AppSpacing.lg.h,
                  AppSpacing.lg.w,
                  AppSpacing.sm.h,
                ),
                child: header,
              ),
              const Divider(height: 1),
            ],
            for (var i = 0; i < children.length; i++) ...<Widget>[
              if (i > 0) const Divider(height: 1),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// Reusable list tile for Profile, Settings, Help, and Legal items.
class ProfileMenuTile extends StatelessWidget {
  const ProfileMenuTile({
    super.key,
    required this.leadingIcon,
    required this.title,
    this.subtitle,
    this.trailingValue,
    this.badgeText,
    this.badgeColor,
    this.showChevron = true,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.iconColor,
    this.iconBackgroundColor,
  });

  final IconData leadingIcon;
  final String title;
  final String? subtitle;
  final String? trailingValue;
  final String? badgeText;
  final Color? badgeColor;
  final bool showChevron;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final Color? iconColor;
  final Color? iconBackgroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final effectiveEnabled = enabled && onTap != null;
    final resolvedIconBg = !enabled
        ? colorScheme.surfaceContainerHighest
        : (iconBackgroundColor ?? colorScheme.primaryContainer);
    final resolvedIconColor = !enabled
        ? colorScheme.onSurfaceVariant
        : (iconColor ?? colorScheme.primary);

    return InkWell(
      onTap: effectiveEnabled ? onTap : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: 56.h),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.lg.w,
            vertical: AppSpacing.md.h,
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 36.w,
                height: 36.w,
                decoration: BoxDecoration(
                  color: resolvedIconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(leadingIcon, size: 19.sp, color: resolvedIconColor),
              ),
              AppSpacing.horizontalMd,
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: enabled
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...<Widget>[
                      SizedBox(height: 2.h),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (badgeText != null && badgeText!.isNotEmpty) ...<Widget>[
                AppSpacing.horizontalSm,
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm.w,
                    vertical: AppSpacing.xs.h,
                  ),
                  decoration: BoxDecoration(
                    color: (badgeColor ?? colorScheme.secondary).withValues(
                      alpha: 0.14,
                    ),
                    borderRadius: BorderRadius.circular(999.r),
                  ),
                  child: Text(
                    badgeText!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: badgeColor ?? colorScheme.secondary,
                    ),
                  ),
                ),
              ],
              if (trailingValue != null &&
                  trailingValue!.isNotEmpty) ...<Widget>[
                AppSpacing.horizontalSm,
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 110.w),
                  child: Text(
                    trailingValue!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: enabled
                          ? colorScheme.secondary
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
              if (trailing != null) ...<Widget>[
                AppSpacing.horizontalSm,
                trailing!,
              ] else if (showChevron) ...<Widget>[
                AppSpacing.horizontalXs,
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20.sp,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
