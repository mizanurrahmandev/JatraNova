import 'package:jatra_nova/core/database/db_tables.dart';
import 'package:jatra_nova/features/handover/data/models/ticket_flex_request_model.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';

/// Hand-written SQLite row mapper for local [NotificationEntity] records (`D8`).
abstract final class NotificationDataMapper {
  static NotificationCategory parseCategory(String raw) {
    return switch (raw) {
      'booking' => NotificationCategory.booking,
      'payment' => NotificationCategory.payment,
      'reminder' => NotificationCategory.reminder,
      'delay' => NotificationCategory.delay,
      'cancellation' => NotificationCategory.cancellation,
      'exchange' => NotificationCategory.exchange,
      _ => throw FormatException('Unknown notification category: $raw'),
    };
  }

  static NotificationEntity fromMap(
    Map<String, Object?> row, {
    required String languageCode,
  }) {
    final relatedType = (row[NotificationsCols.relatedRecordType] as String?)
        ?.trim();
    final relatedId = (row[NotificationsCols.relatedRecordId] as String?)
        ?.trim();

    return NotificationEntity(
      id: row[NotificationsCols.id]! as String,
      title: TicketFlexDataMappers.pickLocalized(
        row,
        enCol: NotificationsCols.titleEn,
        bnCol: NotificationsCols.titleBn,
        languageCode: languageCode,
      ),
      message: TicketFlexDataMappers.pickLocalized(
        row,
        enCol: NotificationsCols.messageEn,
        bnCol: NotificationsCols.messageBn,
        languageCode: languageCode,
      ),
      category: parseCategory(row[NotificationsCols.category]! as String),
      isRead: (row[NotificationsCols.isRead] as int? ?? 0) == 1,
      createdAt: TicketFlexDataMappers.utcMsToLocalDateTime(
        row[NotificationsCols.createdAt]! as int,
      ),
      relatedRecordType: (relatedType != null && relatedType.isNotEmpty)
          ? relatedType
          : null,
      relatedRecordId: (relatedId != null && relatedId.isNotEmpty)
          ? relatedId
          : null,
    );
  }
}
