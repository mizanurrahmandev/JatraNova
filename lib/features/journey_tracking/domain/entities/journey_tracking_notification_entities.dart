import 'package:equatable/equatable.dart';

/// Approved mutation sources capable of producing Journey Tracking notifications.
enum JourneyTrackingNotificationTrigger { stageAdvanced, delaySimulated }

/// Approved Journey Tracking local notification event categories (`Step 5`).
enum JourneyTrackingNotificationEventType {
  departure,
  transferHubArrival,
  leg2Boarding,
  journeyCompleted,
  simulatedDelay,
}

/// Immutable notification payload prepared for an authenticated booking owner
/// after a genuine Journey Tracking stage transition or delay mutation.
class JourneyTrackingNotificationRequest extends Equatable {
  const JourneyTrackingNotificationRequest({
    required this.dedupKey,
    required this.notificationId,
    required this.ticketNumber,
    required this.bookingNumber,
    required this.ownerUserId,
    required this.legOrder,
    required this.eventType,
    required this.title,
    required this.body,
    required this.channelName,
    required this.channelDescription,
  });

  final String dedupKey;
  final int notificationId;
  final String ticketNumber;
  final String bookingNumber;
  final String ownerUserId;
  final int legOrder;
  final JourneyTrackingNotificationEventType eventType;
  final String title;
  final String body;
  final String channelName;
  final String channelDescription;

  @override
  List<Object?> get props => <Object?>[
    dedupKey,
    notificationId,
    ticketNumber,
    bookingNumber,
    ownerUserId,
    legOrder,
    eventType,
    title,
    body,
    channelName,
    channelDescription,
  ];

  @override
  String toString() =>
      'JourneyTrackingNotificationRequest(eventType: $eventType, legOrder: $legOrder, notificationId: $notificationId)';
}

/// Minimal payload delivered when a user taps a Journey Tracking notification.
///
/// Never stores guest mobile numbers or trusted owner identity claims; route
/// access is always revalidated through `SessionBloc` and SQLite.
class JourneyTrackingNotificationTapPayload extends Equatable {
  const JourneyTrackingNotificationTapPayload({
    required this.ticketNumber,
    required this.tapId,
  });

  final String ticketNumber;
  final String tapId;

  bool get isValid => ticketNumber.trim().isNotEmpty;

  @override
  List<Object?> get props => <Object?>[ticketNumber, tapId];

  @override
  String toString() =>
      'JourneyTrackingNotificationTapPayload(hasTicket: ${ticketNumber.trim().isNotEmpty}, hasTapId: ${tapId.trim().isNotEmpty})';
}
