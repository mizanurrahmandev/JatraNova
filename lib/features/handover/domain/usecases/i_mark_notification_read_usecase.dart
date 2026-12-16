import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';

/// Marks a single notification owned by the current user as read (`D8`).
abstract class IMarkNotificationReadUsecase {
  Future<Either<Failure, Unit>> call({required String notificationId});
}
