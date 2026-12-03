import 'package:equatable/equatable.dart';

/// Strategy selector for rendering a coach or deck layout.
enum LayoutRendererKind { grid, position, multiDeck }

/// Supported physical/structural elements inside a [DeckLayout].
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

/// Single structural or bookable item inside a coach deck.
///
/// Layout definition remains strictly separate from trip-specific seat
/// availability (`TripSeatEntity`); bookable items link via [seatCode].
class LayoutElement extends Equatable {
  const LayoutElement({
    required this.id,
    required this.type,
    this.seatCode,
    this.row,
    this.column,
    this.x,
    this.y,
    this.width,
    this.height,
    this.rotationDeg = 0,
  });

  final String id;
  final LayoutElementType type;
  final String? seatCode;
  final int? row;
  final int? column;
  final double? x;
  final double? y;
  final double? width;
  final double? height;
  final double rotationDeg;

  bool get isBookable =>
      type == LayoutElementType.seat || type == LayoutElementType.sleeper;

  @override
  List<Object?> get props => <Object?>[
    id,
    type,
    seatCode,
    row,
    column,
    x,
    y,
    width,
    height,
    rotationDeg,
  ];
}

/// Single deck inside a [BusLayout], using either a discrete [grid] matrix
/// ([rows] × [columns]) or normalized [position] coordinates ([canvasWidth] ×
/// [canvasHeight]).
class DeckLayout extends Equatable {
  const DeckLayout({
    required this.id,
    required this.labelKey,
    required this.deckOrder,
    required this.rendererKind,
    this.rows,
    this.columns,
    this.canvasWidth,
    this.canvasHeight,
    required this.elements,
  });

  final String id;
  final String labelKey;
  final int deckOrder;
  final LayoutRendererKind rendererKind;
  final int? rows;
  final int? columns;
  final double? canvasWidth;
  final double? canvasHeight;
  final List<LayoutElement> elements;

  @override
  List<Object?> get props => <Object?>[
    id,
    labelKey,
    deckOrder,
    rendererKind,
    rows,
    columns,
    canvasWidth,
    canvasHeight,
    elements,
  ];
}

/// Versioned structural definition for a demo coach layout.
class BusLayout extends Equatable {
  const BusLayout({
    required this.id,
    required this.version,
    required this.rendererKind,
    required this.coachTypeKey,
    required this.decks,
  });

  final String id;
  final String version;
  final LayoutRendererKind rendererKind;
  final String coachTypeKey;
  final List<DeckLayout> decks;

  Iterable<LayoutElement> get allElements =>
      decks.expand((DeckLayout d) => d.elements);

  Iterable<LayoutElement> get bookableElements =>
      allElements.where((LayoutElement e) => e.isBookable);

  @override
  List<Object?> get props => <Object?>[
    id,
    version,
    rendererKind,
    coachTypeKey,
    decks,
  ];
}
