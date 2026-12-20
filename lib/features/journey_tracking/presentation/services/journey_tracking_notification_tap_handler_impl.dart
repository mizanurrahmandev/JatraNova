import 'dart:async';

import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/utils/journey_notification_gateway.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_notification_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_route_args.dart';
import 'package:jatra_nova/features/journey_tracking/domain/services/i_journey_tracking_notification_tap_handler.dart';

/// Handles cold-start and foreground Journey Tracking notification taps safely:
/// - Defers navigation until [SessionBloc] finishes initial restoration and
///   splash navigation settles outside `RoutePath.splash`.
/// - Deduplicates repeated deliveries of the same tap ID.
/// - Passes only `ticketNumber` via `JourneyTrackingArgs` (`extra`), never
///   placing mobile numbers or sensitive payloads in route URLs or trusting tap
///   payloads as authorization.
@LazySingleton(as: IJourneyTrackingNotificationTapHandler)
class JourneyTrackingNotificationTapHandlerImpl
    implements IJourneyTrackingNotificationTapHandler {
  JourneyTrackingNotificationTapHandlerImpl(
    this._gateway,
    this._sessionBloc,
    this._appRoute,
  );

  final IJourneyNotificationGateway _gateway;
  final SessionBloc _sessionBloc;
  final AppRoute _appRoute;

  StreamSubscription<JourneyTrackingNotificationTapPayload>? _tapSubscription;
  StreamSubscription<SessionState>? _sessionSubscription;
  bool _isInitialized = false;
  bool _isDisposed = false;
  JourneyTrackingNotificationTapPayload? _pendingTap;
  final Set<String> _handledTapIds = <String>{};

  @override
  Future<void> initialize() async {
    if (_isDisposed || _isInitialized) {
      return;
    }
    _isInitialized = true;

    _tapSubscription = _gateway.onTap.listen(_enqueueTap);
    _sessionSubscription = _sessionBloc.stream.listen((_) {
      _tryFlushPendingTap();
    });
    _appRoute.router.routerDelegate.addListener(_tryFlushPendingTap);

    final initialPayload = await _gateway.consumeInitialTapPayload();
    if (_isDisposed || initialPayload == null) {
      return;
    }
    _enqueueTap(initialPayload);
  }

  void _enqueueTap(JourneyTrackingNotificationTapPayload payload) {
    if (_isDisposed || !payload.isValid) {
      return;
    }
    if (_handledTapIds.contains(payload.tapId)) {
      return;
    }
    _pendingTap = payload;
    _tryFlushPendingTap();
  }

  void _tryFlushPendingTap() {
    if (_isDisposed) {
      return;
    }
    final payload = _pendingTap;
    if (payload == null) {
      return;
    }

    if (_sessionBloc.state.status == SessionStatus.initial) {
      return;
    }

    final matches = _appRoute.router.routerDelegate.currentConfiguration.matches;
    if (matches.isEmpty) {
      return;
    }
    final topMatch = matches.last;
    if (topMatch.matchedLocation == RoutePath.splash) {
      return;
    }

    _pendingTap = null;
    if (_handledTapIds.contains(payload.tapId)) {
      return;
    }
    _handledTapIds.add(payload.tapId);

    // Avoid pushing another Journey Tracking screen on top of the exact same
    // ticket already open.
    final currentExtra =
        _appRoute.router.routerDelegate.currentConfiguration.extra;
    if (topMatch.matchedLocation == RoutePath.journeyTracking &&
        currentExtra is JourneyTrackingArgs &&
        currentExtra.ticketNumber.trim() == payload.ticketNumber.trim()) {
      return;
    }

    scheduleMicrotask(() {
      if (_isDisposed) {
        return;
      }
      unawaited(
        _appRoute.router.push(
          RoutePath.journeyTracking,
          extra: JourneyTrackingArgs(ticketNumber: payload.ticketNumber.trim()),
        ),
      );
    });
  }

  @override
  @disposeMethod
  Future<void> dispose() async {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    _pendingTap = null;
    if (_isInitialized) {
      _appRoute.router.routerDelegate.removeListener(_tryFlushPendingTap);
    }
    await _tapSubscription?.cancel();
    _tapSubscription = null;
    await _sessionSubscription?.cancel();
    _sessionSubscription = null;
  }
}
