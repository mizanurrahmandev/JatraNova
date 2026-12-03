import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';

/// Authenticated AES-256-GCM encryption/decryption contract for opaque QR raw
/// tokens bound to a ticket identifier and key version via AAD.
abstract class IQrTokenCipher {
  /// Encrypts [rawToken] with 32-byte [keyBytes] using AES-256-GCM, a fresh
  /// 12-byte CSPRNG nonce, and AAD bound to [ticketId] and [keyVersion].
  ///
  /// Returns Base64 encoding of `[12B nonce | ciphertext | 16B MAC]`.
  Future<Either<Failure, String>> encrypt({
    required String rawToken,
    required List<int> keyBytes,
    required String ticketId,
    required int keyVersion,
  });

  /// Verifies AES-256-GCM authentication and AAD, returning the decrypted
  /// opaque raw token or a typed [Failure].
  Future<Either<Failure, String>> decrypt({
    required String encryptedToken,
    required List<int> keyBytes,
    required String ticketId,
    required int keyVersion,
  });
}
