import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_notification_entities.dart';

/// Platform gateway for offline local notifications and notification-tap events.
abstract class IJourneyNotificationGateway {
  Stream<JourneyTrackingNotificationTapPayload> get onTap;

  Future<bool> isPermissionGranted();
  Future<bool> requestPermission();
  Future<bool> showNotification(JourneyTrackingNotificationRequest request);
  Future<JourneyTrackingNotificationTapPayload?> consumeInitialTapPayload();
  Future<void> dispose();
}

/// Android [MethodChannel] implementation of [IJourneyNotificationGateway].
///
/// Uses Android native `NotificationManager` + `POST_NOTIFICATIONS` runtime
/// checks (`API 33+`) via `com.jatranova.jatra_nova/journey_notifications`.
/// Safely no-ops on non-Android platforms and catches platform/plugin
/// exceptions without crashing.
@LazySingleton(as: IJourneyNotificationGateway)
class AndroidJourneyNotificationGatewayImpl
    implements IJourneyNotificationGateway {
  AndroidJourneyNotificationGatewayImpl()
    : _channel = const MethodChannel(channelName),
      _isAndroidPlatform = _defaultIsAndroidPlatform {
    _attachMethodCallHandler();
  }

  @visibleForTesting
  AndroidJourneyNotificationGatewayImpl.forTesting({
    MethodChannel? channel,
    bool Function()? isAndroidPlatform,
  }) : _channel = channel ?? const MethodChannel(channelName),
       _isAndroidPlatform = isAndroidPlatform ?? _defaultIsAndroidPlatform {
    _attachMethodCallHandler();
  }

  static const String channelName =
      'com.jatranova.jatra_nova/journey_notifications';
  static const String isPermissionGrantedMethod = 'isPermissionGranted';
  static const String requestPermissionMethod = 'requestPermission';
  static const String showNotificationMethod = 'showNotification';
  static const String consumeInitialTapMethod = 'consumeInitialTapPayload';
  static const String onNotificationTappedMethod = 'onNotificationTapped';

  final MethodChannel _channel;
  final bool Function() _isAndroidPlatform;
  final StreamController<JourneyTrackingNotificationTapPayload> _tapController =
      StreamController<JourneyTrackingNotificationTapPayload>.broadcast();
  bool _isDisposed = false;

  static bool _defaultIsAndroidPlatform() => !kIsWeb && Platform.isAndroid;

  void _attachMethodCallHandler() {
    if (!_isAndroidPlatform()) {
      return;
    }
    _channel.setMethodCallHandler((MethodCall call) async {
      if (_isDisposed || call.method != onNotificationTappedMethod) {
        return null;
      }
      final payload = parseTapPayload(call.arguments);
      if (payload != null && payload.isValid && !_tapController.isClosed) {
        _tapController.add(payload);
      }
      return null;
    });
  }

  @visibleForTesting
  static JourneyTrackingNotificationTapPayload? parseTapPayload(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final ticketNumber = raw['ticketNumber']?.toString().trim() ?? '';
    if (ticketNumber.isEmpty) {
      return null;
    }
    final tapId = raw['tapId']?.toString().trim() ?? '';
    return JourneyTrackingNotificationTapPayload(
      ticketNumber: ticketNumber,
      tapId: tapId.isEmpty ? 'tap:$ticketNumber' : tapId,
    );
  }

  @override
  Stream<JourneyTrackingNotificationTapPayload> get onTap =>
      _tapController.stream;

  @override
  Future<bool> isPermissionGranted() async {
    if (!_isAndroidPlatform()) {
      return false;
    }
    try {
      final result = await _channel.invokeMethod<bool>(
        isPermissionGrantedMethod,
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!_isAndroidPlatform()) {
      return false;
    }
    try {
      final result = await _channel.invokeMethod<bool>(requestPermissionMethod);
      return result ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> showNotification(
    JourneyTrackingNotificationRequest request,
  ) async {
    if (!_isAndroidPlatform()) {
      return false;
    }
    try {
      final result = await _channel.invokeMethod<bool>(
        showNotificationMethod,
        <String, Object>{
          'id': request.notificationId,
          'ticketNumber': request.ticketNumber,
          'tapId': request.dedupKey,
          'title': request.title,
          'body': request.body,
          'channelName': request.channelName,
          'channelDescription': request.channelDescription,
        },
      );
      return result ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<JourneyTrackingNotificationTapPayload?>
  consumeInitialTapPayload() async {
    if (!_isAndroidPlatform()) {
      return null;
    }
    try {
      final raw = await _channel.invokeMethod<Object?>(consumeInitialTapMethod);
      final parsed = parseTapPayload(raw);
      return (parsed != null && parsed.isValid) ? parsed : null;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  @disposeMethod
  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    if (_isAndroidPlatform()) {
      _channel.setMethodCallHandler(null);
    }
    await _tapController.close();
  }
}
