import 'package:flutter/material.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';

/// Centralized typography hierarchy aligned with the verified Home Screen
/// scale and wired into [AppTheme.light] and [AppTheme.dark].
///
/// Uses platform default font resolution for both English (`en`) and Bangla
/// (`bn`) with generous line heights to avoid Bengali diacritic clipping, and
/// uses theme-aware colors via [TextTheme] and [Theme.of(context)].
abstract final class AppTextStyles {
  static const TextStyle _displayHeroBase = TextStyle(
    fontSize: 27,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
    height: 1.15,
  );

  static const TextStyle _headlineBase = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.3,
    height: 1.22,
  );

  static const TextStyle _sectionTitleBase = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.2,
    height: 1.25,
  );

  static const TextStyle _cardTitleBase = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.30,
  );

  static const TextStyle _titleSmallBase = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.30,
  );

  static const TextStyle _bodyLargeBase = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.38,
  );

  static const TextStyle _bodyMediumBase = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.40,
  );

  static const TextStyle _bodySmallBase = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    height: 1.38,
  );

  static const TextStyle _buttonLabelBase = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );

  static const TextStyle _labelBase = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.30,
  );

  static const TextStyle _captionBase = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.25,
  );

  /// Light [TextTheme] wired into `AppTheme.light`.
  static TextTheme get lightTextTheme =>
      textTheme(brightness: Brightness.light);

  /// Dark [TextTheme] wired into `AppTheme.dark`.
  static TextTheme get darkTextTheme => textTheme(brightness: Brightness.dark);

  /// Builds a theme-aware Material 3 [TextTheme] for [brightness].
  static TextTheme textTheme({required Brightness brightness}) {
    final isDark = brightness == Brightness.dark;
    final primary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return TextTheme(
      displaySmall: _displayHeroBase.copyWith(color: primary),
      headlineSmall: _headlineBase.copyWith(color: primary),
      titleLarge: _sectionTitleBase.copyWith(color: primary),
      titleMedium: _cardTitleBase.copyWith(color: primary),
      titleSmall: _titleSmallBase.copyWith(color: primary),
      bodyLarge: _bodyLargeBase.copyWith(color: primary),
      bodyMedium: _bodyMediumBase.copyWith(color: secondary),
      bodySmall: _bodySmallBase.copyWith(color: muted),
      labelLarge: _buttonLabelBase.copyWith(color: primary),
      labelMedium: _labelBase.copyWith(color: secondary),
      labelSmall: _captionBase.copyWith(color: muted),
    );
  }

  /// Display / Hero heading style resolved from `Theme.of(context).textTheme`.
  static TextStyle displayHero(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.displaySmall ??
        _displayHeroBase.copyWith(color: theme.colorScheme.onSurface);
  }

  /// Screen / Modal headline style resolved from `Theme.of(context).textTheme`.
  static TextStyle headline(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.headlineSmall ??
        _headlineBase.copyWith(color: theme.colorScheme.onSurface);
  }

  /// Section heading style resolved from `Theme.of(context).textTheme`.
  static TextStyle sectionTitle(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.titleLarge ??
        _sectionTitleBase.copyWith(color: theme.colorScheme.onSurface);
  }

  /// Card title style resolved from `Theme.of(context).textTheme`.
  static TextStyle cardTitle(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.titleMedium ??
        _cardTitleBase.copyWith(color: theme.colorScheme.onSurface);
  }

  /// Emphasized primary body style resolved from `Theme.of(context).textTheme`.
  static TextStyle bodyLarge(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.bodyLarge ??
        _bodyLargeBase.copyWith(color: theme.colorScheme.onSurface);
  }

  /// Standard body copy style resolved from `Theme.of(context).textTheme`.
  static TextStyle bodyMedium(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.bodyMedium ??
        _bodyMediumBase.copyWith(color: theme.colorScheme.onSurface);
  }

  /// Compact supporting body style resolved from `Theme.of(context).textTheme`.
  static TextStyle bodySmall(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.bodySmall ??
        _bodySmallBase.copyWith(color: theme.colorScheme.onSurfaceVariant);
  }

  /// Form / badge label style resolved from `Theme.of(context).textTheme`.
  static TextStyle label(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.labelMedium ??
        _labelBase.copyWith(color: theme.colorScheme.onSurface);
  }

  /// Micro caption / pill text style resolved from `Theme.of(context).textTheme`.
  static TextStyle caption(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.labelSmall ??
        _captionBase.copyWith(color: theme.colorScheme.onSurfaceVariant);
  }

  /// Button CTA label style resolved from `Theme.of(context).textTheme`.
  static TextStyle buttonLabel(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.labelLarge ??
        _buttonLabelBase.copyWith(color: theme.colorScheme.onPrimary);
  }
}
