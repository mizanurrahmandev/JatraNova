import 'package:equatable/equatable.dart';

/// Output of generating and authenticating an opaque QR token before SQLite
/// persistence (`Phase 2.4C Decision 5 & Decision 8`).
///
/// The [rawToken] is a 32-byte CSPRNG value encoded as 43-character unpadded
/// URL-safe Base64 and is the **only** string permitted inside the QR payload.
/// [tokenHash] is lowercase hexadecimal `SHA-256(utf8.encode(rawToken))`.
/// [encryptedToken] is Base64 of `SecretBox.concatenation()` (`[12B nonce |
/// ciphertext | 16B GCM MAC tag]`) bound via AES-256-GCM AAD to the target
/// `ticket_id` and [keyVersion].
class GeneratedQrTokenEntity extends Equatable {
  const GeneratedQrTokenEntity({
    required this.rawToken,
    required this.tokenHash,
    required this.encryptedToken,
    required this.keyVersion,
  });

  final String rawToken;
  final String tokenHash;
  final String encryptedToken;
  final int keyVersion;

  @override
  List<Object?> get props => <Object?>[
    rawToken,
    tokenHash,
    encryptedToken,
    keyVersion,
  ];

  // Intentionally redact cryptographic/token values from diagnostics.
  @override
  String toString() =>
      'GeneratedQrTokenEntity(keyVersion: $keyVersion, token: [REDACTED])';
}

/// Pair produced by [IQrTokenGenerator.generate].
class RawQrTokenPair extends Equatable {
  const RawQrTokenPair({required this.rawToken, required this.tokenHash});

  final String rawToken;
  final String tokenHash;

  @override
  List<Object?> get props => <Object?>[rawToken, tokenHash];

  @override
  String toString() => 'RawQrTokenPair(token: [REDACTED])';
}

/// Versioned 256-bit (32-byte) symmetric master key material retrieved from
/// secure key storage for transient in-memory cryptographic operations.
class QrMasterKeyMaterial extends Equatable {
  QrMasterKeyMaterial({required this.keyVersion, required List<int> keyBytes})
    : keyBytes = List<int>.unmodifiable(keyBytes);

  final int keyVersion;
  final List<int> keyBytes;

  @override
  List<Object?> get props => <Object?>[keyVersion, keyBytes];

  @override
  String toString() =>
      'QrMasterKeyMaterial(keyVersion: $keyVersion, keyBytes: [REDACTED])';
}
