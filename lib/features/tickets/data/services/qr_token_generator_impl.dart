import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/tickets/domain/entities/qr_token_entities.dart';
import 'package:jatra_nova/features/tickets/domain/services/i_qr_token_generator.dart';

/// Generates 32-byte CSPRNG opaque QR tokens formatted as unpadded URL-safe
/// Base64 and computes their lowercase hex `SHA-256` digest over UTF-8 token
/// bytes.
@LazySingleton(as: IQrTokenGenerator)
class QrTokenGeneratorImpl implements IQrTokenGenerator {
  QrTokenGeneratorImpl() : _random = Random.secure();

  @visibleForTesting
  QrTokenGeneratorImpl.withRandom(this._random);

  static final RegExp _lowercaseHex64 = RegExp(r'^[0-9a-f]{64}$');

  final Random _random;

  @override
  RawQrTokenPair generate() {
    final randomBytes = Uint8List(IQrTokenGenerator.tokenByteLength);
    for (var i = 0; i < randomBytes.length; i++) {
      randomBytes[i] = _random.nextInt(256);
    }

    final rawToken = base64Url.encode(randomBytes).replaceAll('=', '');
    final tokenHash = hashRawToken(rawToken);
    return RawQrTokenPair(rawToken: rawToken, tokenHash: tokenHash);
  }

  @override
  String hashRawToken(String rawToken) {
    final bytes = utf8.encode(rawToken);
    return sha256.convert(bytes).toString();
  }

  @override
  bool isValidRawTokenFormat(String rawToken) {
    if (rawToken.isEmpty || rawToken.contains('=')) {
      return false;
    }
    final remainder = rawToken.length % 4;
    if (remainder == 1) {
      return false;
    }
    final padded = remainder == 0
        ? rawToken
        : '$rawToken${'=' * (4 - remainder)}';
    try {
      final decoded = base64Url.decode(padded);
      if (decoded.length != IQrTokenGenerator.tokenByteLength) {
        return false;
      }
      return base64Url.encode(decoded).replaceAll('=', '') == rawToken;
    } on FormatException {
      return false;
    }
  }

  @override
  bool constantTimeHashEquals(String computedHash, String expectedHash) {
    if (!_lowercaseHex64.hasMatch(computedHash) ||
        !_lowercaseHex64.hasMatch(expectedHash)) {
      return false;
    }
    var diff = computedHash.length ^ expectedHash.length;
    for (var i = 0; i < computedHash.length; i++) {
      diff |= computedHash.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return diff == 0;
  }
}
