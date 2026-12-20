import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_notification_event_detector.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistent deduplication and permission-prompt state store for Journey
/// Tracking local notifications without altering SQLite schema v3.
abstract class IJourneyTrackingNotificationDedupStore {
  bool hasDelivered(String dedupKey);
  Future<void> markDelivered(String dedupKey);
  Future<void> clearForBooking({
    required String ownerUserId,
    required String bookingNumber,
  });

  bool get hasRequestedPermission;
  Future<void> markPermissionRequested();
}

@LazySingleton(as: IJourneyTrackingNotificationDedupStore)
class PrefsJourneyTrackingNotificationDedupStoreImpl
    implements IJourneyTrackingNotificationDedupStore {
  PrefsJourneyTrackingNotificationDedupStoreImpl(this._preferences);

  static const String deliveredKeysPrefsKey =
      'journey_tracking_delivered_notification_keys_v1';
  static const String permissionRequestedPrefsKey =
      'journey_tracking_notif_permission_requested_v1';
  static const int maxRetainedKeys = 500;

  final SharedPreferences _preferences;

  List<String> _readKeys() =>
      _preferences.getStringList(deliveredKeysPrefsKey) ?? const <String>[];

  @override
  bool hasDelivered(String dedupKey) => _readKeys().contains(dedupKey);

  @override
  Future<void> markDelivered(String dedupKey) async {
    final current = List<String>.from(_readKeys());
    if (current.contains(dedupKey)) {
      return;
    }
    current.add(dedupKey);
    if (current.length > maxRetainedKeys) {
      current.removeRange(0, current.length - maxRetainedKeys);
    }
    await _preferences.setStringList(deliveredKeysPrefsKey, current);
  }

  @override
  Future<void> clearForBooking({
    required String ownerUserId,
    required String bookingNumber,
  }) async {
    final trimmedOwner = ownerUserId.trim();
    final trimmedBooking = bookingNumber.trim();
    if (trimmedOwner.isEmpty || trimmedBooking.isEmpty) {
      return;
    }
    final prefix = JourneyTrackingNotificationEventDetector.bookingScopePrefix(
      ownerUserId: trimmedOwner,
      bookingNumber: trimmedBooking,
    );
    final current = _readKeys();
    final retained = current
        .where((String key) => !key.startsWith(prefix))
        .toList(growable: false);
    if (retained.length != current.length) {
      await _preferences.setStringList(deliveredKeysPrefsKey, retained);
    }
  }

  @override
  bool get hasRequestedPermission =>
      _preferences.getBool(permissionRequestedPrefsKey) ?? false;

  @override
  Future<void> markPermissionRequested() =>
      _preferences.setBool(permissionRequestedPrefsKey, true);
}
