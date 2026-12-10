import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';

/// Standard flat content card aligned with the Home Screen card foundation.
///
/// Renders a solid theme-aware surface (`ColorScheme.surface`), a crisp 1px
/// `ColorScheme.outline` border, zero elevation, and no default shadow.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius,
    this.backgroundColor,
    this.borderColor,
    this.clipBehavior = Clip.antiAlias,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double? borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;
  final Clip clipBehavior;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final resolvedRadius = borderRadius ?? 16.r;
    final resolvedShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(resolvedRadius),
      side: BorderSide(color: borderColor ?? colorScheme.outline),
    );
    final content = Padding(
      padding: padding ?? EdgeInsets.all(AppSpacing.lg.w),
      child: child,
    );

    return Material(
      color: backgroundColor ?? colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      clipBehavior: clipBehavior,
      shape: resolvedShape,
      child: onTap != null
          ? InkWell(onTap: onTap, customBorder: resolvedShape, child: content)
          : content,
    );
  }
}
