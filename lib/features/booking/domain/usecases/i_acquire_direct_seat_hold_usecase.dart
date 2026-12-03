import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';

/// Contract for atomically acquiring 5-minute (`300,000 ms`) holds for one or
/// more seats on a single direct trip.
abstract class IAcquireDirectSeatHoldUsecase {
  Future<Either<Failure, TripSeatMapEntity>> call({
    required String tripId,
    required List<String> seatIds,
  });
}
