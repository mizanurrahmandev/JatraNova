import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/constants/preference_keys.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/services/i_guest_session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/data.dart';
import 'package:uuid/rng.dart';
import 'package:uuid/uuid.dart';

@LazySingleton(as: IGuestSessionStore)
class GuestSessionStoreImpl implements IGuestSessionStore {
  GuestSessionStoreImpl(this._preferences) : _uuid = const Uuid();

  @visibleForTesting
  GuestSessionStoreImpl.withUuid(this._preferences, this._uuid);

  final SharedPreferences _preferences;
  final Uuid _uuid;

  String? _readValidatedStoredId() {
    final raw = _preferences.getString(PreferenceKeys.guestBookingSessionId);
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty || !Uuid.isValidUUID(fromString: trimmed)) {
      return null;
    }
    return trimmed;
  }

  String _generateSecureUuid({String? avoid}) {
    for (var attempt = 0; attempt < 5; attempt++) {
      final candidate = _uuid.v4(config: V4Options(null, CryptoRNG()));
      if (candidate != avoid) {
        return candidate;
      }
    }
    return _uuid.v4(config: V4Options(null, CryptoRNG()));
  }

  @override
  String? getCurrentGuestSessionId() => _readValidatedStoredId();

  @override
  Future<Either<Failure, String>> getOrCreateGuestSessionId() async {
    final existing = _readValidatedStoredId();
    if (existing != null) {
      return Right<Failure, String>(existing);
    }

    final nextId = _generateSecureUuid();
    try {
      final saved = await _preferences.setString(
        PreferenceKeys.guestBookingSessionId,
        nextId,
      );
      if (!saved) {
        return const Left<Failure, String>(
          Failure(
            type: FailureType.database,
            code: 'guest_session_persist_failed',
          ),
        );
      }
      return Right<Failure, String>(nextId);
    } catch (_) {
      return const Left<Failure, String>(
        Failure(
          type: FailureType.database,
          code: 'guest_session_persist_failed',
        ),
      );
    }
  }

  @override
  Future<Either<Failure, String>> rotateGuestSessionId() async {
    final current = _readValidatedStoredId();
    final nextId = _generateSecureUuid(avoid: current);
    try {
      final saved = await _preferences.setString(
        PreferenceKeys.guestBookingSessionId,
        nextId,
      );
      if (!saved) {
        return const Left<Failure, String>(
          Failure(
            type: FailureType.database,
            code: 'guest_session_persist_failed',
          ),
        );
      }
      return Right<Failure, String>(nextId);
    } catch (_) {
      return const Left<Failure, String>(
        Failure(
          type: FailureType.database,
          code: 'guest_session_persist_failed',
        ),
      );
    }
  }

  @override
  Future<Either<Failure, Unit>> clearGuestSessionId() async {
    try {
      await _preferences.remove(PreferenceKeys.guestBookingSessionId);
      return const Right<Failure, Unit>(unit);
    } catch (_) {
      return const Left<Failure, Unit>(
        Failure(type: FailureType.database, code: 'guest_session_clear_failed'),
      );
    }
  }
}
