import 'package:equatable/equatable.dart';

/// Categories stored on SQLite `notifications.category` (`D8`).
enum NotificationCategory {
  booking,
  payment,
  reminder,
  delay,
  cancellation,
  exchange,
}

/// Authenticated user-scoped local notification entity (`D8`).
///
/// Omits owner user UUIDs and never stores raw QR tokens or secrets.
class NotificationEntity extends Equatable {
  const NotificationEntity({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.isRead,
    required this.createdAt,
    this.relatedRecordType,
    this.relatedRecordId,
  });

  final String id;
  final String title;
  final String message;
  final NotificationCategory category;
  final bool isRead;
  final DateTime createdAt;
  final String? relatedRecordType;
  final String? relatedRecordId;

  NotificationEntity copyWith({bool? isRead}) {
    return NotificationEntity(
      id: id,
      title: title,
      message: message,
      category: category,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
      relatedRecordType: relatedRecordType,
      relatedRecordId: relatedRecordId,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    title,
    message,
    category,
    isRead,
    createdAt,
    relatedRecordType,
    relatedRecordId,
  ];
}
