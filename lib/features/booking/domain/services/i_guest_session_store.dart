import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';

/// Manages the lifecycle of the persistent guest checkout session identifier
/// stored in `SharedPreferences` (`Phase 2.4C Decision 1 & Decision 2`).
///
/// Guest session IDs must never store authentication credentials or encryption
/// keys and must never be stored in SQLite settings tables.
abstract class IGuestSessionStore {
  /// Synchronously reads the currently persisted valid guest session ID without
  /// minting a new one, or `null` when absent or malformed.
  String? getCurrentGuestSessionId();

  /// Returns the existing valid persisted guest session ID, or generates and
  /// persists a new cryptographically secure UUID v4 when none exists.
  Future<Either<Failure, String>> getOrCreateGuestSessionId();

  /// Explicitly generates a fresh cryptographically secure UUID v4 and persists
  /// it in place of any prior guest session ID.
  Future<Either<Failure, String>> rotateGuestSessionId();

  /// Removes any persisted guest session ID from `SharedPreferences`.
  Future<Either<Failure, Unit>> clearGuestSessionId();
}
