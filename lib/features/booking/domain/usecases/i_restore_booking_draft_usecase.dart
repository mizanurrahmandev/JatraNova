import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';

/// Restores a persisted checkout draft from `SharedPreferences` and validates
/// seat ownership and hold expiry against SQLite as the single source of truth
/// (`Phase 2.4C Decisions 1 & 2`, `BK-04`, `BK-05`).
abstract class IRestoreBookingDraftUsecase {
  Future<Either<Failure, BookingDraftRestoreResult>> call();
}
