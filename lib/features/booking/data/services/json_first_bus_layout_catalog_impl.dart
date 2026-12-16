import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/data/services/bundled_layout_asset_loader.dart';
import 'package:jatra_nova/features/booking/data/services/demo_bus_layout_catalog_impl.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/services/i_bus_layout_catalog.dart';

typedef LayoutDiagnosticWarningLogger = void Function(String message);

/// JSON-first asynchronous physical bus layout catalog with validated
/// in-memory caching, concurrent request deduplication, and explicit
/// missing-asset-only compatibility fallback to [DemoBusLayoutCatalogImpl].
@LazySingleton(as: IBusLayoutCatalog)
class JsonFirstBusLayoutCatalogImpl implements IBusLayoutCatalog {
  JsonFirstBusLayoutCatalogImpl(this._assetLoader, this._fallbackCatalog)
    : _onDiagnosticWarning = _defaultDiagnosticLogger;

  @visibleForTesting
  JsonFirstBusLayoutCatalogImpl.forTesting({
    required BundledLayoutAssetLoader assetLoader,
    required DemoBusLayoutCatalogImpl fallbackCatalog,
    LayoutDiagnosticWarningLogger? onDiagnosticWarning,
  }) : _assetLoader = assetLoader,
       _fallbackCatalog = fallbackCatalog,
       _onDiagnosticWarning = onDiagnosticWarning ?? _defaultDiagnosticLogger;

  final BundledLayoutAssetLoader _assetLoader;
  final DemoBusLayoutCatalogImpl _fallbackCatalog;
  final LayoutDiagnosticWarningLogger _onDiagnosticWarning;

  final Map<String, BusLayout> _validatedCache = <String, BusLayout>{};
  final Map<String, Future<Either<Failure, BusLayout>>> _inFlight =
      <String, Future<Either<Failure, BusLayout>>>{};

  static void _defaultDiagnosticLogger(String message) {
    debugPrint(message);
  }

  @visibleForTesting
  bool isCached(String busType) =>
      _validatedCache.containsKey(busType.trim().toLowerCase());

  @override
  Future<Either<Failure, BusLayout>> resolveLayoutForCoachType(String busType) {
    final canonicalKey = busType.trim().toLowerCase();
    final assetPath =
        BundledLayoutAssetLoader.defaultCoachTypeAssetPaths[canonicalKey];
    if (assetPath == null) {
      return Future<Either<Failure, BusLayout>>.value(
        Left<Failure, BusLayout>(
          Failure(
            type: FailureType.notFound,
            code: 'unsupported_coach_layout',
            debugMessage: 'No layout mapping registered for "$canonicalKey".',
          ),
        ),
      );
    }

    final cached = _validatedCache[canonicalKey];
    if (cached != null) {
      return Future<Either<Failure, BusLayout>>.value(
        Right<Failure, BusLayout>(cached),
      );
    }

    final existingLoad = _inFlight[canonicalKey];
    if (existingLoad != null) {
      return existingLoad;
    }

    final future = _loadAndResolve(
      canonicalKey: canonicalKey,
      assetPath: assetPath,
    );
    _inFlight[canonicalKey] = future;
    return future.whenComplete(() {
      if (identical(_inFlight[canonicalKey], future)) {
        _inFlight.remove(canonicalKey);
      }
    });
  }

  Future<Either<Failure, BusLayout>> _loadAndResolve({
    required String canonicalKey,
    required String assetPath,
  }) async {
    final assetResult = await _assetLoader.loadAndValidateAsset(assetPath);
    return assetResult.fold(
      (Failure failure) {
        if (failure.code == 'layout_asset_missing') {
          _onDiagnosticWarning(
            'Layout-1C.2 warning: Missing bundled JSON layout asset "$assetPath" '
            'for coach type "$canonicalKey". Falling back to DemoBusLayoutCatalogImpl.',
          );
          return _fallbackCatalog.resolveLayoutForCoachTypeSync(canonicalKey);
        }
        return Left<Failure, BusLayout>(failure);
      },
      (BusLayout validatedLayout) {
        _validatedCache[canonicalKey] = validatedLayout;
        return Right<Failure, BusLayout>(validatedLayout);
      },
    );
  }
}
