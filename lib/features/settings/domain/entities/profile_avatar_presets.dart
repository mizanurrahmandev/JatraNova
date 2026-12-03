/// Approved preset avatar keys and normalization helpers (`PD-B09`).
///
/// Kept in pure Dart so domain validation and presentation widgets share the
/// exact same supported preset identifiers.
abstract final class ProfileAvatarPresets {
  static const String initials = 'initials';
  static const String traveler = 'preset_traveler';
  static const String commuter = 'preset_commuter';
  static const String explorer = 'preset_explorer';
  static const String classic = 'preset_classic';

  static const List<String> selectablePresets = <String>[
    traveler,
    commuter,
    explorer,
    classic,
  ];

  static const Set<String> supportedKeys = <String>{
    initials,
    traveler,
    commuter,
    explorer,
    classic,
  };

  /// Normalizes [rawKey] to a supported preset key or [initials] fallback.
  static String normalize(String? rawKey) {
    final trimmed = rawKey?.trim() ?? '';
    if (supportedKeys.contains(trimmed)) {
      return trimmed;
    }
    return initials;
  }
}
