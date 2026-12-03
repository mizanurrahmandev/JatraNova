/// Identifier kind parsed from a login input.
enum AuthIdentifierType { email, mobile }

/// Single shared normalization and validation utility for authentication
/// inputs (email and Bangladesh mobile numbers).
abstract final class AuthInputNormalizer {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _bdLocalRegex = RegExp(r'^01[3-9]\d{8}$');
  static final RegExp _bdPlus880Regex = RegExp(r'^\+8801[3-9]\d{8}$');
  static final RegExp _bd880Regex = RegExp(r'^8801[3-9]\d{8}$');

  /// Normalizes an email address by trimming whitespace and lowercasing.
  static String normalizeEmail(String email) => email.trim().toLowerCase();

  /// Returns `true` when [email] is a valid non-empty email address after
  /// normalization.
  static bool isValidEmail(String email) {
    final normalized = normalizeEmail(email);
    return normalized.isNotEmpty && _emailRegex.hasMatch(normalized);
  }

  /// Normalizes a Bangladesh mobile number to canonical `01XXXXXXXXX` form, or
  /// returns `null` if invalid.
  ///
  /// Accepted formats:
  /// - `01[3-9]XXXXXXXX`
  /// - `+8801[3-9]XXXXXXXX`
  /// - `8801[3-9]XXXXXXXX`
  static String? normalizeBangladeshMobile(String input) {
    final trimmed = input.trim();
    if (_bdLocalRegex.hasMatch(trimmed)) {
      return trimmed;
    }
    if (_bdPlus880Regex.hasMatch(trimmed)) {
      return trimmed.substring(3);
    }
    if (_bd880Regex.hasMatch(trimmed)) {
      return trimmed.substring(2);
    }
    return null;
  }

  /// Returns `true` when [input] is a valid Bangladesh mobile number.
  static bool isValidBangladeshMobile(String input) =>
      normalizeBangladeshMobile(input) != null;

  /// Parses a login identifier into either a normalized email or a canonical
  /// Bangladesh mobile number, returning `null` if neither is valid.
  static ({AuthIdentifierType type, String normalized})? parseLoginIdentifier(
    String input,
  ) {
    if (isValidEmail(input)) {
      return (
        type: AuthIdentifierType.email,
        normalized: normalizeEmail(input),
      );
    }
    final normalizedMobile = normalizeBangladeshMobile(input);
    if (normalizedMobile != null) {
      return (type: AuthIdentifierType.mobile, normalized: normalizedMobile);
    }
    return null;
  }
}
