import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/data/services/bundled_layout_asset_loader.dart';
import 'package:jatra_nova/features/booking/data/services/demo_bus_layout_catalog_impl.dart';
import 'package:jatra_nova/features/booking/data/services/json_first_bus_layout_catalog_impl.dart';

class _FakeAssetBundle extends CachingAssetBundle {
  _FakeAssetBundle(this._handler);

  final Future<String> Function(String key) _handler;
  final List<String> requestedKeys = <String>[];

  @override
  Future<ByteData> load(String key) {
    throw UnimplementedError();
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) {
    requestedKeys.add(key);
    return _handler(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('JsonFirstBusLayoutCatalogImpl', () {
    test(
      '1 & 2. valid bundled JSON assets resolve for all three supported demo bus types with A1-D4 parity',
      () async {
        final catalog = JsonFirstBusLayoutCatalogImpl(
          BundledLayoutAssetLoader(assetBundle: rootBundle),
          DemoBusLayoutCatalogImpl(),
        );

        final expectedIds = <String, String>{
          'non_ac': 'demo_non_ac_2x2',
          'ac_business': 'demo_ac_business_2x1',
          'ac_sleeper': 'demo_ac_sleeper_multi_deck',
        };

        for (final entry in expectedIds.entries) {
          final result = await catalog.resolveLayoutForCoachType(entry.key);
          expect(result.isRight(), isTrue, reason: 'busType=${entry.key}');
          final layout = result.getOrElse(() => throw StateError('fail'));
          expect(layout.id, entry.value);
          expect(layout.localizedNames, isNotEmpty);
          expect(layout.bookableElements.length, 16);
        }
      },
    );

    test(
      '3 & 4. genuinely missing asset for known demo bus type falls back to DemoBusLayoutCatalogImpl and emits diagnostic warning',
      () async {
        final warnings = <String>[];
        final fakeBundle = _FakeAssetBundle((String key) async {
          throw FlutterError(
            'Unable to load asset: "$key".\nThe asset does not exist.',
          );
        });
        final catalog = JsonFirstBusLayoutCatalogImpl.forTesting(
          assetLoader: BundledLayoutAssetLoader(assetBundle: fakeBundle),
          fallbackCatalog: DemoBusLayoutCatalogImpl(),
          onDiagnosticWarning: warnings.add,
        );

        final result = await catalog.resolveLayoutForCoachType('non_ac');
        expect(result.isRight(), isTrue);
        final layout = result.getOrElse(() => throw StateError('fail'));
        expect(layout.id, 'demo_non_ac_2x2');
        // Fallback layout must remain distinguishable from JSON-loaded layout and not cached as JSON.
        expect(catalog.isCached('non_ac'), isFalse);
        expect(warnings.length, 1);
        expect(warnings.single, contains('non_ac'));
        expect(warnings.single, contains(AppAssets.layoutNonAc2x2));
      },
    );

    test(
      '5, 6 & 7. malformed JSON, parser failure, validation failure, and bundle unavailability fail without fallback',
      () async {
        final warnings = <String>[];
        late Future<String> Function(String) responder;
        final fakeBundle = _FakeAssetBundle((String key) => responder(key));
        final catalog = JsonFirstBusLayoutCatalogImpl.forTesting(
          assetLoader: BundledLayoutAssetLoader(assetBundle: fakeBundle),
          fallbackCatalog: DemoBusLayoutCatalogImpl(),
          onDiagnosticWarning: warnings.add,
        );

        // 5. Malformed JSON syntax
        responder = (_) async => '{invalid json';
        final malformed = await catalog.resolveLayoutForCoachType('non_ac');
        expect(
          malformed.fold((f) => f.code, (_) => null),
          'parse_invalid_json',
        );

        // 6. Parser failure (unsupported schema_version)
        responder = (_) async =>
            '{"schema_version": 99, "layout_id": "x", "coach_type_key": "non_ac", "renderer_kind": "grid", "decks": []}';
        final parserErr = await catalog.resolveLayoutForCoachType('non_ac');
        expect(
          parserErr.fold((f) => f.code, (_) => null),
          'parse_unsupported_schema_version',
        );

        // 7a. Validator failure (duplicate seat codes)
        responder = (_) async => '''
      {
        "schema_version": 1,
        "layout_id": "dup_seat_json",
        "coach_type_key": "non_ac",
        "renderer_kind": "grid",
        "decks": [
          {
            "id": "d0",
            "deck_order": 0,
            "render_mode": "grid",
            "grid_config": { "rows": 2, "columns": 2 },
            "elements": [
              { "id": "e1", "type": "seat", "seat_code": "A1", "row": 0, "column": 0 },
              { "id": "e2", "type": "seat", "seat_code": "A1", "row": 0, "column": 1 }
            ]
          }
        ]
      }
      ''';
        final valErr = await catalog.resolveLayoutForCoachType('non_ac');
        expect(valErr.fold((f) => f.code, (_) => null), 'duplicate_seat_id');

        // 7b. Infrastructure / bundle unavailability is NOT misclassified as missing asset fallback
        responder = (_) async =>
            throw StateError('AssetBundle channel unavailable');
        final infraErr = await catalog.resolveLayoutForCoachType('non_ac');
        expect(
          infraErr.fold((f) => f.code, (_) => null),
          'layout_asset_bundle_unavailable',
        );
        expect(warnings, isEmpty);
        expect(catalog.isCached('non_ac'), isFalse);
      },
    );

    test(
      '8. unsupported bus type returns notFound and never falls back',
      () async {
        final warnings = <String>[];
        final fakeBundle = _FakeAssetBundle(
          (String key) => rootBundle.loadString(key),
        );
        final catalog = JsonFirstBusLayoutCatalogImpl.forTesting(
          assetLoader: BundledLayoutAssetLoader(assetBundle: fakeBundle),
          fallbackCatalog: DemoBusLayoutCatalogImpl(),
          onDiagnosticWarning: warnings.add,
        );

        final result = await catalog.resolveLayoutForCoachType(
          'helicopter_vip',
        );
        expect(result.fold((f) => f.type, (_) => null), FailureType.notFound);
        expect(
          result.fold((f) => f.code, (_) => null),
          'unsupported_coach_layout',
        );
        expect(fakeBundle.requestedKeys, isEmpty);
        expect(warnings, isEmpty);
      },
    );

    test(
      '9, 10 & 12. caches successful validated layouts immutably and never caches failures',
      () async {
        var failNext = true;
        final fakeBundle = _FakeAssetBundle((String key) async {
          if (failNext) {
            return '{corrupt';
          }
          return rootBundle.loadString(key);
        });
        final catalog = JsonFirstBusLayoutCatalogImpl(
          BundledLayoutAssetLoader(assetBundle: fakeBundle),
          DemoBusLayoutCatalogImpl(),
        );

        // Failure is NOT cached.
        final first = await catalog.resolveLayoutForCoachType('non_ac');
        expect(first.isLeft(), isTrue);
        expect(catalog.isCached('non_ac'), isFalse);
        expect(fakeBundle.requestedKeys.length, 1);

        // Next valid load succeeds and populates cache.
        failNext = false;
        final second = await catalog.resolveLayoutForCoachType(' NON_AC ');
        expect(second.isRight(), isTrue);
        expect(catalog.isCached('non_ac'), isTrue);
        expect(fakeBundle.requestedKeys.length, 2);

        // Subsequent call hits cache without extra AssetBundle read.
        final third = await catalog.resolveLayoutForCoachType('non_ac');
        expect(third.isRight(), isTrue);
        expect(fakeBundle.requestedKeys.length, 2);

        // 12. Cached layout collections remain strictly immutable.
        final cachedLayout = third.getOrElse(() => throw StateError('fail'));
        expect(() => cachedLayout.decks.clear(), throwsUnsupportedError);
        expect(
          () => cachedLayout.localizedNames['fr'] = 'x',
          throwsUnsupportedError,
        );
        expect(
          () => cachedLayout.metadata['demo_only'] = false,
          throwsUnsupportedError,
        );
      },
    );

    test(
      '11. concurrent requests for the same bus type deduplicate asset loading',
      () async {
        final completer = Completer<String>();
        final fakeBundle = _FakeAssetBundle((String _) => completer.future);
        final catalog = JsonFirstBusLayoutCatalogImpl(
          BundledLayoutAssetLoader(assetBundle: fakeBundle),
          DemoBusLayoutCatalogImpl(),
        );

        final futures = <Future<Object>>[
          catalog.resolveLayoutForCoachType('non_ac'),
          catalog.resolveLayoutForCoachType(' NON_AC '),
          catalog.resolveLayoutForCoachType('non_ac'),
        ];

        expect(fakeBundle.requestedKeys.length, 1);

        final rawJson = await rootBundle.loadString(AppAssets.layoutNonAc2x2);
        completer.complete(rawJson);

        final results = await Future.wait(futures);
        expect(results.length, 3);
        expect(fakeBundle.requestedKeys.length, 1);
        expect(catalog.isCached('non_ac'), isTrue);
      },
    );
  });
}
