import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/utils/screen_protection_service.dart';

/// Acquires [IScreenProtectionService] protection while its enclosing
/// [PageRoute] is active and visible, releasing it automatically when covered
/// by another [PageRoute], popped, or disposed.
class ScreenProtectionScope extends StatefulWidget {
  const ScreenProtectionScope({
    super.key,
    required this.child,
    this.protectionService,
    this.routeObserver,
  });

  final Widget child;
  final IScreenProtectionService? protectionService;
  final RouteObserver<PageRoute<dynamic>>? routeObserver;

  @override
  State<ScreenProtectionScope> createState() => _ScreenProtectionScopeState();
}

class _ScreenProtectionScopeState extends State<ScreenProtectionScope>
    with RouteAware {
  final Object _leaseToken = Object();

  IScreenProtectionService? _acquiredService;
  RouteObserver<PageRoute<dynamic>>? _subscribedObserver;
  PageRoute<dynamic>? _subscribedRoute;
  bool _isCoveredByPageRoute = false;
  bool _isPopped = false;

  IScreenProtectionService? _resolveService() {
    final override = widget.protectionService;
    if (override != null) {
      return override;
    }
    if (getIt.isRegistered<IScreenProtectionService>()) {
      return getIt<IScreenProtectionService>();
    }
    return null;
  }

  RouteObserver<PageRoute<dynamic>>? _resolveObserver() {
    final override = widget.routeObserver;
    if (override != null) {
      return override;
    }
    if (getIt.isRegistered<RouteObserver<PageRoute<dynamic>>>()) {
      return getIt<RouteObserver<PageRoute<dynamic>>>();
    }
    return null;
  }

  void _acquire() {
    if (_acquiredService != null) {
      return;
    }
    final service = _resolveService();
    if (service == null) {
      return;
    }
    _acquiredService = service;
    unawaited(service.acquire(_leaseToken));
  }

  void _release() {
    final service = _acquiredService;
    if (service == null) {
      return;
    }
    _acquiredService = null;
    unawaited(service.release(_leaseToken));
  }

  void _syncRouteSubscriptionAndProtection() {
    final route = ModalRoute.of(context);
    final observer = _resolveObserver();
    if (route is PageRoute<dynamic>) {
      if (!identical(_subscribedRoute, route) ||
          !identical(_subscribedObserver, observer)) {
        _subscribedObserver?.unsubscribe(this);
        _subscribedRoute = route;
        _subscribedObserver = observer;
        _subscribedObserver?.subscribe(this, route);
        _isCoveredByPageRoute = false;
        _isPopped = false;
      }
      if (!_isPopped && !_isCoveredByPageRoute && route.isActive) {
        _acquire();
      } else {
        _release();
      }
      return;
    }

    _subscribedObserver?.unsubscribe(this);
    _subscribedRoute = null;
    _subscribedObserver = null;
    if (!_isPopped && (route == null || route.isActive)) {
      _acquire();
    } else {
      _release();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRouteSubscriptionAndProtection();
  }

  @override
  void didUpdateWidget(covariant ScreenProtectionScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.protectionService, widget.protectionService)) {
      _release();
    }
    _syncRouteSubscriptionAndProtection();
  }

  @override
  void didPush() {
    _isCoveredByPageRoute = false;
    _isPopped = false;
    _acquire();
  }

  @override
  void didPopNext() {
    _isCoveredByPageRoute = false;
    _isPopped = false;
    _acquire();
  }

  @override
  void didPushNext() {
    _isCoveredByPageRoute = true;
    _release();
  }

  @override
  void didPop() {
    _isPopped = true;
    _release();
  }

  @override
  void dispose() {
    _subscribedObserver?.unsubscribe(this);
    _subscribedObserver = null;
    _subscribedRoute = null;
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
