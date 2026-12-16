import 'package:flutter/material.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';
import 'package:jatra_nova/features/booking/domain/validators/hybrid_deck_geometry.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/deck_responsive_sizing.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/grid_deck_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/position_deck_renderer.dart';

/// Composite deck renderer implementing `DeckRenderMode.hybrid` as:
/// **Grid Base + Freeform Decorative Overlay** inside a single unified
/// `canvasSize`-anchored coordinate space.
///
/// - Logical grid geometry is computed deterministically via [HybridDeckGeometry.compute]
///   (identical to [BusLayoutValidator]).
/// - Both Grid Base and Freeform Decorative Overlay scale uniformly by
///   `scale = renderWidth / canvasWidth`, preserving exact relative positions
///   and collision invariants across all viewport widths.
class HybridDeckRenderer extends DeckLayoutRenderer {
  const HybridDeckRenderer({this.elementRegistry});

  final LayoutElementRendererRegistry? elementRegistry;

  @override
  Widget buildDeck(
    BuildContext context,
    DeckLayout deck,
    BusLayoutRenderRequest request,
  ) {
    final HybridDeckLogicalGeometry? geometry = HybridDeckGeometry.compute(
      deck,
    ).fold((_) => null, (HybridDeckLogicalGeometry g) => g);
    if (geometry == null) {
      return const SizedBox.shrink();
    }

    final gridElements = <LayoutElement>[];
    final freeformDecorElements = <LayoutElement>[];
    for (final element in deck.elements) {
      BusLayoutValidator.classifyHybridElement(element).fold((_) {}, (
        HybridElementPlacement placement,
      ) {
        switch (placement) {
          case HybridElementPlacement.grid:
            gridElements.add(element);
          case HybridElementPlacement.freeformDecor:
            // Defense in depth: overlay never renders bookable seats.
            if (!element.isBookable) {
              freeformDecorElements.add(element);
            }
        }
      });
    }

    final minRenderWidth = DeckResponsiveSizing.computeMinRenderWidthForBoxes(
      canvasWidth: geometry.canvasWidth,
      bookableBoxes: gridElements
          .where(
            (LayoutElement e) =>
                e.isBookable &&
                e.row != null &&
                e.column != null &&
                e.row! >= 0 &&
                e.column! >= 0 &&
                e.row! + e.rowSpan <= geometry.rows &&
                e.column! + e.colSpan <= geometry.columns,
          )
          .map((LayoutElement e) {
            final rect = geometry.rectForElement(e);
            return (width: rect.width, height: rect.height);
          }),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : geometry.canvasWidth;
        final renderWidth = DeckResponsiveSizing.resolveRenderWidth(
          availableWidth: maxW,
          canvasWidth: geometry.canvasWidth,
          minRenderWidth: minRenderWidth,
        );
        final scale = renderWidth / geometry.canvasWidth;
        final renderHeight = geometry.canvasHeight * scale;
        final scaledGridHeight = geometry.gridLogicalHeight * scale;
        final scaledGridWidth = geometry.gridLogicalWidth * scale;

        final scaledGridGeometry = GridDeckLayoutGeometry(
          rows: geometry.rows,
          cols: geometry.columns,
          rowGap: geometry.rowGap * scale,
          colGap: geometry.columnGap * scale,
          unitWidth: geometry.logicalUnitWidth * scale,
          unitRowHeight: geometry.logicalRowHeight * scale,
          colWidths: geometry.columnWidths
              .map((double w) => w * scale)
              .toList(growable: false),
          colLefts: geometry.columnLefts
              .map((double x) => x * scale)
              .toList(growable: false),
          gridWidth: scaledGridWidth,
          gridHeight: scaledGridHeight,
        );

        final gridBase = GridDeckRenderer.buildGridStack(
          context,
          deck: deck,
          elements: gridElements,
          geometry: scaledGridGeometry,
          request: request,
          elementRegistry: elementRegistry,
        );

        final overlayLayer = PositionDeckRenderer.buildPositionStack(
          context,
          elements: freeformDecorElements,
          canvasWidth: geometry.canvasWidth,
          canvasHeight: geometry.canvasHeight,
          scale: scale,
          request: request,
          elementRegistry: elementRegistry,
        );

        return DeckResponsiveSizing.wrapScrollAndCenter(
          availableWidth: maxW,
          contentWidth: renderWidth,
          child: SizedBox(
            width: renderWidth,
            height: renderHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  left: 0,
                  top: 0,
                  width: scaledGridWidth,
                  height: scaledGridHeight,
                  child: gridBase,
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  width: renderWidth,
                  height: renderHeight,
                  child: overlayLayer,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
