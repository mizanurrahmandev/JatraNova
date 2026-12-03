import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/qr_token_entities.dart';

/// High-level domain service coordinating opaque QR token generation, SHA-256
/// hashing, AES-256-GCM encryption, and verified recovery across restarts.
///
/// Performs no SQLite writes on generation or recovery.
abstract class IQrTokenService {
  /// Generates a fresh 32-byte opaque QR token, hashes it with SHA-256,
  /// obtains or initializes the active master key, and encrypts the token bound
  /// to [ticketId].
  Future<Either<Failure, GeneratedQrTokenEntity>> generateAndEncrypt({
    required String ticketId,
  });

  /// Recovers and verifies the exact original opaque raw token for [ticketId],
  /// rejecting missing keys, invalid MAC tags, corrupt payloads, unsupported key
  /// versions, or SHA-256 mismatches against [expectedTokenHash].
  Future<Either<Failure, String>> recoverAndVerify({
    required String ticketId,
    required String encryptedToken,
    required int keyVersion,
    required String expectedTokenHash,
  });
}
