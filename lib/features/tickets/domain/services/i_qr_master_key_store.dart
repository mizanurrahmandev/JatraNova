import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/qr_token_entities.dart';

/// Manages versioned 256-bit AES master encryption keys in platform secure
/// storage (`flutter_secure_storage`), enforcing fail-closed missing-key rules.
abstract class IQrMasterKeyStore {
  static const int currentActiveKeyVersion = 1;
  static const int requiredKeyByteLength = 32;

  /// Retrieves the active key for writes, safely initializing version 1 on a
  /// genuinely fresh installation only when SQLite contains zero encrypted
  /// `ticket_qr_tokens` rows for that version.
  Future<Either<Failure, QrMasterKeyMaterial>> getOrCreateActiveKey();

  /// Retrieves the exact historical [keyVersion] for decryption without ever
  /// creating, modifying, or rotating keys.
  Future<Either<Failure, QrMasterKeyMaterial>> getKeyForVersion(int keyVersion);
}
