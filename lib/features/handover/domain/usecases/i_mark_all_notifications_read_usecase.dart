import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';

/// Marks all unread notifications for the authenticated user as read (`D8`).
abstract class IMarkAllNotificationsReadUsecase {
  Future<Either<Failure, int>> call();
}
