import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/validators/layout_rotation_geometry.dart';

/// Immutable axis-aligned logical rectangle in deck canvas coordinates.
class LogicalRect extends Equatable {
  const LogicalRect({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final double x;
  final double y;
  final double width;
  final double height;

  double get left => x;
  double get top => y;
  double get right => x + width;
  double get bottom => y + height;

  @override
  List<Object?> get props => <Object?>[x, y, width, height];
}

/// Deterministic, viewport-independent grid geometry anchored inside a
/// `DeckRenderMode.hybrid` deck's canonical [DeckLayout.canvasSize].
///
/// Consumed by both [BusLayoutValidator] and `HybridDeckRenderer` so domain
/// validation and UI rendering share a single source of truth.
class HybridDeckLogicalGeometry extends Equatable {
  const HybridDeckLogicalGeometry({
    required this.rows,
    required this.columns,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.rowGap,
    required this.columnGap,
    required this.logicalUnitWidth,
    required this.logicalRowHeight,
    required this.normalizedColumnWeights,
    required this.columnWidths,
    required this.columnLefts,
    required this.gridLogicalWidth,
    required this.gridLogicalHeight,
  });

  final int rows;
  final int columns;
  final double canvasWidth;
  final double canvasHeight;
  final double rowGap;
  final double columnGap;
  final double logicalUnitWidth;
  final double logicalRowHeight;
  final List<double> normalizedColumnWeights;
  final List<double> columnWidths;
  final List<double> columnLefts;
  final double gridLogicalWidth;
  final double gridLogicalHeight;

  /// Computes the logical rectangle in canonical canvas units occupied by
  /// [element] across `(row, column, rowSpan, colSpan)`, including internal
  /// column/row gaps and column weights.
  LogicalRect rectForElement(LayoutElement element) {
    final r = element.row!;
    final c = element.column!;
    final rSpan = element.rowSpan;
    final cSpan = element.colSpan;

    final left = columnLefts[c];
    final top = r * (logicalRowHeight + rowGap);
    final right = columnLefts[c + cSpan - 1] + columnWidths[c + cSpan - 1];
    final width = right - left;
    final height = (logicalRowHeight * rSpan) + (rowGap * (rSpan - 1));

    return LogicalRect(x: left, y: top, width: width, height: height);
  }

  @override
  List<Object?> get props => <Object?>[
    rows,
    columns,
    canvasWidth,
    canvasHeight,
    rowGap,
    columnGap,
    logicalUnitWidth,
    logicalRowHeight,
    normalizedColumnWeights,
    columnWidths,
    columnLefts,
    gridLogicalWidth,
    gridLogicalHeight,
  ];
}

/// Pure-Dart calculator deriving unified `canvasSize`-anchored grid geometry
/// for `DeckRenderMode.hybrid` decks.
abstract final class HybridDeckGeometry {
  static Either<Failure, HybridDeckLogicalGeometry> compute(DeckLayout deck) {
    final canvasW = deck.canvasWidth;
    final canvasH = deck.canvasHeight;
    if (canvasW == null ||
        canvasH == null ||
        !canvasW.isFinite ||
        !canvasH.isFinite ||
        canvasW <= 0 ||
        canvasH <= 0) {
      return const Left<Failure, HybridDeckLogicalGeometry>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_canvas_dimensions',
        ),
      );
    }

    final rows = deck.rows;
    final cols = deck.columns;
    if (rows == null || rows <= 0 || cols == null || cols <= 0) {
      return const Left<Failure, HybridDeckLogicalGeometry>(
        Failure(type: FailureType.validation, code: 'invalid_grid_dimensions'),
      );
    }

    final config = deck.gridConfig;
    final rawWeights = config?.columnWeights ?? const <double>[];
    if (rawWeights.isNotEmpty) {
      if (rawWeights.length != cols) {
        return Left<Failure, HybridDeckLogicalGeometry>(
          Failure(
            type: FailureType.validation,
            code: 'invalid_grid_column_weights',
            debugMessage:
                'Deck "${deck.id}" columnWeights length (${rawWeights.length}) must equal columns ($cols).',
          ),
        );
      }
      for (final w in rawWeights) {
        if (!w.isFinite || w <= 0) {
          return Left<Failure, HybridDeckLogicalGeometry>(
            Failure(
              type: FailureType.validation,
              code: 'invalid_grid_column_weights',
              debugMessage:
                  'Deck "${deck.id}" columnWeights must contain only finite positive values.',
            ),
          );
        }
      }
    }

    final rowGap = config?.rowGap ?? 10.0;
    final colGap = config?.columnGap ?? 8.0;
    if (!rowGap.isFinite || rowGap < 0 || !colGap.isFinite || colGap < 0) {
      return Left<Failure, HybridDeckLogicalGeometry>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_grid_gaps',
          debugMessage:
              'Deck "${deck.id}" rowGap and columnGap must be finite and non-negative.',
        ),
      );
    }

    final cellAspectRatio = config?.cellAspectRatio;
    if (cellAspectRatio != null &&
        (!cellAspectRatio.isFinite || cellAspectRatio <= 0)) {
      return Left<Failure, HybridDeckLogicalGeometry>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_cell_aspect_ratio',
          debugMessage:
              'Deck "${deck.id}" cellAspectRatio must be finite and positive.',
        ),
      );
    }

    final effectiveWeights = rawWeights.isEmpty
        ? List<double>.filled(cols, 1.0, growable: false)
        : rawWeights;
    var maxWeight = 0.0;
    for (final w in effectiveWeights) {
      if (w > maxWeight) {
        maxWeight = w;
      }
    }
    final normWeights = <double>[
      for (final w in effectiveWeights) w / maxWeight,
    ];
    final sumNormWeights = normWeights.fold<double>(
      0.0,
      (double sum, double w) => sum + w,
    );

    final totalColGaps = colGap * (cols - 1);
    final availableTrackWidth = canvasW - totalColGaps;
    if (!availableTrackWidth.isFinite || availableTrackWidth <= 0) {
      return Left<Failure, HybridDeckLogicalGeometry>(
        Failure(
          type: FailureType.validation,
          code: 'grid_exceeds_canvas_bounds',
          debugMessage:
              'Deck "${deck.id}" column gaps ($totalColGaps) leave no track width inside canvasWidth ($canvasW).',
        ),
      );
    }

    final logicalUnitWidth = availableTrackWidth / sumNormWeights;
    final logicalRowHeight = cellAspectRatio != null
        ? logicalUnitWidth / cellAspectRatio
        : logicalUnitWidth * 1.02;

    if (!logicalUnitWidth.isFinite ||
        logicalUnitWidth <= 0 ||
        !logicalRowHeight.isFinite ||
        logicalRowHeight <= 0) {
      return Left<Failure, HybridDeckLogicalGeometry>(
        Failure(
          type: FailureType.validation,
          code: 'invalid_grid_dimensions',
          debugMessage:
              'Deck "${deck.id}" computed non-finite or non-positive logical cell size.',
        ),
      );
    }

    final colWidths = <double>[
      for (final nw in normWeights) logicalUnitWidth * nw,
    ];
    final colLefts = <double>[];
    var cursorX = 0.0;
    for (var c = 0; c < cols; c++) {
      colLefts.add(cursorX);
      cursorX += colWidths[c] + (c < cols - 1 ? colGap : 0.0);
    }
    final gridLogicalWidth = cursorX;
    final gridLogicalHeight = rows * logicalRowHeight + rowGap * (rows - 1);

    if (!gridLogicalWidth.isFinite ||
        !gridLogicalHeight.isFinite ||
        gridLogicalWidth > canvasW + LayoutRotationGeometry.epsilon ||
        gridLogicalHeight > canvasH + LayoutRotationGeometry.epsilon) {
      return Left<Failure, HybridDeckLogicalGeometry>(
        Failure(
          type: FailureType.validation,
          code: 'grid_exceeds_canvas_bounds',
          debugMessage:
              'Deck "${deck.id}" logical grid (${gridLogicalWidth}x$gridLogicalHeight) exceeds canvasSize (${canvasW}x$canvasH).',
        ),
      );
    }

    return Right<Failure, HybridDeckLogicalGeometry>(
      HybridDeckLogicalGeometry(
        rows: rows,
        columns: cols,
        canvasWidth: canvasW,
        canvasHeight: canvasH,
        rowGap: rowGap,
        columnGap: colGap,
        logicalUnitWidth: logicalUnitWidth,
        logicalRowHeight: logicalRowHeight,
        normalizedColumnWeights: List<double>.unmodifiable(normWeights),
        columnWidths: List<double>.unmodifiable(colWidths),
        columnLefts: List<double>.unmodifiable(colLefts),
        gridLogicalWidth: gridLogicalWidth,
        gridLogicalHeight: gridLogicalHeight,
      ),
    );
  }
}
