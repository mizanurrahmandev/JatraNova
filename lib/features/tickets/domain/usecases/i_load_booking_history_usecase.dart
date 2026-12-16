import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';

/// Loads authenticated Booking History records for the current signed-in
/// passenger from local SQLite (`Phase 2.5 Step 2.8`).
abstract class ILoadBookingHistoryUsecase {
  Future<Either<Failure, BookingHistoryLoadResult>> call({
    required BookingHistoryFilter filter,
    required String languageCode,
  });
}
