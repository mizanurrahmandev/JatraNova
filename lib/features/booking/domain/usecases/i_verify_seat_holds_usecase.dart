import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';

/// Contract for revalidating active caller-owned seat holds immediately prior
/// to continuing or confirming checkout (`BK-05`).
abstract class IVerifySeatHoldsUsecase {
  Future<Either<Failure, DateTime>> call({
    required Map<String, List<String>> seatsByTrip,
  });
}
