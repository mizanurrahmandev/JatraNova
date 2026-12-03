import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';

/// Persists or updates the active checkout draft in `SharedPreferences`.
abstract class ISaveBookingDraftUsecase {
  Future<Either<Failure, BookingDraftEntity>> call(BookingDraftEntity draft);
}
