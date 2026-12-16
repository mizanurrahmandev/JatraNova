import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';

/// Repository contract for local Demo Payment execution, idempotency replay,
/// and atomic 10-step SQLite booking confirmation (`Phase 2.4C Decisions 3 & 4`).
abstract class IDemoPaymentRepository {
  Future<Either<Failure, DemoPaymentResult>> executeDemoPayment({
    required DemoPaymentAttemptRequest request,
    required SeatHoldOwner owner,
    required String languageCode,
  });
}
