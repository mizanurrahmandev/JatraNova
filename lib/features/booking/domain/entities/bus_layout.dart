import 'package:equatable/equatable.dart';

/// Strategy selector for layout-level rendering (`grid`, `position`,
/// `multiDeck`).
enum LayoutRendererKind { grid, position, multiDeck }

/// Deck-level rendering mode (`grid`, `position`, `hybrid`).
enum DeckRenderMode { grid, position, hybrid }

/// Supported built-in physical/structural element types inside a [DeckLayout].
///
/// Unknown future element types are preserved via [LayoutElement.elementTypeKey]
/// without forcing every new type into this closed enum.
enum LayoutElementType {
  seat,
  sleeper,
  aisle,
  door,
  driver,
  stairs,
  empty,
  toilet,
}

/// Immutable grid geometry configuration for a grid- or hybrid-mode [DeckLayout].
class GridDeckConfig extends Equatable {
  const GridDeckConfig({
    required this.rows,
    required this.columns,
    this.columnWeights = const <double>[],
    this.rowGap = 10.0,
    this.columnGap = 8.0,
    this.cellAspectRatio,
  });

  final int rows;
  final int columns;
  final List<double> columnWeights;
  final double rowGap;
  final double columnGap;
  final double? cellAspectRatio;

  bool get hasCustomColumnWeights => columnWeights.isNotEmpty;

  @override
  List<Object?> get props => <Object?>[
    rows,
    columns,
    columnWeights,
    rowGap,
    columnGap,
    cellAspectRatio,
  ];
}

/// Immutable logical canvas size for positional or hybrid [DeckLayout]s.
class LayoutCanvasSize extends Equatable {
  const LayoutCanvasSize({required this.width, required this.height});

  final double width;
  final double height;

  @override
  List<Object?> get props => <Object?>[width, height];
}

/// Single structural or bookable item inside a coach deck.
///
/// Layout definition remains strictly separate from trip-specific seat
/// availability (`TripSeatEntity`); bookable items link via [seatCode].
class LayoutElement extends Equatable {
  const LayoutElement({
    required this.id,
    LayoutElementType? type,
    String? elementTypeKey,
    bool? isBookable,
    this.seatCode,
    this.seatCategory,
    this.row,
    this.column,
    this.rowSpan = 1,
    this.colSpan = 1,
    this.x,
    this.y,
    this.width,
    this.height,
    this.rotationDeg = 0,
    this.localizedLabels = const <String, String>{},
    this.accessibilityTags = const <String>[],
    this.hints = const <String, Object?>{},
  }) : assert(
         type != null || (elementTypeKey != null && elementTypeKey != ''),
         'Either type or non-empty elementTypeKey must be provided.',
       ),
       _type = type,
       _elementTypeKey = elementTypeKey,
       _isBookable = isBookable;

  final String id;
  final LayoutElementType? _type;
  final String? _elementTypeKey;
  final bool? _isBookable;
  final String? seatCode;
  final String? seatCategory;
  final int? row;
  final int? column;
  final int rowSpan;
  final int colSpan;
  final double? x;
  final double? y;
  final double? width;
  final double? height;
  final double rotationDeg;
  final Map<String, String> localizedLabels;
  final List<String> accessibilityTags;
  final Map<String, Object?> hints;

  /// Canonical string identifier for this element's type (retains unknown
  /// element types such as `'recliner'` or `'emergency_exit'`).
  ///
  /// When a non-empty [elementTypeKey] is supplied alongside [type], the
  /// canonical [elementTypeKey] takes precedence; empty or whitespace-only
  /// keys fall back safely to `_type?.name ?? ''` without throwing.
  String get elementTypeKey {
    final raw = _elementTypeKey?.trim();
    if (raw != null && raw.isNotEmpty) {
      return raw;
    }
    return _type?.name ?? '';
  }

  /// Known built-in enum value when [elementTypeKey] matches a core type, or
  /// `null` for extensible/unknown element types (including when
  /// [elementTypeKey] is whitespace-only with no fallback [type]).
  ///
  /// When both a non-empty [elementTypeKey] and [type] are supplied,
  /// [knownType] resolves strictly from [elementTypeKey] so conflicting legacy
  /// arguments never coerce an unknown key into a known enum value.
  LayoutElementType? get knownType {
    final raw = _elementTypeKey?.trim();
    if (raw != null && raw.isNotEmpty) {
      return _parseKnownType(raw);
    }
    return _type;
  }

  bool get isKnownType => knownType != null;

  /// Backward-compatible non-null enum view for existing closed renderers.
  LayoutElementType get type =>
      knownType ??
      (isBookable ? LayoutElementType.seat : LayoutElementType.aisle);

  /// Whether this element represents a selectable passenger berth or seat.
  bool get isBookable =>
      _isBookable ??
      (knownType == LayoutElementType.seat ||
          knownType == LayoutElementType.sleeper);

  static LayoutElementType? _parseKnownType(String raw) {
    return switch (raw.toLowerCase()) {
      'seat' => LayoutElementType.seat,
      'sleeper' => LayoutElementType.sleeper,
      'aisle' => LayoutElementType.aisle,
      'door' => LayoutElementType.door,
      'driver' => LayoutElementType.driver,
      'stairs' => LayoutElementType.stairs,
      'empty' => LayoutElementType.empty,
      'toilet' => LayoutElementType.toilet,
      _ => null,
    };
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    elementTypeKey,
    knownType,
    isBookable,
    seatCode,
    seatCategory,
    row,
    column,
    rowSpan,
    colSpan,
    x,
    y,
    width,
    height,
    rotationDeg,
    localizedLabels,
    accessibilityTags,
    hints,
  ];
}

/// Single deck inside a [BusLayout], supporting discrete grid, freeform
/// positional, or hybrid configuration.
class DeckLayout extends Equatable {
  const DeckLayout({
    required this.id,
    this.labelKey = 'main_deck',
    this.localizedLabels = const <String, String>{},
    required this.deckOrder,
    LayoutRendererKind? rendererKind,
    DeckRenderMode? renderMode,
    GridDeckConfig? gridConfig,
    LayoutCanvasSize? canvasSize,
    int? rows,
    int? columns,
    double? canvasWidth,
    double? canvasHeight,
    required this.elements,
  }) : assert(
         rendererKind != null || renderMode != null,
         'Either rendererKind or renderMode must be provided.',
       ),
       _rendererKind = rendererKind,
       _renderMode = renderMode,
       _gridConfig = gridConfig,
       _canvasSize = canvasSize,
       _rows = rows,
       _columns = columns,
       _canvasWidth = canvasWidth,
       _canvasHeight = canvasHeight;

  final String id;
  final String labelKey;
  final Map<String, String> localizedLabels;
  final int deckOrder;
  final LayoutRendererKind? _rendererKind;
  final DeckRenderMode? _renderMode;
  final GridDeckConfig? _gridConfig;
  final LayoutCanvasSize? _canvasSize;
  final int? _rows;
  final int? _columns;
  final double? _canvasWidth;
  final double? _canvasHeight;
  final List<LayoutElement> elements;

  /// Deck-level rendering mode (`grid`, `position`, or `hybrid`).
  DeckRenderMode get renderMode {
    if (_renderMode != null) {
      return _renderMode;
    }
    return _rendererKind == LayoutRendererKind.grid
        ? DeckRenderMode.grid
        : DeckRenderMode.position;
  }

  /// Backward-compatible renderer strategy projection for existing deck
  /// renderers and validator checks.
  LayoutRendererKind get rendererKind {
    if (_rendererKind != null) {
      return _rendererKind;
    }
    return _renderMode == DeckRenderMode.grid
        ? LayoutRendererKind.grid
        : LayoutRendererKind.position;
  }

  GridDeckConfig? get gridConfig {
    if (_gridConfig != null) {
      return _gridConfig;
    }
    if (_rows != null && _columns != null) {
      return GridDeckConfig(rows: _rows, columns: _columns);
    }
    return null;
  }

  LayoutCanvasSize? get canvasSize {
    if (_canvasSize != null) {
      return _canvasSize;
    }
    if (_canvasWidth != null && _canvasHeight != null) {
      return LayoutCanvasSize(width: _canvasWidth, height: _canvasHeight);
    }
    return null;
  }

  int? get rows => _gridConfig?.rows ?? _rows;

  int? get columns => _gridConfig?.columns ?? _columns;

  double? get canvasWidth => _canvasSize?.width ?? _canvasWidth;

  double? get canvasHeight => _canvasSize?.height ?? _canvasHeight;

  @override
  List<Object?> get props => <Object?>[
    id,
    labelKey,
    localizedLabels,
    deckOrder,
    rendererKind,
    renderMode,
    gridConfig,
    rows,
    columns,
    canvasSize,
    canvasWidth,
    canvasHeight,
    elements,
  ];
}

/// Versioned physical structural definition for a coach layout.
class BusLayout extends Equatable {
  const BusLayout({
    required this.id,
    this.schemaVersion = 1,
    this.revision = 1,
    this.version = '1.0.0',
    required this.rendererKind,
    this.coachTypeKey = '',
    this.operatorId,
    this.localizedNames = const <String, String>{},
    required this.decks,
    this.metadata = const <String, Object?>{},
  });

  final String id;
  final int schemaVersion;
  final int revision;
  final String version;
  final LayoutRendererKind rendererKind;
  final String coachTypeKey;
  final String? operatorId;
  final Map<String, String> localizedNames;
  final List<DeckLayout> decks;
  final Map<String, Object?> metadata;

  Iterable<LayoutElement> get allElements =>
      decks.expand((DeckLayout d) => d.elements);

  Iterable<LayoutElement> get bookableElements =>
      allElements.where((LayoutElement e) => e.isBookable);

  @override
  List<Object?> get props => <Object?>[
    id,
    schemaVersion,
    revision,
    version,
    rendererKind,
    coachTypeKey,
    operatorId,
    localizedNames,
    decks,
    metadata,
  ];
}
