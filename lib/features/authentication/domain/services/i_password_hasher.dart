/// Abstraction for demo-only local password hashing and verification (`PD-T06`).
///
/// **Security Notice:** This interface backs an offline local demonstration
/// only. Production systems must use an adaptive, memory-hard KDF such as
/// Argon2id, bcrypt, or PBKDF2 with server-side authentication.
abstract class IPasswordHasher {
  /// Generates a versioned salted credential hash from [password].
  ///
  /// Throws an [ArgumentError] if [password] is empty.
  String hashPassword(String password);

  /// Verifies [password] against a [storedHash] produced by [hashPassword].
  ///
  /// Returns `false` for incorrect passwords, empty inputs, unsupported
  /// versions, or any malformed credential string.
  bool verifyPassword(String password, String storedHash);
}
