import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';

/// Contract for atomically validating and acquiring shared 5-minute holds across
/// both legs of a same-operator Connecting Journey inside one transaction.
abstract class IAcquireConnectingSeatHoldUsecase {
  Future<Either<Failure, ConnectingSeatHoldResultEntity>> call({
    required String leg1TripId,
    required List<String> leg1SeatIds,
    required String leg2TripId,
    required List<String> leg2SeatIds,
  });
}
