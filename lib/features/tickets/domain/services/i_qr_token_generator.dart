import 'package:jatra_nova/features/tickets/domain/entities/qr_token_entities.dart';

/// Generates CSPRNG 256-bit (32-byte) opaque QR tokens and their `SHA-256`
/// verification hashes.
///
/// Hash convention: `SHA-256` over `utf8.encode(rawToken)` where `rawToken` is
/// unpadded URL-safe Base64 of 32 random bytes, formatted as 64 lowercase hex
/// characters.
abstract class IQrTokenGenerator {
  static const int tokenByteLength = 32;
  static const int tokenHashHexLength = 64;

  /// Generates a fresh opaque token paired with its `SHA-256` hex hash.
  RawQrTokenPair generate();

  /// Computes lowercase hex `SHA-256` using the exact convention used at
  /// generation time.
  String hashRawToken(String rawToken);

  /// Validates that [rawToken] decodes to exactly 32 bytes of unpadded URL-safe
  /// Base64 data.
  bool isValidRawTokenFormat(String rawToken);

  /// Constant-time comparison between a computed digest and [expectedHash].
  bool constantTimeHashEquals(String computedHash, String expectedHash);
}
