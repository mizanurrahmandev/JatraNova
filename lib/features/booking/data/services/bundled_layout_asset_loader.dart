import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/data/parsers/bus_layout_json_parser.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';

/// Independently testable offline loader that reads bundled versioned layout
/// JSON assets, parses them via [BusLayoutJsonParser], and validates them with
/// [BusLayoutValidator].
@lazySingleton
class BundledLayoutAssetLoader {
  BundledLayoutAssetLoader({AssetBundle? assetBundle})
    : _assetBundle = assetBundle ?? rootBundle;

  final AssetBundle _assetBundle;

  static const Map<String, String> defaultCoachTypeAssetPaths =
      <String, String>{
        'non_ac': AppAssets.layoutNonAc2x2,
        'ac_business': AppAssets.layoutAcBusiness2x1,
        'ac_sleeper': AppAssets.layoutAcSleeperMultiDeck,
      };

  /// Loads and parses a bundled JSON layout without running domain validation.
  Future<Either<Failure, BusLayout>> loadAndParseAsset(String assetPath) async {
    final trimmed = assetPath.trim();
    if (trimmed.isEmpty) {
      return const Left<Failure, BusLayout>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_layout_asset_path',
          debugMessage: 'Asset path must not be empty.',
        ),
      );
    }

    final String rawJson;
    try {
      rawJson = await _assetBundle.loadString(trimmed);
    } on FlutterError catch (e) {
      if (_isMissingAssetFlutterError(e)) {
        return Left<Failure, BusLayout>(
          Failure(
            type: FailureType.notFound,
            code: 'layout_asset_missing',
            debugMessage: 'Missing layout asset "$trimmed": ${e.message}',
          ),
        );
      }
      return Left<Failure, BusLayout>(
        Failure(
          type: FailureType.unknown,
          code: 'layout_asset_bundle_unavailable',
          debugMessage: 'Asset bundle error for "$trimmed": ${e.message}',
        ),
      );
    } catch (e) {
      return Left<Failure, BusLayout>(
        Failure(
          type: FailureType.unknown,
          code: 'layout_asset_bundle_unavailable',
          debugMessage: 'Asset bundle unavailable for "$trimmed": $e',
        ),
      );
    }

    return BusLayoutJsonParser.parseJsonString(rawJson);
  }

  /// Loads, parses, and validates a bundled JSON layout against
  /// [BusLayoutValidator.validateLayout].
  Future<Either<Failure, BusLayout>> loadAndValidateAsset(
    String assetPath,
  ) async {
    final parsed = await loadAndParseAsset(assetPath);
    return parsed.fold(
      Left<Failure, BusLayout>.new,
      BusLayoutValidator.validateLayout,
    );
  }

  static bool _isMissingAssetFlutterError(FlutterError error) {
    final msg = error.message.toLowerCase();
    return msg.contains('unable to load asset') ||
        msg.contains('does not exist') ||
        msg.contains('not found');
  }

  /// Loads, parses, and validates the bundled JSON layout mapped to a known
  /// demo [busType] (`non_ac`, `ac_business`, `ac_sleeper`).
  Future<Either<Failure, BusLayout>> loadForCoachType(String busType) async {
    final key = busType.trim().toLowerCase();
    final assetPath = defaultCoachTypeAssetPaths[key];
    if (assetPath == null) {
      return const Left<Failure, BusLayout>(
        Failure(type: FailureType.notFound, code: 'unsupported_coach_layout'),
      );
    }
    return loadAndValidateAsset(assetPath);
  }
}
