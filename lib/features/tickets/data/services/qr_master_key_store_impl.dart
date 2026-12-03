import 'dart:convert';
import 'dart:math';

import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/data/services/secure_key_value_store.dart';
import 'package:jatra_nova/features/tickets/domain/entities/qr_token_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_key_dependency_checker.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_master_key_store.dart';

/// Stores and retrieves versioned 256-bit QR master encryption keys using
/// [ISecureKeyValueStore] (`flutter_secure_storage`).
///
/// Fails closed if secure-storage reads error, if stored key material is
/// malformed, or if a key is missing while SQLite already contains encrypted
/// tokens referencing that `key_version`.
@LazySingleton(as: IQrMasterKeyStore)
class QrMasterKeyStoreImpl implements IQrMasterKeyStore {
  QrMasterKeyStoreImpl(this._secureStore, this._dependencyChecker)
    : _random = Random.secure();

  @visibleForTesting
  QrMasterKeyStoreImpl.withRandom(
    this._secureStore,
    this._dependencyChecker,
    this._random,
  );

  static const String _keyPrefix = 'jatranova_qr_master_key_v';

  final ISecureKeyValueStore _secureStore;
  final IQrKeyDependencyChecker _dependencyChecker;
  final Random _random;

  static String storageKeyForVersion(int keyVersion) =>
      '$_keyPrefix$keyVersion';

  @override
  Future<Either<Failure, QrMasterKeyMaterial>> getOrCreateActiveKey() async {
    const version = IQrMasterKeyStore.currentActiveKeyVersion;
    final storageKey = storageKeyForVersion(version);

    final String? existingEncoded;
    try {
      existingEncoded = await _secureStore.read(key: storageKey);
    } catch (_) {
      return const Left<Failure, QrMasterKeyMaterial>(
        Failure(
          type: FailureType.database,
          code: 'qr_secure_storage_read_failed',
        ),
      );
    }

    if (existingEncoded != null) {
      return _decodeMaterial(version: version, encodedKey: existingEncoded);
    }

    final dependencyResult = await _dependencyChecker
        .hasDependentEncryptedTokens(version);
    final bool? hasDependents = dependencyResult.fold((_) => null, (v) => v);
    if (hasDependents == null) {
      return Left<Failure, QrMasterKeyMaterial>(
        dependencyResult.fold((f) => f, (_) => throw StateError('Unreachable')),
      );
    }
    if (hasDependents) {
      return const Left<Failure, QrMasterKeyMaterial>(
        Failure(type: FailureType.unauthorized, code: 'qr_key_unavailable'),
      );
    }

    final newKeyBytes = Uint8List(IQrMasterKeyStore.requiredKeyByteLength);
    for (var i = 0; i < newKeyBytes.length; i++) {
      newKeyBytes[i] = _random.nextInt(256);
    }
    final encodedNewKey = base64Encode(newKeyBytes);

    try {
      await _secureStore.write(key: storageKey, value: encodedNewKey);
    } catch (_) {
      return const Left<Failure, QrMasterKeyMaterial>(
        Failure(
          type: FailureType.database,
          code: 'qr_secure_storage_write_failed',
        ),
      );
    }

    return Right<Failure, QrMasterKeyMaterial>(
      QrMasterKeyMaterial(keyVersion: version, keyBytes: newKeyBytes),
    );
  }

  @override
  Future<Either<Failure, QrMasterKeyMaterial>> getKeyForVersion(
    int keyVersion,
  ) async {
    if (keyVersion < 1 ||
        keyVersion > IQrMasterKeyStore.currentActiveKeyVersion) {
      return const Left<Failure, QrMasterKeyMaterial>(
        Failure(
          type: FailureType.validation,
          code: 'unsupported_qr_key_version',
        ),
      );
    }

    final String? encoded;
    try {
      encoded = await _secureStore.read(key: storageKeyForVersion(keyVersion));
    } catch (_) {
      return const Left<Failure, QrMasterKeyMaterial>(
        Failure(
          type: FailureType.database,
          code: 'qr_secure_storage_read_failed',
        ),
      );
    }

    if (encoded == null) {
      return const Left<Failure, QrMasterKeyMaterial>(
        Failure(type: FailureType.unauthorized, code: 'qr_key_unavailable'),
      );
    }

    return _decodeMaterial(version: keyVersion, encodedKey: encoded);
  }

  Either<Failure, QrMasterKeyMaterial> _decodeMaterial({
    required int version,
    required String encodedKey,
  }) {
    if (encodedKey.isEmpty) {
      return const Left<Failure, QrMasterKeyMaterial>(
        Failure(type: FailureType.unauthorized, code: 'qr_key_corrupted'),
      );
    }
    try {
      final bytes = base64Decode(encodedKey);
      if (bytes.length != IQrMasterKeyStore.requiredKeyByteLength) {
        return const Left<Failure, QrMasterKeyMaterial>(
          Failure(type: FailureType.unauthorized, code: 'qr_key_corrupted'),
        );
      }
      return Right<Failure, QrMasterKeyMaterial>(
        QrMasterKeyMaterial(keyVersion: version, keyBytes: bytes),
      );
    } on FormatException {
      return const Left<Failure, QrMasterKeyMaterial>(
        Failure(type: FailureType.unauthorized, code: 'qr_key_corrupted'),
      );
    }
  }
}
