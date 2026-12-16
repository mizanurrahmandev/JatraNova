import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/data/parsers/bus_layout_json_parser.dart';
import 'package:jatra_nova/features/booking/data/services/bundled_layout_asset_loader.dart';
import 'package:jatra_nova/features/booking/data/services/demo_bus_layout_catalog_impl.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<TripSeatEntity> build16DemoTripSeats() {
    const cols = <String>['A', 'B', 'C', 'D'];
    return List<TripSeatEntity>.generate(16, (int i) {
      final row = (i ~/ 4) + 1;
      final col = cols[i % 4];
      final code = '$col$row';
      return TripSeatEntity(
        id: 'trip1_seat_$code',
        tripId: 'trip1',
        seatNumber: code,
        status: SeatAvailabilityStatus.available,
      );
    });
  }

  group('BusLayoutJsonParser', () {
    test(
      'parses valid grid layout with localized labels, weights, spans, and metadata',
      () {
        const raw = '''
      {
        "schema_version": 1,
        "layout_id": "grid_spanned_v1",
        "layout_revision": 3,
        "version": "1.2.0",
        "coach_type_key": "non_ac",
        "operator_id": "op_demo_jatranova",
        "localized_names": {
          "en": "Executive 2+2",
          "bn": "এক্সিকিউটিভ ২+২"
        },
        "renderer_kind": "grid",
        "metadata": {
          "category": "express",
          "nested": { "aisles": 1 },
          "tags": ["ac"]
        },
        "decks": [
          {
            "id": "deck_main",
            "deck_order": 0,
            "label_key": "main_deck",
            "localized_labels": {
              "en": "Main Deck",
              "bn": "মূল ডেক"
            },
            "render_mode": "grid",
            "grid_config": {
              "rows": 3,
              "columns": 5,
              "column_weights": [1.0, 1.0, 0.5, 1.0, 1.0],
              "row_gap": 12.0,
              "column_gap": 6.0,
              "cell_aspect_ratio": 0.95
            },
            "elements": [
              {
                "id": "el_driver",
                "type": "driver",
                "is_bookable": false,
                "row": 0,
                "column": 0,
                "row_span": 1,
                "col_span": 2,
                "localized_labels": { "en": "Driver", "bn": "চালক" }
              },
              {
                "id": "el_stairs",
                "type": "stairs",
                "is_bookable": false,
                "row": 0,
                "column": 3,
                "row_span": 2,
                "col_span": 2
              },
              {
                "id": "s_A1",
                "type": "seat",
                "is_bookable": true,
                "seat_code": "A1",
                "seat_category": "priority",
                "accessibility_tags": ["step_free", "wide"],
                "row": 1,
                "column": 0,
                "orientation": "forward",
                "hints": { "window": true, "nested_hint": [1, 2] },
                "metadata": { "note": "front" }
              }
            ]
          }
        ]
      }
      ''';

        final result = BusLayoutJsonParser.parseJsonString(raw);
        expect(result.isRight(), isTrue);
        final layout = result.getOrElse(
          () => throw StateError('expected Right'),
        );

        expect(layout.id, 'grid_spanned_v1');
        expect(layout.schemaVersion, 1);
        expect(layout.revision, 3);
        expect(layout.version, '1.2.0');
        expect(layout.coachTypeKey, 'non_ac');
        expect(layout.operatorId, 'op_demo_jatranova');
        expect(layout.rendererKind, LayoutRendererKind.grid);
        expect(layout.localizedNames['bn'], 'এক্সিকিউটিভ ২+২');
        expect(layout.metadata['category'], 'express');

        final deck = layout.decks.single;
        expect(deck.id, 'deck_main');
        expect(deck.renderMode, DeckRenderMode.grid);
        expect(deck.localizedLabels['bn'], 'মূল ডেক');
        expect(deck.gridConfig?.columnWeights, <double>[
          1.0,
          1.0,
          0.5,
          1.0,
          1.0,
        ]);
        expect(deck.gridConfig?.rowGap, 12.0);
        expect(deck.gridConfig?.columnGap, 6.0);
        expect(deck.gridConfig?.cellAspectRatio, 0.95);

        final stairs = deck.elements[1];
        expect(stairs.rowSpan, 2);
        expect(stairs.colSpan, 2);

        final seat = deck.elements[2];
        expect(seat.isBookable, isTrue);
        expect(seat.seatCode, 'A1');
        expect(seat.seatCategory, 'priority');
        expect(seat.accessibilityTags, <String>['step_free', 'wide']);
        expect(seat.rowSpan, 1);
        expect(seat.colSpan, 1);
        expect(seat.hints['orientation'], 'forward');
        expect(seat.hints['window'], isTrue);
        expect(
          (seat.hints['metadata'] as Map<String, Object?>)['note'],
          'front',
        );
      },
    );

    test(
      'parses valid multi-deck layout with freeform geometry and rotation',
      () {
        const raw = '''
      {
        "schema_version": 1,
        "layout_id": "sleeper_rotated",
        "layout_revision": 1,
        "renderer_kind": "multi_deck",
        "coach_type_key": "ac_sleeper",
        "decks": [
          {
            "id": "deck_lower",
            "deck_order": 0,
            "label_key": "lower_deck",
            "render_mode": "position",
            "canvas_size": { "width": 320, "height": 380 },
            "elements": [
              {
                "id": "ld_1",
                "type": "sleeper",
                "seat_code": "A1",
                "x": 16,
                "y": 64,
                "width": 76.5,
                "height": 56,
                "rotation": 15.0
              }
            ]
          },
          {
            "id": "deck_upper",
            "deck_order": 1,
            "label_key": "upper_deck",
            "render_mode": "hybrid",
            "grid_config": { "rows": 2, "columns": 2 },
            "canvas_size": { "width": 320, "height": 380 },
            "elements": [
              {
                "id": "ud_1",
                "type": "sleeper",
                "seat_code": "A2",
                "row": 0,
                "column": 0,
                "x": 16,
                "y": 64,
                "width": 76,
                "height": 56
              }
            ]
          }
        ]
      }
      ''';

        final result = BusLayoutJsonParser.parseJsonString(raw);
        expect(result.isRight(), isTrue);
        final layout = result.getOrElse(
          () => throw StateError('expected Right'),
        );
        expect(layout.rendererKind, LayoutRendererKind.multiDeck);
        expect(layout.decks.length, 2);
        expect(
          layout.decks[0].canvasSize,
          const LayoutCanvasSize(width: 320, height: 380),
        );
        expect(layout.decks[0].elements.single.rotationDeg, 15.0);
        expect(layout.decks[1].renderMode, DeckRenderMode.hybrid);
        expect(layout.decks[1].elements.single.row, 0);
        expect(layout.decks[1].elements.single.x, 16);
      },
    );

    test(
      'preserves unknown decorative element types while rejecting unknown bookable element types in validator',
      () {
        const unknownDecorJson = '''
      {
        "schema_version": 1,
        "layout_id": "custom_decor_coach",
        "coach_type_key": "non_ac",
        "renderer_kind": "grid",
        "decks": [
          {
            "id": "deck_0",
            "deck_order": 0,
            "render_mode": "grid",
            "grid_config": { "rows": 2, "columns": 2 },
            "elements": [
              {
                "id": "el_exit",
                "type": "emergency_exit",
                "is_bookable": false,
                "row": 0,
                "column": 0,
                "localized_labels": { "en": "Exit", "bn": "নির্গমন" }
              },
              {
                "id": "el_lounge",
                "type": "coffee_counter",
                "row": 0,
                "column": 1
              },
              {
                "id": "s_A1",
                "type": "seat",
                "seat_code": "A1",
                "row": 1,
                "column": 0
              }
            ]
          }
        ]
      }
      ''';

        final decorParsed = BusLayoutJsonParser.parseJsonString(
          unknownDecorJson,
        );
        expect(decorParsed.isRight(), isTrue);
        final decorLayout = decorParsed.getOrElse(
          () => throw StateError('fail'),
        );
        expect(
          decorLayout.decks.single.elements[0].elementTypeKey,
          'emergency_exit',
        );
        expect(decorLayout.decks.single.elements[0].knownType, isNull);
        expect(decorLayout.decks.single.elements[0].isBookable, isFalse);
        // Unknown type without is_bookable safely defaults to non-bookable decor.
        expect(
          decorLayout.decks.single.elements[1].elementTypeKey,
          'coffee_counter',
        );
        expect(decorLayout.decks.single.elements[1].knownType, isNull);
        expect(decorLayout.decks.single.elements[1].isBookable, isFalse);

        // Validator preserves unknown decorative elements cleanly.
        final decorValidated = BusLayoutValidator.validateLayout(decorLayout);
        expect(decorValidated.isRight(), isTrue);

        const unknownBookableJson = '''
      {
        "schema_version": 1,
        "layout_id": "custom_bookable_coach",
        "coach_type_key": "ac_business",
        "renderer_kind": "grid",
        "decks": [
          {
            "id": "deck_0",
            "deck_order": 0,
            "render_mode": "grid",
            "grid_config": { "rows": 1, "columns": 1 },
            "elements": [
              {
                "id": "rec_1",
                "type": "vip_recliner",
                "is_bookable": true,
                "seat_code": "R1",
                "row": 0,
                "column": 0
              }
            ]
          }
        ]
      }
      ''';

        final bookableParsed = BusLayoutJsonParser.parseJsonString(
          unknownBookableJson,
        );
        expect(bookableParsed.isRight(), isTrue);
        final bookableLayout = bookableParsed.getOrElse(
          () => throw StateError('fail'),
        );
        expect(
          bookableLayout.decks.single.elements.single.elementTypeKey,
          'vip_recliner',
        );
        expect(bookableLayout.decks.single.elements.single.knownType, isNull);
        expect(bookableLayout.decks.single.elements.single.isBookable, isTrue);

        // Validator must reject unknown bookable elements instead of exposing unrenderable seats.
        final bookableValidated = BusLayoutValidator.validateLayout(
          bookableLayout,
        );
        expect(
          bookableValidated.fold((f) => f.code, (_) => null),
          'unsupported_bookable_element',
        );
      },
    );

    test('handles null and empty optional fields cleanly', () {
      const raw = '''
      {
        "schema_version": 1,
        "layout_id": "minimal_optional",
        "coach_type_key": "non_ac",
        "operator_id": "",
        "localized_names": null,
        "metadata": null,
        "renderer_kind": "grid",
        "decks": [
          {
            "id": "d0",
            "deck_order": 0,
            "label_key": "",
            "localized_labels": {},
            "render_mode": "grid",
            "grid_config": { "rows": 1, "columns": 1, "column_weights": null, "cell_aspect_ratio": null },
            "canvas_size": null,
            "elements": [
              {
                "id": "e1",
                "type": "seat",
                "seat_code": "A1",
                "seat_category": "",
                "accessibility_tags": [],
                "hints": null,
                "row": 0,
                "column": 0
              }
            ]
          }
        ]
      }
      ''';

      final result = BusLayoutJsonParser.parseJsonString(raw);
      expect(result.isRight(), isTrue);
      final layout = result.getOrElse(() => throw StateError('fail'));
      expect(layout.coachTypeKey, 'non_ac');
      expect(layout.operatorId, isNull);
      expect(layout.version, '1.0.0');
      expect(layout.revision, 1);
      expect(layout.localizedNames, isEmpty);
      expect(layout.metadata, isEmpty);
      expect(layout.decks.single.labelKey, 'main_deck');
      expect(layout.decks.single.gridConfig?.columnWeights, isEmpty);
      expect(layout.decks.single.elements.single.seatCategory, isNull);
      expect(layout.decks.single.elements.single.accessibilityTags, isEmpty);
      expect(layout.decks.single.elements.single.hints, isEmpty);
    });

    test(
      'parsed collections and nested metadata/hints are unmodifiable and detached from source maps',
      () {
        final sourceNested = <String, Object?>{'count': 1};
        final sourceNames = <String, String>{'en': 'Original'};
        final sourceWeights = <double>[1.0, 0.5];
        final sourceTags = <String>['window'];
        final sourceHints = <String, Object?>{
          'nested': <int>[1, 2],
        };

        final sourceMap = <String, Object?>{
          'schema_version': 1,
          'layout_id': 'immut_test',
          'coach_type_key': 'non_ac',
          'renderer_kind': 'grid',
          'localized_names': sourceNames,
          'metadata': <String, Object?>{'nested': sourceNested},
          'decks': <Object?>[
            <String, Object?>{
              'id': 'd0',
              'deck_order': 0,
              'render_mode': 'grid',
              'grid_config': <String, Object?>{
                'rows': 1,
                'columns': 2,
                'column_weights': sourceWeights,
              },
              'elements': <Object?>[
                <String, Object?>{
                  'id': 's1',
                  'type': 'seat',
                  'seat_code': 'A1',
                  'row': 0,
                  'column': 0,
                  'accessibility_tags': sourceTags,
                  'hints': sourceHints,
                },
              ],
            },
          ],
        };

        final layout = BusLayoutJsonParser.parseMap(
          sourceMap,
        ).getOrElse(() => throw StateError('fail'));

        // Mutate original caller structures after parsing.
        sourceNames['en'] = 'Mutated';
        sourceNested['count'] = 999;
        sourceWeights.add(2.0);
        sourceTags.add('extra');
        (sourceHints['nested'] as List<int>).add(3);

        expect(layout.localizedNames['en'], 'Original');
        expect((layout.metadata['nested'] as Map<String, Object?>)['count'], 1);
        expect(layout.decks.single.gridConfig?.columnWeights, <double>[
          1.0,
          0.5,
        ]);
        expect(layout.decks.single.elements.single.accessibilityTags, <String>[
          'window',
        ]);
        expect(layout.decks.single.elements.single.hints['nested'], <int>[
          1,
          2,
        ]);

        // Direct mutation on parsed entities throws UnsupportedError.
        expect(() => layout.decks.clear(), throwsUnsupportedError);
        expect(() => layout.localizedNames['bn'] = 'x', throwsUnsupportedError);
        expect(
          () =>
              (layout.metadata['nested'] as Map<String, Object?>)['count'] = 2,
          throwsUnsupportedError,
        );
        expect(
          () => layout.decks.single.gridConfig!.columnWeights.add(1.0),
          throwsUnsupportedError,
        );
        expect(
          () => layout.decks.single.elements.single.accessibilityTags.add('x'),
          throwsUnsupportedError,
        );
        expect(
          () =>
              (layout.decks.single.elements.single.hints['nested']
                      as List<Object?>)
                  .add(9),
          throwsUnsupportedError,
        );
      },
    );

    test(
      'rejects malformed inputs, unsupported schema_version, wrong JSON types, invalid numbers, and blank type keys',
      () {
        String? failCode(String rawJson) => BusLayoutJsonParser.parseJsonString(
          rawJson,
        ).fold((Failure f) => f.code, (_) => null);

        String? failMapCode(Map<String, Object?> map) =>
            BusLayoutJsonParser.parseMap(
              map,
            ).fold((Failure f) => f.code, (_) => null);

        // Syntax / root type
        expect(failCode(''), 'parse_empty_json');
        expect(failCode('{bad json'), 'parse_invalid_json');
        expect(failCode('[1, 2, 3]'), 'parse_invalid_root_type');

        // Unsupported schema versions
        expect(
          failCode(
            '{"schema_version": 2, "layout_id": "x", "renderer_kind": "grid", "decks": []}',
          ),
          'parse_unsupported_schema_version',
        );
        expect(
          failCode(
            '{"schema_version": 0, "layout_id": "x", "renderer_kind": "grid", "decks": []}',
          ),
          'parse_unsupported_schema_version',
        );

        // Missing required fields (including required coach_type_key)
        expect(
          failCode('{"schema_version": 1}'),
          'parse_missing_required_field',
        );
        expect(
          failCode(
            '{"schema_version": 1, "layout_id": "x", "renderer_kind": "grid", "decks": [{"id": "d0", "deck_order": 0, "render_mode": "grid", "elements": []}]}',
          ),
          'parse_missing_required_field',
        );
        expect(
          failCode(
            '{"schema_version": 1, "layout_id": "x", "coach_type_key": null, "renderer_kind": "grid", "decks": [{"id": "d0", "deck_order": 0, "render_mode": "grid", "elements": []}]}',
          ),
          'parse_missing_required_field',
        );
        expect(
          failCode(
            '{"schema_version": 1, "layout_id": "x", "coach_type_key": "", "renderer_kind": "grid", "decks": []}',
          ),
          'parse_invalid_field_value',
        );
        expect(
          failCode(
            '{"schema_version": 1, "layout_id": "x", "coach_type_key": "   ", "renderer_kind": "grid", "decks": []}',
          ),
          'parse_invalid_field_value',
        );
        expect(
          failCode(
            '{"schema_version": 1, "layout_id": "x", "coach_type_key": 123, "renderer_kind": "grid", "decks": []}',
          ),
          'parse_invalid_field_type',
        );
        expect(
          failCode(
            '{"schema_version": 1, "layout_id": "x", "coach_type_key": "non_ac", "renderer_kind": "grid"}',
          ),
          'parse_missing_required_field',
        );
        expect(
          failCode('''
        {
          "schema_version": 1,
          "layout_id": "x",
          "coach_type_key": "non_ac",
          "renderer_kind": "grid",
          "decks": [
            { "id": "d0", "deck_order": 0, "render_mode": "grid", "elements": [{ "id": "e1" }] }
          ]
        }
        '''),
          'parse_missing_required_field',
        );

        // Wrong JSON types & empty/whitespace localized string values
        expect(
          failCode(
            '{"schema_version": "1", "layout_id": "x", "coach_type_key": "non_ac", "renderer_kind": "grid", "decks": []}',
          ),
          'parse_invalid_field_type',
        );
        expect(
          failCode(
            '{"schema_version": 1, "layout_id": "x", "coach_type_key": "non_ac", "renderer_kind": "grid", "localized_names": {"en": 42}, "decks": []}',
          ),
          'parse_invalid_field_type',
        );
        expect(
          failCode(
            '{"schema_version": 1, "layout_id": "x", "coach_type_key": "non_ac", "renderer_kind": "grid", "localized_names": {"en": ""}, "decks": []}',
          ),
          'parse_invalid_field_value',
        );
        expect(
          failCode(
            '{"schema_version": 1, "layout_id": "x", "coach_type_key": "non_ac", "renderer_kind": "grid", "localized_names": {"bn": "   "}, "decks": []}',
          ),
          'parse_invalid_field_value',
        );
        expect(
          failCode('''
        {
          "schema_version": 1,
          "layout_id": "x",
          "coach_type_key": "non_ac",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "localized_labels": {"bn": ""},
              "render_mode": "grid",
              "elements": []
            }
          ]
        }
        '''),
          'parse_invalid_field_value',
        );
        expect(
          failCode('''
        {
          "schema_version": 1,
          "layout_id": "x",
          "coach_type_key": "non_ac",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "grid",
              "elements": [{ "id": "e1", "type": "seat", "is_bookable": "yes" }]
            }
          ]
        }
        '''),
          'parse_invalid_field_type',
        );

        // Invalid numeric values & NaN/Infinity via parseMap
        expect(
          failCode(
            '{"schema_version": 1, "layout_id": "x", "coach_type_key": "non_ac", "renderer_kind": "grid", "decks": []}',
          ),
          'parse_invalid_field_value',
        );
        expect(
          failCode('''
        {
          "schema_version": 1,
          "layout_id": "x",
          "coach_type_key": "non_ac",
          "layout_revision": 0,
          "renderer_kind": "grid",
          "decks": [
            { "id": "d0", "deck_order": 0, "render_mode": "grid", "elements": [] }
          ]
        }
        '''),
          'parse_invalid_field_value',
        );
        expect(
          failMapCode(<String, Object?>{
            'schema_version': 1,
            'layout_id': 'x',
            'coach_type_key': 'ac_sleeper',
            'renderer_kind': 'position',
            'decks': <Object?>[
              <String, Object?>{
                'id': 'd0',
                'deck_order': 0,
                'render_mode': 'position',
                'canvas_size': <String, Object?>{
                  'width': double.nan,
                  'height': 200,
                },
                'elements': const <Object?>[],
              },
            ],
          }),
          'parse_invalid_field_value',
        );
        expect(
          failMapCode(<String, Object?>{
            'schema_version': 1,
            'layout_id': 'x',
            'coach_type_key': 'non_ac',
            'renderer_kind': 'grid',
            'decks': <Object?>[
              <String, Object?>{
                'id': 'd0',
                'deck_order': 0,
                'render_mode': 'grid',
                'grid_config': <String, Object?>{
                  'rows': 2,
                  'columns': 2,
                  'column_weights': <Object?>[1.0, -0.5],
                },
                'elements': const <Object?>[],
              },
            ],
          }),
          'parse_invalid_field_value',
        );
        expect(
          failMapCode(<String, Object?>{
            'schema_version': 1,
            'layout_id': 'x',
            'coach_type_key': 'non_ac',
            'renderer_kind': 'grid',
            'decks': <Object?>[
              <String, Object?>{
                'id': 'd0',
                'deck_order': 0,
                'render_mode': 'grid',
                'grid_config': <String, Object?>{
                  'rows': 2,
                  'columns': 2,
                  'column_weights': <Object?>[1.0, 1.0, 1.0],
                },
                'elements': const <Object?>[],
              },
            ],
          }),
          'parse_invalid_field_value',
        );
        expect(
          failCode('''
        {
          "schema_version": 1,
          "layout_id": "x",
          "coach_type_key": "non_ac",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "grid",
              "grid_config": { "rows": 2, "columns": 2 },
              "elements": [{ "id": "e1", "type": "seat", "row": 0, "column": 0, "row_span": 0 }]
            }
          ]
        }
        '''),
          'parse_invalid_field_value',
        );

        // Empty / whitespace element type keys
        expect(
          failCode('''
        {
          "schema_version": 1,
          "layout_id": "x",
          "coach_type_key": "non_ac",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "grid",
              "elements": [{ "id": "e1", "type": "   " }]
            }
          ]
        }
        '''),
          'parse_invalid_field_value',
        );

        // Duplicate hints vs orientation/metadata conflicts
        expect(
          failCode('''
        {
          "schema_version": 1,
          "layout_id": "conflict_orient",
          "coach_type_key": "ac_sleeper",
          "renderer_kind": "position",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "position",
              "canvas_size": { "width": 320, "height": 200 },
              "elements": [
                {
                  "id": "e1",
                  "type": "sleeper",
                  "seat_code": "A1",
                  "x": 10,
                  "y": 10,
                  "width": 60,
                  "height": 40,
                  "orientation": "vertical",
                  "hints": { "orientation": "horizontal" }
                }
              ]
            }
          ]
        }
        '''),
          'parse_invalid_field_value',
        );
        expect(
          failCode('''
        {
          "schema_version": 1,
          "layout_id": "conflict_meta",
          "coach_type_key": "non_ac",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "grid",
              "grid_config": { "rows": 2, "columns": 2 },
              "elements": [
                {
                  "id": "e1",
                  "type": "seat",
                  "seat_code": "A1",
                  "row": 0,
                  "column": 0,
                  "metadata": { "tier": "lower" },
                  "hints": { "metadata": { "tier": "upper" } }
                }
              ]
            }
          ]
        }
        '''),
          'parse_invalid_field_value',
        );
      },
    );

    test(
      'JSON-to-BusLayoutValidator integration enforces domain rules across parsed edge cases',
      () {
        String? validateJsonCode(String rawJson) {
          final parsed = BusLayoutJsonParser.parseJsonString(rawJson);
          expect(parsed.isRight(), isTrue, reason: 'JSON must parse cleanly');
          final layout = parsed.getOrElse(() => throw StateError('fail'));
          return BusLayoutValidator.validateLayout(
            layout,
          ).fold((Failure f) => f.code, (_) => null);
        }

        // 1. elements: [] produces no_bookable_seats
        expect(
          validateJsonCode('''
        {
          "schema_version": 1,
          "layout_id": "empty_elements",
          "coach_type_key": "non_ac",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "grid",
              "grid_config": { "rows": 2, "columns": 2 },
              "elements": []
            }
          ]
        }
        '''),
          'no_bookable_seats',
        );

        // 2. Duplicate element IDs rejected
        expect(
          validateJsonCode('''
        {
          "schema_version": 1,
          "layout_id": "dup_el",
          "coach_type_key": "non_ac",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "grid",
              "grid_config": { "rows": 2, "columns": 2 },
              "elements": [
                { "id": "same_id", "type": "seat", "seat_code": "A1", "row": 0, "column": 0 },
                { "id": "same_id", "type": "seat", "seat_code": "A2", "row": 0, "column": 1 }
              ]
            }
          ]
        }
        '''),
          'duplicate_layout_element_id',
        );

        // 3. Duplicate seat codes rejected
        expect(
          validateJsonCode('''
        {
          "schema_version": 1,
          "layout_id": "dup_seat",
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
        '''),
          'duplicate_seat_id',
        );

        // 4. Bookable element without seat_code rejected
        expect(
          validateJsonCode('''
        {
          "schema_version": 1,
          "layout_id": "missing_seat_code",
          "coach_type_key": "non_ac",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "grid",
              "grid_config": { "rows": 2, "columns": 2 },
              "elements": [
                { "id": "e1", "type": "seat", "is_bookable": true, "row": 0, "column": 0 }
              ]
            }
          ]
        }
        '''),
          'missing_seat_code',
        );

        // 5. Non-bookable element carrying seat_code rejected
        expect(
          validateJsonCode('''
        {
          "schema_version": 1,
          "layout_id": "decor_with_code",
          "coach_type_key": "non_ac",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "grid",
              "grid_config": { "rows": 2, "columns": 2 },
              "elements": [
                { "id": "d_el", "type": "driver", "is_bookable": false, "seat_code": "X1", "row": 0, "column": 0 },
                { "id": "s1", "type": "seat", "seat_code": "A1", "row": 1, "column": 0 }
              ]
            }
          ]
        }
        '''),
          'non_seat_has_seat_code',
        );

        // 6. Unknown decorative element preserved and excluded from bookableElements
        final unknownDecorRes = BusLayoutJsonParser.parseJsonString('''
      {
        "schema_version": 1,
        "layout_id": "decor_preserved",
        "coach_type_key": "non_ac",
        "renderer_kind": "grid",
        "decks": [
          {
            "id": "d0",
            "deck_order": 0,
            "render_mode": "grid",
            "grid_config": { "rows": 2, "columns": 2 },
            "elements": [
              { "id": "ex1", "type": "emergency_exit", "is_bookable": false, "row": 0, "column": 0 },
              { "id": "s1", "type": "seat", "seat_code": "A1", "row": 1, "column": 0 }
            ]
          }
        ]
      }
      ''').flatMap(BusLayoutValidator.validateLayout);
        expect(unknownDecorRes.isRight(), isTrue);
        final validatedDecor = unknownDecorRes.getOrElse(
          () => throw StateError('fail'),
        );
        expect(validatedDecor.allElements.length, 2);
        expect(validatedDecor.bookableElements.length, 1);
        expect(validatedDecor.bookableElements.single.seatCode, 'A1');

        // 7. Unknown bookable element rejected
        expect(
          validateJsonCode('''
        {
          "schema_version": 1,
          "layout_id": "unknown_bookable_rejected",
          "coach_type_key": "ac_business",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "grid",
              "grid_config": { "rows": 2, "columns": 2 },
              "elements": [
                { "id": "rec1", "type": "vip_recliner", "is_bookable": true, "seat_code": "R1", "row": 0, "column": 0 }
              ]
            }
          ]
        }
        '''),
          'unsupported_bookable_element',
        );
      },
    );
  });

  group('BundledLayoutAssetLoader & Demo Compatibility', () {
    test(
      'all three bundled JSON layout assets load, validate, and match legacy A1-D4 seat inventory',
      () async {
        final loader = BundledLayoutAssetLoader(assetBundle: rootBundle);
        final demoCatalog = DemoBusLayoutCatalogImpl();
        final tripSeats = build16DemoTripSeats();

        const pathsByCoachType = <String, String>{
          'non_ac': AppAssets.layoutNonAc2x2,
          'ac_business': AppAssets.layoutAcBusiness2x1,
          'ac_sleeper': AppAssets.layoutAcSleeperMultiDeck,
        };

        for (final entry in pathsByCoachType.entries) {
          final assetRes = await loader.loadAndValidateAsset(entry.value);
          expect(
            assetRes.isRight(),
            isTrue,
            reason: 'Failed asset: ${entry.value}',
          );
          final assetLayout = assetRes.getOrElse(
            () => throw StateError('fail'),
          );

          final coachRes = await loader.loadForCoachType(entry.key);
          expect(
            coachRes.isRight(),
            isTrue,
            reason: 'Coach load failed: ${entry.key}',
          );

          final mapped = BusLayoutValidator.mapSeatsToTrip(
            layout: assetLayout,
            tripSeats: tripSeats,
          );
          expect(
            mapped.isRight(),
            isTrue,
            reason: 'Seat mapping failed: ${entry.key}',
          );
          expect(mapped.getOrElse(() => throw StateError('fail')).length, 16);

          // Verify parity with existing hardcoded DemoBusLayoutCatalogImpl.
          final legacyLayout = (await demoCatalog.resolveLayoutForCoachType(
            entry.key,
          )).getOrElse(() => throw StateError('legacy fail'));
          expect(assetLayout.id, legacyLayout.id);
          expect(assetLayout.rendererKind, legacyLayout.rendererKind);
          expect(assetLayout.decks.length, legacyLayout.decks.length);
          expect(
            assetLayout.bookableElements.map((e) => e.seatCode).toSet(),
            legacyLayout.bookableElements.map((e) => e.seatCode).toSet(),
          );
        }

        final unknownRes = await loader.loadForCoachType('unknown_bus_type');
        expect(
          unknownRes.fold((f) => f.type, (_) => null),
          FailureType.notFound,
        );
      },
    );
  });
}
