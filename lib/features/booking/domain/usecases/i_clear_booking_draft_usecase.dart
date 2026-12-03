import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';

/// Clears the persisted checkout draft (on booking confirmation or explicit
/// checkout abandonment).
abstract class IClearBookingDraftUsecase {
  Future<Either<Failure, Unit>> call();
}
