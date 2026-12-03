import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';

/// Persistence contract for JSON booking drafts (`Phase 2.4C Decision 1`).
///
/// Implemented over `SharedPreferences`, never SQLite.
abstract class IBookingDraftRepository {
  /// Returns the currently persisted draft, `null` when absent, or
  /// `FailureType.validation` (`booking_draft_corrupted`) when malformed.
  Future<Either<Failure, BookingDraftEntity?>> getDraft();

  /// Validates and saves a full booking draft into `SharedPreferences`.
  Future<Either<Failure, BookingDraftEntity>> saveDraft(
    BookingDraftEntity draft,
  );

  /// Validates and replaces the existing booking draft in `SharedPreferences`.
  Future<Either<Failure, BookingDraftEntity>> updateDraft(
    BookingDraftEntity draft,
  );

  /// Clears the persisted draft (used after booking confirmation or explicit
  /// checkout abandonment).
  Future<Either<Failure, Unit>> clearDraft();
}
