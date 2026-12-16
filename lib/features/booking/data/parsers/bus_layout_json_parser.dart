import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';

/// Handwritten, type-safe parser converting versioned physical bus-layout JSON
/// documents into immutable Layout-1A domain entities (`BusLayout`).
///
/// Parsing failures are strictly separated from domain layout validation and
/// never leak raw `TypeError` / null-check exceptions on malformed inputs.
abstract final class BusLayoutJsonParser {
  static const int currentSchemaVersion = 1;
  static const Set<int> supportedSchemaVersions = <int>{currentSchemaVersion};

  /// Decodes a raw UTF-8 JSON string and parses it into an immutable
  /// [BusLayout].
  static Either<Failure, BusLayout> parseJsonString(String rawJson) {
    if (rawJson.trim().isEmpty) {
      return const Left<Failure, BusLayout>(
        Failure(
          type: FailureType.validation,
          code: 'parse_empty_json',
          debugMessage: 'Layout JSON string is empty.',
        ),
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (e) {
      return Left<Failure, BusLayout>(
        Failure(
          type: FailureType.validation,
          code: 'parse_invalid_json',
          debugMessage: 'Malformed JSON syntax: ${e.message}',
        ),
      );
    }

    return parseDynamic(decoded);
  }

  /// Parses an arbitrary decoded JSON value (`Object?`) after verifying it is
  /// an object map with string keys.
  static Either<Failure, BusLayout> parseDynamic(Object? decoded) {
    if (decoded is! Map) {
      return const Left<Failure, BusLayout>(
        Failure(
          type: FailureType.validation,
          code: 'parse_invalid_root_type',
          debugMessage: 'Root layout JSON must be an object map.',
        ),
      );
    }
    return _parseRoot(decoded);
  }

  /// Convenience entrypoint for already-typed JSON maps.
  static Either<Failure, BusLayout> parseMap(Map<String, Object?> json) =>
      _parseRoot(json);

  static Either<Failure, BusLayout> _parseRoot(Map<Object?, Object?> raw) {
    try {
      final root = _normalizeStringKeyMap(raw, path: 'root');

      final schemaVersion = _requireInt(
        root,
        'schema_version',
        path: 'schema_version',
      );
      if (!supportedSchemaVersions.contains(schemaVersion)) {
        return Left<Failure, BusLayout>(
          Failure(
            type: FailureType.validation,
            code: 'parse_unsupported_schema_version',
            debugMessage: 'Unsupported schema_version: $schemaVersion',
          ),
        );
      }

      final layoutId = _requireNonEmptyString(
        root,
        'layout_id',
        path: 'layout_id',
      );
      final revision =
          _optionalInt(
            root,
            'layout_revision',
            path: 'layout_revision',
            min: 1,
          ) ??
          1;
      final version =
          _optionalTrimmedString(
            root,
            'version',
            path: 'version',
            allowEmpty: false,
          ) ??
          '1.0.0';
      final coachTypeKey = _requireNonEmptyString(
        root,
        'coach_type_key',
        path: 'coach_type_key',
      );
      final operatorId = _optionalNonEmptyOrNull(
        root,
        'operator_id',
        path: 'operator_id',
      );
      final localizedNames = _optionalStringMap(
        root,
        'localized_names',
        path: 'localized_names',
      );
      final rendererKind = _requireRendererKind(
        root,
        'renderer_kind',
        path: 'renderer_kind',
      );
      final metadata = _optionalFrozenMap(root, 'metadata', path: 'metadata');

      final rawDecks = _requireList(root, 'decks', path: 'decks');
      if (rawDecks.isEmpty) {
        return const Left<Failure, BusLayout>(
          Failure(
            type: FailureType.validation,
            code: 'parse_invalid_field_value',
            debugMessage: 'decks must be a non-empty list.',
          ),
        );
      }

      final parsedDecks = <DeckLayout>[];
      for (var i = 0; i < rawDecks.length; i++) {
        final rawDeck = rawDecks[i];
        if (rawDeck is! Map) {
          return Left<Failure, BusLayout>(
            Failure(
              type: FailureType.validation,
              code: 'parse_invalid_field_type',
              debugMessage: 'decks[$i] must be a JSON object.',
            ),
          );
        }
        parsedDecks.add(
          _parseDeck(
            _normalizeStringKeyMap(rawDeck, path: 'decks[$i]'),
            deckPath: 'decks[$i]',
          ),
        );
      }

      return Right<Failure, BusLayout>(
        BusLayout(
          id: layoutId,
          schemaVersion: schemaVersion,
          revision: revision,
          version: version,
          rendererKind: rendererKind,
          coachTypeKey: coachTypeKey,
          operatorId: operatorId,
          localizedNames: localizedNames,
          decks: List<DeckLayout>.unmodifiable(parsedDecks),
          metadata: metadata,
        ),
      );
    } on _ParseException catch (e) {
      return Left<Failure, BusLayout>(
        Failure(
          type: FailureType.validation,
          code: e.code,
          debugMessage: e.message,
        ),
      );
    }
  }

  static DeckLayout _parseDeck(
    Map<String, Object?> map, {
    required String deckPath,
  }) {
    final id = _requireNonEmptyString(map, 'id', path: '$deckPath.id');
    final deckOrder = _requireInt(
      map,
      'deck_order',
      path: '$deckPath.deck_order',
      min: 0,
    );
    final labelKeyRaw = _optionalTrimmedString(
      map,
      'label_key',
      path: '$deckPath.label_key',
      allowEmpty: true,
    );
    final labelKey = (labelKeyRaw == null || labelKeyRaw.isEmpty)
        ? 'main_deck'
        : labelKeyRaw;

    final localizedLabels = _optionalStringMap(
      map,
      'localized_labels',
      path: '$deckPath.localized_labels',
    );
    final renderMode = _requireDeckRenderMode(
      map,
      'render_mode',
      path: '$deckPath.render_mode',
    );

    GridDeckConfig? gridConfig;
    if (map.containsKey('grid_config') && map['grid_config'] != null) {
      final rawGrid = map['grid_config'];
      if (rawGrid is! Map) {
        throw _ParseException(
          code: 'parse_invalid_field_type',
          message: '$deckPath.grid_config must be an object.',
        );
      }
      gridConfig = _parseGridConfig(
        _normalizeStringKeyMap(rawGrid, path: '$deckPath.grid_config'),
        path: '$deckPath.grid_config',
      );
    }

    LayoutCanvasSize? canvasSize;
    if (map.containsKey('canvas_size') && map['canvas_size'] != null) {
      final rawCanvas = map['canvas_size'];
      if (rawCanvas is! Map) {
        throw _ParseException(
          code: 'parse_invalid_field_type',
          message: '$deckPath.canvas_size must be an object.',
        );
      }
      canvasSize = _parseCanvasSize(
        _normalizeStringKeyMap(rawCanvas, path: '$deckPath.canvas_size'),
        path: '$deckPath.canvas_size',
      );
    }

    final rawElements = _requireList(
      map,
      'elements',
      path: '$deckPath.elements',
    );
    final elements = <LayoutElement>[];
    for (var i = 0; i < rawElements.length; i++) {
      final rawEl = rawElements[i];
      if (rawEl is! Map) {
        throw _ParseException(
          code: 'parse_invalid_field_type',
          message: '$deckPath.elements[$i] must be a JSON object.',
        );
      }
      elements.add(
        _parseElement(
          _normalizeStringKeyMap(rawEl, path: '$deckPath.elements[$i]'),
          elPath: '$deckPath.elements[$i]',
        ),
      );
    }

    return DeckLayout(
      id: id,
      labelKey: labelKey,
      localizedLabels: localizedLabels,
      deckOrder: deckOrder,
      renderMode: renderMode,
      gridConfig: gridConfig,
      canvasSize: canvasSize,
      elements: List<LayoutElement>.unmodifiable(elements),
    );
  }

  static GridDeckConfig _parseGridConfig(
    Map<String, Object?> map, {
    required String path,
  }) {
    final rows = _requireInt(map, 'rows', path: '$path.rows', min: 1);
    final columns = _requireInt(map, 'columns', path: '$path.columns', min: 1);

    var columnWeights = const <double>[];
    if (map.containsKey('column_weights') && map['column_weights'] != null) {
      final rawWeights = map['column_weights'];
      if (rawWeights is! List) {
        throw _ParseException(
          code: 'parse_invalid_field_type',
          message: '$path.column_weights must be a list of numbers.',
        );
      }
      final parsedWeights = <double>[];
      for (var i = 0; i < rawWeights.length; i++) {
        final w = rawWeights[i];
        if (w is! num || !w.isFinite || w <= 0) {
          throw _ParseException(
            code: 'parse_invalid_field_value',
            message:
                '$path.column_weights[$i] must be a finite positive number.',
          );
        }
        parsedWeights.add(w.toDouble());
      }
      if (parsedWeights.isNotEmpty && parsedWeights.length != columns) {
        throw _ParseException(
          code: 'parse_invalid_field_value',
          message:
              '$path.column_weights length (${parsedWeights.length}) must equal columns ($columns).',
        );
      }
      columnWeights = List<double>.unmodifiable(parsedWeights);
    }

    final rowGap =
        _optionalFiniteDouble(map, 'row_gap', path: '$path.row_gap', min: 0) ??
        10.0;
    final columnGap =
        _optionalFiniteDouble(
          map,
          'column_gap',
          path: '$path.column_gap',
          min: 0,
        ) ??
        8.0;
    final cellAspectRatio = _optionalFiniteDouble(
      map,
      'cell_aspect_ratio',
      path: '$path.cell_aspect_ratio',
      exclusiveMin: 0,
    );

    return GridDeckConfig(
      rows: rows,
      columns: columns,
      columnWeights: columnWeights,
      rowGap: rowGap,
      columnGap: columnGap,
      cellAspectRatio: cellAspectRatio,
    );
  }

  static LayoutCanvasSize _parseCanvasSize(
    Map<String, Object?> map, {
    required String path,
  }) {
    final width = _requireFiniteDouble(
      map,
      'width',
      path: '$path.width',
      exclusiveMin: 0,
    );
    final height = _requireFiniteDouble(
      map,
      'height',
      path: '$path.height',
      exclusiveMin: 0,
    );
    return LayoutCanvasSize(width: width, height: height);
  }

  static LayoutElement _parseElement(
    Map<String, Object?> map, {
    required String elPath,
  }) {
    final id = _requireNonEmptyString(map, 'id', path: '$elPath.id');
    final typeKey = _requireNonEmptyString(map, 'type', path: '$elPath.type');
    final isBookable = _optionalBool(
      map,
      'is_bookable',
      path: '$elPath.is_bookable',
    );
    final seatCode = _optionalNonEmptyOrNull(
      map,
      'seat_code',
      path: '$elPath.seat_code',
    );
    final seatCategory = _optionalNonEmptyOrNull(
      map,
      'seat_category',
      path: '$elPath.seat_category',
    );
    final localizedLabels = _optionalStringMap(
      map,
      'localized_labels',
      path: '$elPath.localized_labels',
    );
    final accessibilityTags = _optionalStringList(
      map,
      'accessibility_tags',
      path: '$elPath.accessibility_tags',
    );

    final row = _optionalInt(map, 'row', path: '$elPath.row', min: 0);
    final column = _optionalInt(map, 'column', path: '$elPath.column', min: 0);
    final rowSpan =
        _optionalInt(map, 'row_span', path: '$elPath.row_span', min: 1) ?? 1;
    final colSpan =
        _optionalInt(map, 'col_span', path: '$elPath.col_span', min: 1) ?? 1;

    final x = _optionalFiniteDouble(map, 'x', path: '$elPath.x');
    final y = _optionalFiniteDouble(map, 'y', path: '$elPath.y');
    final width = _optionalFiniteDouble(
      map,
      'width',
      path: '$elPath.width',
      exclusiveMin: 0,
    );
    final height = _optionalFiniteDouble(
      map,
      'height',
      path: '$elPath.height',
      exclusiveMin: 0,
    );
    final rotationDeg =
        _optionalFiniteDouble(map, 'rotation', path: '$elPath.rotation') ?? 0.0;

    final orientation = _optionalNonEmptyOrNull(
      map,
      'orientation',
      path: '$elPath.orientation',
    );
    final rawHints = _optionalMutableCopyMap(
      map,
      'hints',
      path: '$elPath.hints',
    );
    final hasMetadataField =
        map.containsKey('metadata') && map['metadata'] != null;
    final rawMetadata = _optionalMutableCopyMap(
      map,
      'metadata',
      path: '$elPath.metadata',
    );

    if (orientation != null) {
      if (rawHints.containsKey('orientation')) {
        throw _ParseException(
          code: 'parse_invalid_field_value',
          message:
              '$elPath conflicts: both orientation and hints.orientation were provided.',
        );
      }
      rawHints['orientation'] = orientation;
    }
    if (hasMetadataField) {
      if (rawHints.containsKey('metadata')) {
        throw _ParseException(
          code: 'parse_invalid_field_value',
          message:
              '$elPath conflicts: both metadata and hints.metadata were provided.',
        );
      }
      if (rawMetadata.isNotEmpty) {
        rawHints['metadata'] = rawMetadata;
      }
    }

    final frozenHints = rawHints.isEmpty
        ? const <String, Object?>{}
        : _freezeMap(rawHints);

    return LayoutElement(
      id: id,
      elementTypeKey: typeKey,
      isBookable: isBookable,
      seatCode: seatCode,
      seatCategory: seatCategory,
      row: row,
      column: column,
      rowSpan: rowSpan,
      colSpan: colSpan,
      x: x,
      y: y,
      width: width,
      height: height,
      rotationDeg: rotationDeg,
      localizedLabels: localizedLabels,
      accessibilityTags: accessibilityTags,
      hints: frozenHints,
    );
  }

  static LayoutRendererKind _requireRendererKind(
    Map<String, Object?> map,
    String key, {
    required String path,
  }) {
    final raw = _requireNonEmptyString(map, key, path: path);
    return switch (raw.toLowerCase()) {
      'grid' => LayoutRendererKind.grid,
      'position' => LayoutRendererKind.position,
      'multi_deck' || 'multideck' => LayoutRendererKind.multiDeck,
      _ => throw _ParseException(
        code: 'parse_invalid_field_value',
        message: 'Unsupported renderer_kind at $path: "$raw"',
      ),
    };
  }

  static DeckRenderMode _requireDeckRenderMode(
    Map<String, Object?> map,
    String key, {
    required String path,
  }) {
    final raw = _requireNonEmptyString(map, key, path: path);
    return switch (raw.toLowerCase()) {
      'grid' => DeckRenderMode.grid,
      'position' => DeckRenderMode.position,
      'hybrid' => DeckRenderMode.hybrid,
      _ => throw _ParseException(
        code: 'parse_invalid_field_value',
        message: 'Unsupported render_mode at $path: "$raw"',
      ),
    };
  }

  static String _requireNonEmptyString(
    Map<String, Object?> map,
    String key, {
    required String path,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      throw _ParseException(
        code: 'parse_missing_required_field',
        message: 'Missing required string field: $path',
      );
    }
    final val = map[key];
    if (val is! String) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be a string.',
      );
    }
    final trimmed = val.trim();
    if (trimmed.isEmpty) {
      throw _ParseException(
        code: 'parse_invalid_field_value',
        message: '$path must not be empty or whitespace.',
      );
    }
    return trimmed;
  }

  static String? _optionalTrimmedString(
    Map<String, Object?> map,
    String key, {
    required String path,
    required bool allowEmpty,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      return null;
    }
    final val = map[key];
    if (val is! String) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be a string when provided.',
      );
    }
    final trimmed = val.trim();
    if (!allowEmpty && trimmed.isEmpty) {
      throw _ParseException(
        code: 'parse_invalid_field_value',
        message: '$path must not be empty when provided.',
      );
    }
    return trimmed;
  }

  static String? _optionalNonEmptyOrNull(
    Map<String, Object?> map,
    String key, {
    required String path,
  }) {
    final trimmed = _optionalTrimmedString(
      map,
      key,
      path: path,
      allowEmpty: true,
    );
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  static int _requireInt(
    Map<String, Object?> map,
    String key, {
    required String path,
    int? min,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      throw _ParseException(
        code: 'parse_missing_required_field',
        message: 'Missing required integer field: $path',
      );
    }
    final val = map[key];
    if (val is! int) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be an integer.',
      );
    }
    if (min != null && val < min) {
      throw _ParseException(
        code: 'parse_invalid_field_value',
        message: '$path must be >= $min (got $val).',
      );
    }
    return val;
  }

  static int? _optionalInt(
    Map<String, Object?> map,
    String key, {
    required String path,
    int? min,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      return null;
    }
    final val = map[key];
    if (val is! int) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be an integer when provided.',
      );
    }
    if (min != null && val < min) {
      throw _ParseException(
        code: 'parse_invalid_field_value',
        message: '$path must be >= $min (got $val).',
      );
    }
    return val;
  }

  static double _requireFiniteDouble(
    Map<String, Object?> map,
    String key, {
    required String path,
    double? exclusiveMin,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      throw _ParseException(
        code: 'parse_missing_required_field',
        message: 'Missing required numeric field: $path',
      );
    }
    final val = map[key];
    if (val is! num) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be a number.',
      );
    }
    if (!val.isFinite) {
      throw _ParseException(
        code: 'parse_invalid_field_value',
        message: '$path must be finite.',
      );
    }
    final asDouble = val.toDouble();
    if (exclusiveMin != null && asDouble <= exclusiveMin) {
      throw _ParseException(
        code: 'parse_invalid_field_value',
        message: '$path must be > $exclusiveMin (got $asDouble).',
      );
    }
    return asDouble;
  }

  static double? _optionalFiniteDouble(
    Map<String, Object?> map,
    String key, {
    required String path,
    double? min,
    double? exclusiveMin,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      return null;
    }
    final val = map[key];
    if (val is! num) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be a number when provided.',
      );
    }
    if (!val.isFinite) {
      throw _ParseException(
        code: 'parse_invalid_field_value',
        message: '$path must be finite.',
      );
    }
    final asDouble = val.toDouble();
    if (min != null && asDouble < min) {
      throw _ParseException(
        code: 'parse_invalid_field_value',
        message: '$path must be >= $min (got $asDouble).',
      );
    }
    if (exclusiveMin != null && asDouble <= exclusiveMin) {
      throw _ParseException(
        code: 'parse_invalid_field_value',
        message: '$path must be > $exclusiveMin (got $asDouble).',
      );
    }
    return asDouble;
  }

  static bool? _optionalBool(
    Map<String, Object?> map,
    String key, {
    required String path,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      return null;
    }
    final val = map[key];
    if (val is! bool) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be a boolean when provided.',
      );
    }
    return val;
  }

  static List<Object?> _requireList(
    Map<String, Object?> map,
    String key, {
    required String path,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      throw _ParseException(
        code: 'parse_missing_required_field',
        message: 'Missing required list field: $path',
      );
    }
    final val = map[key];
    if (val is! List) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be a list.',
      );
    }
    return val;
  }

  static Map<String, String> _optionalStringMap(
    Map<String, Object?> map,
    String key, {
    required String path,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      return const <String, String>{};
    }
    final val = map[key];
    if (val is! Map) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be a string-to-string object map.',
      );
    }
    final normalized = <String, String>{};
    for (final entry in val.entries) {
      if (entry.key is! String || entry.value is! String) {
        throw _ParseException(
          code: 'parse_invalid_field_type',
          message: '$path keys and values must both be strings.',
        );
      }
      final k = (entry.key! as String).trim();
      final v = (entry.value! as String).trim();
      if (k.isEmpty) {
        throw _ParseException(
          code: 'parse_invalid_field_value',
          message: '$path must not contain empty locale keys.',
        );
      }
      if (v.isEmpty) {
        throw _ParseException(
          code: 'parse_invalid_field_value',
          message: '$path["$k"] must not be empty or whitespace.',
        );
      }
      normalized[k] = v;
    }
    return normalized.isEmpty
        ? const <String, String>{}
        : Map<String, String>.unmodifiable(normalized);
  }

  static List<String> _optionalStringList(
    Map<String, Object?> map,
    String key, {
    required String path,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      return const <String>[];
    }
    final val = map[key];
    if (val is! List) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be a list of strings.',
      );
    }
    final result = <String>[];
    for (var i = 0; i < val.length; i++) {
      final item = val[i];
      if (item is! String) {
        throw _ParseException(
          code: 'parse_invalid_field_type',
          message: '$path[$i] must be a string.',
        );
      }
      final trimmed = item.trim();
      if (trimmed.isNotEmpty) {
        result.add(trimmed);
      }
    }
    return result.isEmpty
        ? const <String>[]
        : List<String>.unmodifiable(result);
  }

  static Map<String, Object?> _optionalFrozenMap(
    Map<String, Object?> map,
    String key, {
    required String path,
  }) {
    final mutable = _optionalMutableCopyMap(map, key, path: path);
    return mutable.isEmpty ? const <String, Object?>{} : _freezeMap(mutable);
  }

  static Map<String, Object?> _optionalMutableCopyMap(
    Map<String, Object?> map,
    String key, {
    required String path,
  }) {
    if (!map.containsKey(key) || map[key] == null) {
      return <String, Object?>{};
    }
    final val = map[key];
    if (val is! Map) {
      throw _ParseException(
        code: 'parse_invalid_field_type',
        message: '$path must be an object map.',
      );
    }
    return _normalizeStringKeyMap(val, path: path);
  }

  static Map<String, Object?> _normalizeStringKeyMap(
    Map<Object?, Object?> raw, {
    required String path,
  }) {
    final out = <String, Object?>{};
    for (final entry in raw.entries) {
      if (entry.key is! String) {
        throw _ParseException(
          code: 'parse_invalid_field_type',
          message: '$path contains a non-string key.',
        );
      }
      out[entry.key! as String] = entry.value;
    }
    return out;
  }

  static Map<String, Object?> _freezeMap(Map<Object?, Object?> input) {
    final frozen = <String, Object?>{};
    for (final entry in input.entries) {
      final key = entry.key is String
          ? entry.key! as String
          : throw _ParseException(
              code: 'parse_invalid_field_type',
              message: 'Nested map contains a non-string key.',
            );
      frozen[key] = _freezeValue(entry.value);
    }
    return Map<String, Object?>.unmodifiable(frozen);
  }

  static Object? _freezeValue(Object? value) {
    if (value is Map) {
      return _freezeMap(value);
    }
    if (value is List) {
      return List<Object?>.unmodifiable(value.map(_freezeValue));
    }
    return value;
  }
}

class _ParseException implements Exception {
  const _ParseException({required this.code, required this.message});

  final String code;
  final String message;
}
