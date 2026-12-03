import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/authentication/domain/services/i_password_hasher.dart';

/// Demo-only salted SHA-256 implementation of [IPasswordHasher] (`PD-T06`).
///
/// **Security Notice:** Salted SHA-256 is approved strictly for this offline
/// local demonstration and is **not** suitable for production password storage.
/// Production applications must use Argon2id, bcrypt, or PBKDF2.
///
/// Storage format: `v1$<base64Salt>$<sha256HashHex>`
/// Hash input: `UTF8(base64Salt + ':' + password)`
@LazySingleton(as: IPasswordHasher)
class SaltedSha256PasswordHasher implements IPasswordHasher {
  SaltedSha256PasswordHasher();

  static const String _version = 'v1';
  static const int _saltByteLength = 16;
  static const int _sha256HexLength = 64;
  static final RegExp _hex64Regex = RegExp(r'^[0-9a-f]{64}$');

  final Random _random = Random.secure();

  @override
  String hashPassword(String password) {
    if (password.isEmpty) {
      throw ArgumentError('Password cannot be empty.');
    }

    final saltBytes = Uint8List(_saltByteLength);
    for (var i = 0; i < _saltByteLength; i++) {
      saltBytes[i] = _random.nextInt(256);
    }

    final saltBase64 = base64Encode(saltBytes);
    final hashHex = _computeHashHex(saltBase64: saltBase64, password: password);
    return '$_version\$$saltBase64\$$hashHex';
  }

  @override
  bool verifyPassword(String password, String storedHash) {
    if (password.isEmpty || storedHash.isEmpty) {
      return false;
    }

    final parts = storedHash.split(r'$');
    if (parts.length != 3) {
      return false;
    }

    final version = parts[0];
    final saltBase64 = parts[1];
    final storedHex = parts[2];

    if (version != _version || saltBase64.isEmpty) {
      return false;
    }

    if (storedHex.length != _sha256HexLength ||
        !_hex64Regex.hasMatch(storedHex)) {
      return false;
    }

    final Uint8List decodedSalt;
    try {
      decodedSalt = base64Decode(saltBase64);
    } on FormatException {
      return false;
    }
    if (decodedSalt.length != _saltByteLength) {
      return false;
    }

    final expectedHex = _computeHashHex(
      saltBase64: saltBase64,
      password: password,
    );
    return _constantTimeEquals(expectedHex, storedHex);
  }

  String _computeHashHex({
    required String saltBase64,
    required String password,
  }) {
    final inputBytes = utf8.encode('$saltBase64:$password');
    return sha256.convert(inputBytes).toString();
  }

  /// Compares two ASCII strings without returning early on the first mismatch.
  ///
  /// Note: In a managed Dart/VM runtime, JIT/GC and branch prediction mean this
  /// cannot provide a formal hardware-level constant-time guarantee.
  bool _constantTimeEquals(String a, String b) {
    final aLength = a.length;
    final bLength = b.length;
    var diff = aLength ^ bLength;
    final minLength = aLength < bLength ? aLength : bLength;
    for (var i = 0; i < minLength; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
