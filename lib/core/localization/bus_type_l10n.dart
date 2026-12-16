import 'package:jatra_nova/l10n/app_localizations.dart';

/// Shared localization mapper for canonical SQLite bus type enum keys
/// (`ac_business`, `ac_sleeper`, `non_ac`, and legacy/normalized `ac`).
abstract final class BusTypeL10n {
  /// Normalizes a raw bus type string into a stable lowercase underscore key.
  static String normalize(String raw) {
    final cleaned = raw.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
    if (cleaned == 'non_ac' || cleaned == 'nonac') {
      return 'non_ac';
    }
    if (cleaned == 'ac') {
      return 'ac';
    }
    return cleaned;
  }

  /// Resolves a localized user-facing bus type label from [busType].
  static String resolve(AppLocalizations l10n, String busType) {
    return switch (normalize(busType)) {
      'ac_business' => l10n.acBusinessLabel,
      'ac_sleeper' => l10n.acSleeperLabel,
      'non_ac' => l10n.busTypeNonAc,
      'ac' => l10n.busTypeAc,
      _ => busType.trim().replaceAll('_', ' ').toUpperCase(),
    };
  }
}
