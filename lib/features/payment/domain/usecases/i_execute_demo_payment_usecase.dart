import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';

/// Executes one local Demo Payment attempt with idempotency protection and
/// atomic booking/ticket/QR confirmation on `Success`.
abstract class IExecuteDemoPaymentUsecase {
  Future<Either<Failure, DemoPaymentResult>> call({
    required DemoPaymentAttemptRequest request,
    required String languageCode,
  });
}
