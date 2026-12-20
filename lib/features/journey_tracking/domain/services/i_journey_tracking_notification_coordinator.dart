import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_notification_entities.dart';

/// Coordinates offline Journey Tracking notification emission, deduplication,
/// and reset cleanup without coupling notification logic to `JourneyTrackingBloc`.
abstract class IJourneyTrackingNotificationCoordinator {
  /// Evaluates [entity] from a committed authenticated [trigger] and dispatches
  /// a deduplicated local notification when one of the 5 approved events applies.
  Future<void> onMutationSucceeded({
    required JourneyTrackingNotificationTrigger trigger,
    required JourneyTrackingEntity entity,
    required String expectedOwnerUserId,
    required String languageCode,
  });

  /// Clears delivered deduplication keys for [bookingNumber] under
  /// [expectedOwnerUserId] after an explicit demo reset mutation succeeds.
  Future<void> clearDeliveredEventsForBooking({
    required String expectedOwnerUserId,
    required String bookingNumber,
  });

  Future<void> dispose();
}
