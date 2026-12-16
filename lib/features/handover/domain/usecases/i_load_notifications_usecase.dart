import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';

/// Loads authenticated local Notifications Inbox records (`D8`).
abstract class ILoadNotificationsUsecase {
  Future<Either<Failure, List<NotificationEntity>>> call({
    required String languageCode,
  });
}
