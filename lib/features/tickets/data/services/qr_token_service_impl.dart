import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/qr_token_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_master_key_store.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_cipher.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_generator.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_service.dart';

@LazySingleton(as: IQrTokenService)
class QrTokenServiceImpl implements IQrTokenService {
  QrTokenServiceImpl(this._generator, this._keyStore, this._cipher);

  final IQrTokenGenerator _generator;
  final IQrMasterKeyStore _keyStore;
  final IQrTokenCipher _cipher;

  @override
  Future<Either<Failure, GeneratedQrTokenEntity>> generateAndEncrypt({
    required String ticketId,
  }) async {
    final trimmedTicketId = ticketId.trim();
    if (trimmedTicketId.isEmpty) {
      return const Left<Failure, GeneratedQrTokenEntity>(
        Failure(type: FailureType.validation, code: 'invalid_ticket_id'),
      );
    }

    final keyResult = await _keyStore.getOrCreateActiveKey();
    final QrMasterKeyMaterial? keyMaterial = keyResult.fold(
      (_) => null,
      (k) => k,
    );
    if (keyMaterial == null) {
      return Left<Failure, GeneratedQrTokenEntity>(
        keyResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    final generated = _generator.generate();
    final encryptResult = await _cipher.encrypt(
      rawToken: generated.rawToken,
      keyBytes: keyMaterial.keyBytes,
      ticketId: trimmedTicketId,
      keyVersion: keyMaterial.keyVersion,
    );

    return encryptResult.fold(
      Left<Failure, GeneratedQrTokenEntity>.new,
      (String encryptedToken) => Right<Failure, GeneratedQrTokenEntity>(
        GeneratedQrTokenEntity(
          rawToken: generated.rawToken,
          tokenHash: generated.tokenHash,
          encryptedToken: encryptedToken,
          keyVersion: keyMaterial.keyVersion,
        ),
      ),
    );
  }

  @override
  Future<Either<Failure, String>> recoverAndVerify({
    required String ticketId,
    required String encryptedToken,
    required int keyVersion,
    required String expectedTokenHash,
  }) async {
    final trimmedTicketId = ticketId.trim();
    final trimmedHash = expectedTokenHash.trim();
    if (trimmedTicketId.isEmpty) {
      return const Left<Failure, String>(
        Failure(type: FailureType.validation, code: 'invalid_ticket_id'),
      );
    }
    if (encryptedToken.trim().isEmpty ||
        trimmedHash.length != IQrTokenGenerator.tokenHashHexLength) {
      return const Left<Failure, String>(
        Failure(type: FailureType.validation, code: 'qr_token_corrupted'),
      );
    }

    final keyResult = await _keyStore.getKeyForVersion(keyVersion);
    final QrMasterKeyMaterial? keyMaterial = keyResult.fold(
      (_) => null,
      (k) => k,
    );
    if (keyMaterial == null) {
      return Left<Failure, String>(
        keyResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    final decryptResult = await _cipher.decrypt(
      encryptedToken: encryptedToken,
      keyBytes: keyMaterial.keyBytes,
      ticketId: trimmedTicketId,
      keyVersion: keyVersion,
    );
    final String? recoveredToken = decryptResult.fold((_) => null, (t) => t);
    if (recoveredToken == null) {
      return Left<Failure, String>(
        decryptResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }

    if (!_generator.isValidRawTokenFormat(recoveredToken)) {
      return const Left<Failure, String>(
        Failure(type: FailureType.validation, code: 'qr_token_corrupted'),
      );
    }

    final recomputedHash = _generator.hashRawToken(recoveredToken);
    if (!_generator.constantTimeHashEquals(recomputedHash, trimmedHash)) {
      return const Left<Failure, String>(
        Failure(type: FailureType.validation, code: 'qr_token_hash_mismatch'),
      );
    }

    return Right<Failure, String>(recoveredToken);
  }
}
