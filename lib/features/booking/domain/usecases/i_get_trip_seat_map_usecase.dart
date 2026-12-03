import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';

/// Contract for loading lazy-expired seat availability for a trip scoped to
/// the active authenticated or guest hold owner.
abstract class IGetTripSeatMapUsecase {
  Future<Either<Failure, TripSeatMapEntity>> call({required String tripId});
}
