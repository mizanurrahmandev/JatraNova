import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_text_styles.dart';

/// Shared Material 3 light and dark theme configuration for JatraNova.
///
/// Establishes a crisp, solid-surface card foundation (1px outline, zero
/// elevation, no shadow), consistent button and input definitions, and
/// theme-aware [AppTextStyles] typography across light and dark modes.
abstract final class AppTheme {
  /// Edge-to-edge translucent Android/iOS system bars for Light Theme.
  static const SystemUiOverlayStyle lightSystemUiOverlayStyle =
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.lightSurface,
        systemNavigationBarDividerColor: AppColors.lightDivider,
        systemNavigationBarIconBrightness: Brightness.dark,
      );

  /// Edge-to-edge translucent Android/iOS system bars for Dark Theme.
  static const SystemUiOverlayStyle darkSystemUiOverlayStyle =
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.darkSurface,
        systemNavigationBarDividerColor: AppColors.darkDivider,
        systemNavigationBarIconBrightness: Brightness.light,
      );

  /// Resolves the system bar overlay style for [brightness].
  static SystemUiOverlayStyle systemUiOverlayStyleFor(Brightness brightness) {
    return brightness == Brightness.dark
        ? darkSystemUiOverlayStyle
        : lightSystemUiOverlayStyle;
  }

  static ThemeData get light => _buildTheme(
    brightness: Brightness.light,
    colorScheme: const ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.white,
      primaryContainer: AppColors.lightIconBgBlue,
      onPrimaryContainer: AppColors.primary,
      secondary: AppColors.secondary,
      onSecondary: AppColors.white,
      secondaryContainer: AppColors.lightNavSelectedPill,
      onSecondaryContainer: AppColors.primary,
      tertiary: AppColors.accent,
      onTertiary: AppColors.white,
      error: AppColors.error,
      onError: AppColors.white,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightTextPrimary,
      onSurfaceVariant: AppColors.lightTextMuted,
      surfaceContainerHigh: AppColors.lightSurface,
      surfaceContainerHighest: AppColors.lightSurfaceSecondary,
      outline: AppColors.lightCardBorder,
      outlineVariant: AppColors.lightDivider,
    ),
    scaffoldBackground: AppColors.lightScaffold,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textMuted: AppColors.lightTextMuted,
    cardBorder: AppColors.lightCardBorder,
    divider: AppColors.lightDivider,
    inputFill: AppColors.lightSurface,
    elevatedButtonBackground: AppColors.primary,
    disabledBackground: AppColors.lightDisabledBackground,
    disabledForeground: AppColors.lightDisabledForeground,
    outlinedButtonForeground: AppColors.primary,
    navSelectedIndicator: AppColors.lightNavSelectedPill,
  );

  static ThemeData get dark => _buildTheme(
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.secondary,
      onPrimary: AppColors.white,
      primaryContainer: AppColors.darkNavSelectedPill,
      onPrimaryContainer: AppColors.darkTextPrimary,
      secondary: AppColors.accent,
      onSecondary: AppColors.darkScaffold,
      secondaryContainer: AppColors.darkSurfaceSecondary,
      onSecondaryContainer: AppColors.darkTextPrimary,
      tertiary: AppColors.accent,
      onTertiary: AppColors.darkScaffold,
      error: AppColors.error,
      onError: AppColors.white,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkTextPrimary,
      onSurfaceVariant: AppColors.darkTextMuted,
      surfaceContainerHigh: AppColors.darkSurfaceSecondary,
      surfaceContainerHighest: AppColors.darkSurfaceSecondary,
      outline: AppColors.darkCardBorder,
      outlineVariant: AppColors.darkDivider,
    ),
    scaffoldBackground: AppColors.darkScaffold,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: AppColors.darkTextMuted,
    cardBorder: AppColors.darkCardBorder,
    divider: AppColors.darkDivider,
    inputFill: AppColors.darkSurfaceSecondary,
    elevatedButtonBackground: AppColors.secondary,
    disabledBackground: AppColors.darkDisabledBackground,
    disabledForeground: AppColors.darkDisabledForeground,
    outlinedButtonForeground: AppColors.darkTextPrimary,
    navSelectedIndicator: AppColors.darkNavSelectedPill,
  );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme colorScheme,
    required Color scaffoldBackground,
    required Color textPrimary,
    required Color textSecondary,
    required Color textMuted,
    required Color cardBorder,
    required Color divider,
    required Color inputFill,
    required Color elevatedButtonBackground,
    required Color disabledBackground,
    required Color disabledForeground,
    required Color outlinedButtonForeground,
    required Color navSelectedIndicator,
  }) {
    final isDark = brightness == Brightness.dark;
    final textTheme = AppTextStyles.textTheme(brightness: brightness);
    final buttonTextStyle =
        textTheme.labelLarge ??
        const TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
    final systemOverlayStyle = isDark
        ? darkSystemUiOverlayStyle
        : lightSystemUiOverlayStyle;
    final chipSelectedBackground = isDark
        ? AppColors.darkNavSelectedPill
        : AppColors.languageCardSelectedFill;
    final chipSelectedForeground = isDark
        ? AppColors.darkTextPrimary
        : AppColors.primary;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: true,
        systemOverlayStyle: systemOverlayStyle,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: IconThemeData(color: textPrimary),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: cardBorder),
        ),
      ),
      dividerTheme: DividerThemeData(color: divider, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        hintStyle: TextStyle(color: textMuted),
        labelStyle: TextStyle(color: textSecondary),
        prefixIconColor: textMuted,
        suffixIconColor: textMuted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: cardBorder),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.secondary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: elevatedButtonBackground,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: disabledBackground,
          disabledForegroundColor: disabledForeground,
          shadowColor: Colors.transparent,
          minimumSize: const Size(0, 48),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: buttonTextStyle,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: outlinedButtonForeground,
          disabledForegroundColor: disabledForeground,
          side: BorderSide(color: cardBorder),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: buttonTextStyle,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.white;
          }
          return textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith<Color>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.secondary;
          }
          return cardBorder;
        }),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: navSelectedIndicator,
        elevation: 0,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerHighest,
        selectedColor: chipSelectedBackground,
        secondarySelectedColor: chipSelectedBackground,
        disabledColor: disabledBackground,
        checkmarkColor: chipSelectedForeground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        pressElevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelStyle: textTheme.labelMedium?.copyWith(color: textPrimary),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: chipSelectedForeground,
          fontWeight: FontWeight.w600,
        ),
        side: BorderSide(color: cardBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surface,
        modalBackgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        dragHandleColor: textMuted.withValues(alpha: 0.4),
        dragHandleSize: const Size(40, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? AppColors.darkSurfaceSecondary
            : AppColors.primary,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: AppColors.white,
        ),
        actionTextColor: AppColors.accent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: isDark ? cardBorder : Colors.transparent),
        ),
      ),
    );
  }
}
