import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/settings/domain/entities/profile_avatar_presets.dart';

/// Preset avatar descriptors supported without camera/gallery uploads (`PD-B09`).
class _AvatarPreset {
  const _AvatarPreset({
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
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
      backgroundColor: AppColors.homeIconBgBlue,
      foregroundColor: AppColors.primary,
    ),
    ProfileAvatarPresets.commuter: _AvatarPreset(
      icon: Icons.explore_rounded,
      backgroundColor: AppColors.homeIconBgTeal,
      foregroundColor: AppColors.accent,
    ),
    ProfileAvatarPresets.explorer: _AvatarPreset(
      icon: Icons.luggage_rounded,
      backgroundColor: AppColors.languageCardSelectedFill,
      foregroundColor: AppColors.secondary,
    ),
    ProfileAvatarPresets.classic: _AvatarPreset(
      icon: Icons.person_rounded,
      backgroundColor: AppColors.homeDemoBadgeBg,
      foregroundColor: AppColors.primary,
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
    final resolvedRadius = radius ?? 34.r;
    final outerSize = resolvedRadius * 2;
    final preset = !isGuest ? _presets[avatarKey] : null;

    return Container(
      key: const Key('profile_avatar'),
      width: outerSize,
      height: outerSize,
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.surface,
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.25),
          width: 2,
        ),
        boxShadow: theme.brightness == Brightness.dark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: AppColors.profileCardShadow,
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      child: CircleAvatar(
        radius: resolvedRadius - 3.w,
        backgroundColor: preset != null
            ? preset.backgroundColor
            : colorScheme.primaryContainer,
        child: isGuest
            ? Icon(
                Icons.person_outline_rounded,
                key: const Key('profile_avatar_guest_icon'),
                size: resolvedRadius * 0.9,
                color: colorScheme.primary,
              )
            : preset != null
            ? Icon(
                preset.icon,
                key: Key('profile_avatar_preset_$avatarKey'),
                size: resolvedRadius * 0.9,
                color: preset.foregroundColor,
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
