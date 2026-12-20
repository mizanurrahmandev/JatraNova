import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/utils/bloc_session_helpers.dart';
import 'package:jatra_nova/core/utils/journey_notification_gateway.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/journey_tracking/data/services/journey_tracking_notification_dedup_store.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_notification_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/i_journey_tracking_notification_coordinator.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/journey_tracking_notification_event_detector.dart';

/// Session-isolated, deduplicated offline coordinator for Journey Tracking
/// notifications (`Step 5`).
///
/// Guarantees:
/// - Only authenticated booking owners matching the live [SessionBloc] user ID
///   can receive notifications; guests never receive notifications.
/// - Account switches and logouts increment [_sessionGeneration] synchronously,
///   invalidating any in-flight permission or notification delivery calls.
/// - Persisted booking-level deduplication prevents duplicates across repeated
///   requests, sibling passenger tickets, screen recreations, and app restarts.
/// - Android 13+ notification permission is checked lazily and requested at
///   most once on an authenticated owner trigger, never at app startup.
@LazySingleton(as: IJourneyTrackingNotificationCoordinator)
class JourneyTrackingNotificationCoordinatorImpl
    implements IJourneyTrackingNotificationCoordinator {
  JourneyTrackingNotificationCoordinatorImpl(
    this._gateway,
    this._dedupStore,
    this._preferencesService,
    this._sessionBloc,
  ) {
    _lastSessionUserId = normalizeAuthenticatedSessionUserId(
      _sessionBloc.state,
    );
    _sessionSubscription = _sessionBloc.stream.listen((SessionState next) {
      final nextUserId = normalizeAuthenticatedSessionUserId(next);
      if (nextUserId != _lastSessionUserId) {
        _lastSessionUserId = nextUserId;
        _sessionGeneration++;
      }
    });
  }

  final IJourneyNotificationGateway _gateway;
  final IJourneyTrackingNotificationDedupStore _dedupStore;
  final IPreferencesService _preferencesService;
  final SessionBloc _sessionBloc;

  StreamSubscription<SessionState>? _sessionSubscription;
  String? _lastSessionUserId;
  int _sessionGeneration = 0;
  bool _isDisposed = false;
  final Set<String> _inFlightKeys = <String>{};

  bool _isStaleSession(int capturedGeneration, String expectedOwnerUserId) {
    if (_isDisposed || capturedGeneration != _sessionGeneration) {
      return true;
    }
    final liveUserId = normalizeAuthenticatedSessionUserId(_sessionBloc.state);
    return liveUserId == null || liveUserId != expectedOwnerUserId;
  }

  @override
  Future<void> onMutationSucceeded({
    required JourneyTrackingNotificationTrigger trigger,
    required JourneyTrackingEntity entity,
    required String expectedOwnerUserId,
    required String languageCode,
  }) async {
    final trimmedOwnerId = expectedOwnerUserId.trim();
    final capturedGeneration = _sessionGeneration;
    if (trimmedOwnerId.isEmpty ||
        _isStaleSession(capturedGeneration, trimmedOwnerId)) {
      return;
    }

    if (!_preferencesService.notifJourneyAlertsEnabled) {
      return;
    }

    final request = JourneyTrackingNotificationEventDetector.detect(
      trigger: trigger,
      entity: entity,
      ownerUserId: trimmedOwnerId,
      languageCode: languageCode,
    );
    if (request == null) {
      return;
    }

    if (_inFlightKeys.contains(request.dedupKey) ||
        _dedupStore.hasDelivered(request.dedupKey)) {
      return;
    }

    _inFlightKeys.add(request.dedupKey);
    try {
      var granted = await _gateway.isPermissionGranted();
      if (_isStaleSession(capturedGeneration, trimmedOwnerId)) {
        return;
      }

      if (!granted) {
        if (_dedupStore.hasRequestedPermission) {
          return;
        }
        await _dedupStore.markPermissionRequested();
        if (_isStaleSession(capturedGeneration, trimmedOwnerId)) {
          return;
        }
        granted = await _gateway.requestPermission();
        if (!granted || _isStaleSession(capturedGeneration, trimmedOwnerId)) {
          return;
        }
      }

      if (_dedupStore.hasDelivered(request.dedupKey) ||
          _isStaleSession(capturedGeneration, trimmedOwnerId)) {
        return;
      }

      final delivered = await _gateway.showNotification(request);
      if (!delivered || _isStaleSession(capturedGeneration, trimmedOwnerId)) {
        return;
      }

      await _dedupStore.markDelivered(request.dedupKey);
    } finally {
      _inFlightKeys.remove(request.dedupKey);
    }
  }

  @override
  Future<void> clearDeliveredEventsForBooking({
    required String expectedOwnerUserId,
    required String bookingNumber,
  }) async {
    final trimmedOwnerId = expectedOwnerUserId.trim();
    final capturedGeneration = _sessionGeneration;
    if (trimmedOwnerId.isEmpty ||
        _isStaleSession(capturedGeneration, trimmedOwnerId)) {
      return;
    }
    await _dedupStore.clearForBooking(
      ownerUserId: trimmedOwnerId,
      bookingNumber: bookingNumber,
    );
  }

  @override
  @disposeMethod
  Future<void> dispose() async {
    _isDisposed = true;
    _sessionGeneration++;
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
  }
}
