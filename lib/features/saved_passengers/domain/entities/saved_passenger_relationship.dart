/// Approved stable database keys for optional passenger relationships (`SP-05`).
///
/// UI layers must map these stable keys to localized English/Bangla labels
/// without storing translated strings in SQLite.
abstract final class SavedPassengerRelationships {
  static const String parent = 'parent';
  static const String spouse = 'spouse';
  static const String friend = 'friend';
  static const String child = 'child';
  static const String sibling = 'sibling';
  static const String other = 'other';

  static const List<String> allKeys = <String>[
    parent,
    spouse,
    friend,
    child,
    sibling,
    other,
  ];

  static final Set<String> _supportedSet = Set<String>.unmodifiable(allKeys);

  /// Returns `true` if [key] matches one of the approved stable keys.
  static bool isValid(String key) => _supportedSet.contains(key);

  /// Normalizes an optional relationship key by trimming and lowercasing.
  /// Returns `null` for empty/null input or invalid keys when validating.
  static String? normalizeOrNull(String? raw) {
    if (raw == null) {
      return null;
    }
    final normalized = raw.trim().toLowerCase();
    return normalized.isEmpty ? null : normalized;
  }
}
