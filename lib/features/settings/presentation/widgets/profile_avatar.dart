import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';

/// Preset avatar descriptors supported without camera/gallery uploads (`PD-B09`).
class _AvatarPreset {
  const _AvatarPreset({
    required this.icon,
    required this.lightBackground,
    required this.lightForeground,
    required this.darkBackground,
    required this.darkForeground,
  });

  final IconData icon;
  final Color lightBackground;
  final Color lightForeground;
  final Color darkBackground;
  final Color darkForeground;
}

/// Displays either a guest avatar, a recognized preset avatar, or an
/// initials-based fallback avatar when `avatarKey` is `'initials'` or unknown.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.fullName,
    this.avatarKey = 'initials',
    this.isGuest = false,
    this.radius,
  });

  final String fullName;
  final String avatarKey;
  final bool isGuest;
  final double? radius;

  static const Map<String, _AvatarPreset> _presets = <String, _AvatarPreset>{
    ProfileAvatarPresets.traveler: _AvatarPreset(
      icon: Icons.directions_bus_rounded,
      lightBackground: AppColors.lightIconBgBlue,
      lightForeground: AppColors.primary,
      darkBackground: AppColors.darkIconBgBlue,
      darkForeground: AppColors.darkTextPrimary,
    ),
    ProfileAvatarPresets.commuter: _AvatarPreset(
      icon: Icons.explore_rounded,
      lightBackground: AppColors.lightIconBgTeal,
      lightForeground: AppColors.accent,
      darkBackground: AppColors.darkIconBgTeal,
      darkForeground: AppColors.accent,
    ),
    ProfileAvatarPresets.explorer: _AvatarPreset(
      icon: Icons.luggage_rounded,
      lightBackground: AppColors.languageCardSelectedFill,
      lightForeground: AppColors.secondary,
      darkBackground: AppColors.darkSurfaceSecondary,
      darkForeground: AppColors.languageCardSelectedBorder,
    ),
    ProfileAvatarPresets.classic: _AvatarPreset(
      icon: Icons.person_rounded,
      lightBackground: AppColors.lightBadgeInfoBg,
      lightForeground: AppColors.primary,
      darkBackground: AppColors.darkNavSelectedPill,
      darkForeground: AppColors.accent,
    ),
  };

  /// Computes up to two uppercase initials from [name], returning `'?'` if blank.
  static String extractInitials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return '?';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    final first = parts.first.substring(0, 1);
    final last = parts.last.substring(0, 1);
    return '$first$last'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final resolvedRadius = radius ?? 34.r;
    final outerSize = resolvedRadius * 2;
    final preset = !isGuest ? _presets[avatarKey] : null;
    final presetBg = preset == null
        ? colorScheme.primaryContainer
        : (isDark ? preset.darkBackground : preset.lightBackground);
    final presetFg = preset == null
        ? colorScheme.onPrimaryContainer
        : (isDark ? preset.darkForeground : preset.lightForeground);

    return Container(
      key: const Key('profile_avatar'),
      width: outerSize,
      height: outerSize,
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.surface,
        border: Border.all(color: colorScheme.outline, width: 1.5),
      ),
      child: CircleAvatar(
        radius: resolvedRadius - 3.w,
        backgroundColor: presetBg,
        child: isGuest
            ? Icon(
                Icons.person_outline_rounded,
                key: const Key('profile_avatar_guest_icon'),
                size: resolvedRadius * 0.9,
                color: colorScheme.onPrimaryContainer,
              )
            : preset != null
            ? Icon(
                preset.icon,
                key: Key('profile_avatar_preset_$avatarKey'),
                size: resolvedRadius * 0.9,
                color: presetFg,
              )
            : Text(
                extractInitials(fullName),
                key: const Key('profile_avatar_initials'),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
      ),
    );
  }
}
