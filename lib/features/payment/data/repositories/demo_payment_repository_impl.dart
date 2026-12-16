import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/seat_hold_owner.dart';
import 'package:jatra_nova/features/payment/data/datasources/demo_payment_local_datasource.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/payment/domain/repositories/i_demo_payment_repository.dart';

@LazySingleton(as: IDemoPaymentRepository)
class DemoPaymentRepositoryImpl implements IDemoPaymentRepository {
  DemoPaymentRepositoryImpl(this._localDataSource);

  final IDemoPaymentLocalDataSource _localDataSource;

  @override
  Future<Either<Failure, DemoPaymentResult>> executeDemoPayment({
    required DemoPaymentAttemptRequest request,
    required SeatHoldOwner owner,
    required String languageCode,
  }) async {
    try {
      final result = await _localDataSource.executeDemoPayment(
        request: request,
        owner: owner,
        languageCode: languageCode,
      );
      return Right<Failure, DemoPaymentResult>(result);
    } on DemoPaymentLocalException catch (e) {
      return Left<Failure, DemoPaymentResult>(e.failure);
    } catch (_) {
      return const Left<Failure, DemoPaymentResult>(
        Failure(type: FailureType.database, code: 'demo_payment_database_error'),
      );
    }
  }
}
