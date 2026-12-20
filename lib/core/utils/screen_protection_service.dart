import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

/// Platform abstraction for protecting sensitive E-Ticket screens against
/// screenshots and screen recording (backed by Android `FLAG_SECURE`).
abstract class IScreenProtectionService {
  /// Whether screenshot protection is currently requested for an active scope
  /// on a supported platform (Android).
  bool get isProtected;

  /// Number of currently active protection leases held by visible screens.
  @visibleForTesting
  int get activeLeaseCount;

  /// Acquires a protection lease for [leaseToken], enabling platform protection
  /// if not already active. Safe to invoke repeatedly with the same token.
  Future<void> acquire(Object leaseToken);

  /// Releases the protection lease for [leaseToken], disabling platform
  /// protection only once no active leases remain.
  Future<void> release(Object leaseToken);
}

/// Method-channel implementation of [IScreenProtectionService] targeting Android.
///
/// Uses [WindowManager.LayoutParams.FLAG_SECURE] on Android via
/// `com.jatranova.jatra_nova/screen_protection` and safely no-ops on
/// unsupported platforms or when platform exceptions occur.
@LazySingleton(as: IScreenProtectionService)
class ScreenProtectionServiceImpl implements IScreenProtectionService {
  ScreenProtectionServiceImpl()
    : _channel = const MethodChannel(channelName),
      _isAndroidPlatform = _defaultIsAndroidPlatform;

  @visibleForTesting
  ScreenProtectionServiceImpl.forTesting({
    MethodChannel? channel,
    bool Function()? isAndroidPlatform,
  }) : _channel = channel ?? const MethodChannel(channelName),
       _isAndroidPlatform = isAndroidPlatform ?? _defaultIsAndroidPlatform;

  static const String channelName = 'com.jatranova.jatra_nova/screen_protection';
  static const String enableMethod = 'enableProtection';
  static const String disableMethod = 'disableProtection';

  final MethodChannel _channel;
  final bool Function() _isAndroidPlatform;
  final Set<Object> _activeTokens = <Object>{};

  bool _isPlatformProtected = false;
  Future<void> _pendingSync = Future<void>.value();

  static bool _defaultIsAndroidPlatform() => !kIsWeb && Platform.isAndroid;

  @override
  bool get isProtected => _activeTokens.isNotEmpty && _isAndroidPlatform();

  @override
  @visibleForTesting
  int get activeLeaseCount => _activeTokens.length;

  @override
  Future<void> acquire(Object leaseToken) {
    _activeTokens.add(leaseToken);
    _pendingSync = _pendingSync.then((_) => _syncPlatformState());
    return _pendingSync;
  }

  @override
  Future<void> release(Object leaseToken) {
    _activeTokens.remove(leaseToken);
    _pendingSync = _pendingSync.then((_) => _syncPlatformState());
    return _pendingSync;
  }

  Future<void> _syncPlatformState() async {
    if (!_isAndroidPlatform()) {
      return;
    }
    final shouldProtect = _activeTokens.isNotEmpty;
    if (shouldProtect == _isPlatformProtected) {
      return;
    }
    try {
      await _channel.invokeMethod<void>(
        shouldProtect ? enableMethod : disableMethod,
      );
      _isPlatformProtected = shouldProtect;
    } on PlatformException {
      if (!shouldProtect) {
        _isPlatformProtected = false;
      }
    } on MissingPluginException {
      if (!shouldProtect) {
        _isPlatformProtected = false;
      }
    }
  }
}
