import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_master_key_store.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_cipher.dart';

/// Authenticated AES-256-GCM cipher using `package:cryptography`.
///
/// Format:
/// - Key: 32 bytes (256-bit)
/// - Nonce: 12 random CSPRNG bytes generated per encryption via [AesGcm.newNonce]
/// - MAC: 16 bytes (128-bit GCM authentication tag)
/// - AAD: UTF-8 `'jatranova.qr.v1|ticket:<trimmedTicketId>|key:<keyVersion>'`
/// - Persisted encoding: Base64 of `SecretBox.concatenation()` (`[nonce | cipherText | mac]`)
@LazySingleton(as: IQrTokenCipher)
class AesGcmQrTokenCipherImpl implements IQrTokenCipher {
  AesGcmQrTokenCipherImpl();

  final AesGcm _aesGcm = AesGcm.with256bits();

  static List<int> buildAad({
    required String ticketId,
    required int keyVersion,
  }) =>
      utf8.encode('jatranova.qr.v1|ticket:${ticketId.trim()}|key:$keyVersion');

  @override
  Future<Either<Failure, String>> encrypt({
    required String rawToken,
    required List<int> keyBytes,
    required String ticketId,
    required int keyVersion,
  }) async {
    final trimmedTicketId = ticketId.trim();
    if (rawToken.isEmpty ||
        trimmedTicketId.isEmpty ||
        keyVersion < 1 ||
        keyBytes.length != IQrMasterKeyStore.requiredKeyByteLength) {
      return const Left<Failure, String>(
        Failure(
          type: FailureType.validation,
          code: 'qr_encryption_invalid_args',
        ),
      );
    }

    try {
      final secretKey = SecretKey(keyBytes);
      final nonce = _aesGcm.newNonce();
      final aad = buildAad(ticketId: trimmedTicketId, keyVersion: keyVersion);
      final clearBytes = utf8.encode(rawToken);

      final secretBox = await _aesGcm.encrypt(
        clearBytes,
        secretKey: secretKey,
        nonce: nonce,
        aad: aad,
      );
      return Right<Failure, String>(base64Encode(secretBox.concatenation()));
    } catch (_) {
      return const Left<Failure, String>(
        Failure(type: FailureType.unknown, code: 'qr_encryption_failed'),
      );
    }
  }

  @override
  Future<Either<Failure, String>> decrypt({
    required String encryptedToken,
    required List<int> keyBytes,
    required String ticketId,
    required int keyVersion,
  }) async {
    final trimmedTicketId = ticketId.trim();
    final trimmedPayload = encryptedToken.trim();
    if (trimmedPayload.isEmpty ||
        trimmedTicketId.isEmpty ||
        keyVersion < 1 ||
        keyBytes.length != IQrMasterKeyStore.requiredKeyByteLength) {
      return const Left<Failure, String>(
        Failure(
          type: FailureType.validation,
          code: 'qr_decryption_invalid_args',
        ),
      );
    }

    final int minEncodedByteLength =
        _aesGcm.nonceLength + _aesGcm.macAlgorithm.macLength + 1;

    try {
      final combinedBytes = base64Decode(trimmedPayload);
      if (combinedBytes.length < minEncodedByteLength) {
        return const Left<Failure, String>(
          Failure(type: FailureType.validation, code: 'qr_token_corrupted'),
        );
      }

      final secretBox = SecretBox.fromConcatenation(
        combinedBytes,
        nonceLength: _aesGcm.nonceLength,
        macLength: _aesGcm.macAlgorithm.macLength,
      );
      final secretKey = SecretKey(keyBytes);
      final aad = buildAad(ticketId: trimmedTicketId, keyVersion: keyVersion);

      final clearBytes = await _aesGcm.decrypt(
        secretBox,
        secretKey: secretKey,
        aad: aad,
      );
      final rawToken = utf8.decode(clearBytes, allowMalformed: false);
      if (rawToken.isEmpty) {
        return const Left<Failure, String>(
          Failure(type: FailureType.validation, code: 'qr_token_corrupted'),
        );
      }
      return Right<Failure, String>(rawToken);
    } on SecretBoxAuthenticationError {
      return const Left<Failure, String>(
        Failure(type: FailureType.unauthorized, code: 'qr_token_auth_failed'),
      );
    } on FormatException {
      return const Left<Failure, String>(
        Failure(type: FailureType.validation, code: 'qr_token_corrupted'),
      );
    } on ArgumentError {
      return const Left<Failure, String>(
        Failure(type: FailureType.validation, code: 'qr_token_corrupted'),
      );
    } catch (_) {
      return const Left<Failure, String>(
        Failure(type: FailureType.unknown, code: 'qr_token_decryption_failed'),
      );
    }
  }
}
