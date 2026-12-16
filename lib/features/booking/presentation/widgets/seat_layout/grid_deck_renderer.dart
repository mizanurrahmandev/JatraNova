import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';

/// Resolved pixel metrics for a grid-mode [DeckLayout] under a given width.
class GridDeckLayoutGeometry {
  const GridDeckLayoutGeometry({
    required this.rows,
    required this.cols,
    required this.rowGap,
    required this.colGap,
    required this.unitWidth,
    required this.unitRowHeight,
    required this.colWidths,
    required this.colLefts,
    required this.gridWidth,
    required this.gridHeight,
  });

  final int rows;
  final int cols;
  final double rowGap;
  final double colGap;
  final double unitWidth;
  final double unitRowHeight;
  final List<double> colWidths;
  final List<double> colLefts;
  final double gridWidth;
  final double gridHeight;
}

/// Span-, weight-, gap-, and aspect-ratio-aware grid renderer for configurable
/// coach deck layouts (`2+2`, `2+1`, `1+1`, mixed spans, and custom aisles).
class GridDeckRenderer extends DeckLayoutRenderer {
  const GridDeckRenderer({this.elementRegistry});

  final LayoutElementRendererRegistry? elementRegistry;

  /// Computes deterministic track geometry for [deck] constrained to
  /// [availableWidth], returning `null` if grid config is missing or invalid.
  static GridDeckLayoutGeometry? computeGeometry(
    DeckLayout deck, {
    required double availableWidth,
  }) {
    final config = deck.gridConfig;
    final rows = config?.rows ?? deck.rows ?? 0;
    final cols = config?.columns ?? deck.columns ?? 0;
    if (rows <= 0 || cols <= 0) {
      return null;
    }

    final rowGap = config?.rowGap ?? 10.0;
    final colGap = config?.columnGap ?? 8.0;
    if (!rowGap.isFinite || rowGap < 0 || !colGap.isFinite || colGap < 0) {
      return null;
    }

    final cellAspectRatio = config?.cellAspectRatio;
    if (cellAspectRatio != null &&
        (!cellAspectRatio.isFinite || cellAspectRatio <= 0)) {
      return null;
    }

    final rawWeights = config?.columnWeights ?? const <double>[];
    if (rawWeights.isNotEmpty &&
        (rawWeights.length != cols ||
            rawWeights.any((double w) => !w.isFinite || w <= 0))) {
      return null;
    }

    // Normalize weights against the widest track (`maxWeight`) so:
    // - Relative column ratios (`w_i / w_j`) remain exact and scale-invariant.
    // - Missing or equal weights normalize to `1.0` per column.
    // - Every bookable seat's narrowest dimension (accounting for column
    //   weights, spans, internal gaps, and `cellAspectRatio`) is sized toward
    //   at least 48.0 logical px without exceeding practical boost limits.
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

    const double minBookableTarget = 48.0;
    const double baseMaxUnitWidth = 68.0;
    const double maxBoostGridWidth = 480.0;

    final totalColGap = colGap * (cols - 1);
    var requiredUnitWidth = minBookableTarget;
    for (final element in deck.elements) {
      if (!element.isBookable ||
          element.row == null ||
          element.column == null ||
          element.rowSpan <= 0 ||
          element.colSpan <= 0 ||
          element.row! < 0 ||
          element.column! < 0 ||
          element.row! + element.rowSpan > rows ||
          element.column! + element.colSpan > cols) {
        continue;
      }

      var spanNormWeight = 0.0;
      for (
        var c = element.column!;
        c < element.column! + element.colSpan;
        c++
      ) {
        spanNormWeight += normWeights[c];
      }
      final internalColGaps = colGap * (element.colSpan - 1);
      if (spanNormWeight > 0) {
        final reqW = (minBookableTarget - internalColGaps) / spanNormWeight;
        if (reqW > requiredUnitWidth) {
          requiredUnitWidth = reqW;
        }
      }

      if (cellAspectRatio != null) {
        final internalRowGaps = rowGap * (element.rowSpan - 1);
        final reqRowH = (minBookableTarget - internalRowGaps) / element.rowSpan;
        final reqHUnitW = reqRowH * cellAspectRatio;
        if (reqHUnitW > requiredUnitWidth) {
          requiredUnitWidth = reqHUnitW;
        }
      }
    }

    final maxBoostUnitWidth = math.max(
      baseMaxUnitWidth,
      (maxBoostGridWidth - totalColGap) / sumNormWeights,
    );
    final minUnitWidth = math.min(maxBoostUnitWidth, requiredUnitWidth);
    final maxUnitWidth = math.max(baseMaxUnitWidth, minUnitWidth);

    final rawUnitWidth = (availableWidth - totalColGap) / sumNormWeights;
    final unitWidth = math.max(
      minUnitWidth,
      math.min(maxUnitWidth, rawUnitWidth),
    );

    // Schema defines `cellAspectRatio` as `width / height` for a `1x1`
    // reference cell. When omitted, preserve the legacy cell height floor.
    final unitRowHeight = cellAspectRatio != null
        ? unitWidth / cellAspectRatio
        : math.max(50.0, unitWidth * 1.02);

    final colWidths = <double>[for (final nw in normWeights) unitWidth * nw];
    final colLefts = <double>[];
    var cursorX = 0.0;
    for (var c = 0; c < cols; c++) {
      colLefts.add(cursorX);
      cursorX += colWidths[c] + (c < cols - 1 ? colGap : 0.0);
    }
    final gridWidth = cursorX;
    final gridHeight = rows * unitRowHeight + rowGap * (rows - 1);

    return GridDeckLayoutGeometry(
      rows: rows,
      cols: cols,
      rowGap: rowGap,
      colGap: colGap,
      unitWidth: unitWidth,
      unitRowHeight: unitRowHeight,
      colWidths: List<double>.unmodifiable(colWidths),
      colLefts: List<double>.unmodifiable(colLefts),
      gridWidth: gridWidth,
      gridHeight: gridHeight,
    );
  }

  /// Renders [elements] inside a bounded non-scrolling `Stack` matching
  /// [geometry]. Shared by both [GridDeckRenderer] and `HybridDeckRenderer`.
  static Widget buildGridStack(
    BuildContext context, {
    required DeckLayout deck,
    required List<LayoutElement> elements,
    required GridDeckLayoutGeometry geometry,
    required BusLayoutRenderRequest request,
    LayoutElementRendererRegistry? elementRegistry,
  }) {
    final registry =
        request.elementRegistry ??
        elementRegistry ??
        LayoutElementRendererRegistry.standard();

    final placementCandidates =
        elements
            .where(
              (LayoutElement element) =>
                  (element.isBookable ||
                      element.knownType != LayoutElementType.empty) &&
                  element.row != null &&
                  element.column != null &&
                  element.rowSpan > 0 &&
                  element.colSpan > 0 &&
                  element.row! >= 0 &&
                  element.column! >= 0 &&
                  element.row! + element.rowSpan <= geometry.rows &&
                  element.column! + element.colSpan <= geometry.cols,
            )
            .toList(growable: false)
          ..sort((LayoutElement a, LayoutElement b) {
            final rowCmp = a.row!.compareTo(b.row!);
            if (rowCmp != 0) return rowCmp;
            final colCmp = a.column!.compareTo(b.column!);
            if (colCmp != 0) return colCmp;
            return a.id.compareTo(b.id);
          });

    final occupiedCells = <String>{};
    final placedWidgets = <Widget>[];
    for (final element in placementCandidates) {
      final r = element.row!;
      final c = element.column!;
      final rSpan = element.rowSpan;
      final cSpan = element.colSpan;

      var overlaps = false;
      for (var rr = r; rr < r + rSpan; rr++) {
        for (var cc = c; cc < c + cSpan; cc++) {
          if (occupiedCells.contains('$rr:$cc')) {
            overlaps = true;
            break;
          }
        }
        if (overlaps) break;
      }
      if (overlaps) {
        continue;
      }
      for (var rr = r; rr < r + rSpan; rr++) {
        for (var cc = c; cc < c + cSpan; cc++) {
          occupiedCells.add('$rr:$cc');
        }
      }

      final left = geometry.colLefts[c];
      final top = r * (geometry.unitRowHeight + geometry.rowGap);
      final right =
          geometry.colLefts[c + cSpan - 1] + geometry.colWidths[c + cSpan - 1];
      final spanWidth = right - left;
      final spanHeight =
          (geometry.unitRowHeight * rSpan) + (geometry.rowGap * (rSpan - 1));

      placedWidgets.add(
        Positioned(
          left: left,
          top: top,
          width: spanWidth,
          height: spanHeight,
          child: registry.buildElement(
            context,
            element: element,
            request: request,
          ),
        ),
      );
    }

    return SizedBox(
      width: geometry.gridWidth,
      height: geometry.gridHeight,
      child: Stack(children: placedWidgets),
    );
  }

  @override
  Widget buildDeck(
    BuildContext context,
    DeckLayout deck,
    BusLayoutRenderRequest request,
  ) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 320.0;
        final geometry = computeGeometry(deck, availableWidth: availableWidth);
        if (geometry == null) {
          return const SizedBox.shrink();
        }

        final gridStack = buildGridStack(
          context,
          deck: deck,
          elements: deck.elements,
          geometry: geometry,
          request: request,
          elementRegistry: elementRegistry,
        );

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: math.max(geometry.gridWidth, availableWidth),
            child: Align(alignment: Alignment.topCenter, child: gridStack),
          ),
        );
      },
    );
  }
}
