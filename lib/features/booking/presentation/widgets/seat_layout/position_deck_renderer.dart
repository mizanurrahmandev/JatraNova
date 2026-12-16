import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/validators/layout_rotation_geometry.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/deck_responsive_sizing.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';

/// Normalized coordinate renderer for sleeper, special, and irregular coach
/// arrangements using `(x, y, width, height, rotationDeg)`.
class PositionDeckRenderer extends DeckLayoutRenderer {
  const PositionDeckRenderer({this.elementRegistry});

  final LayoutElementRendererRegistry? elementRegistry;

  /// Renders freeform-positioned [elements] inside a bounded non-scrolling
  /// `Stack` at uniform [scale] over `(canvasWidth, canvasHeight)`.
  ///
  /// Shared by [PositionDeckRenderer] and `HybridDeckRenderer` (overlay layer).
  static Widget buildPositionStack(
    BuildContext context, {
    required List<LayoutElement> elements,
    required double canvasWidth,
    required double canvasHeight,
    required double scale,
    required BusLayoutRenderRequest request,
    LayoutElementRendererRegistry? elementRegistry,
  }) {
    final registry =
        request.elementRegistry ??
        elementRegistry ??
        LayoutElementRendererRegistry.standard();

    final renderableElements =
        elements
            .where(
              (LayoutElement element) =>
                  _hasValidBox(element) &&
                  (element.isBookable ||
                      element.knownType != LayoutElementType.empty),
            )
            .toList(growable: false)
          ..sort((LayoutElement a, LayoutElement b) {
            final yCmp = a.y!.compareTo(b.y!);
            if (yCmp != 0) return yCmp;
            final xCmp = a.x!.compareTo(b.x!);
            if (xCmp != 0) return xCmp;
            return a.id.compareTo(b.id);
          });

    return SizedBox(
      width: canvasWidth * scale,
      height: canvasHeight * scale,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          for (final element in renderableElements)
            _buildPositionedElement(
              context,
              element: element,
              scale: scale,
              registry: registry,
              request: request,
            ),
        ],
      ),
    );
  }

  @override
  Widget buildDeck(
    BuildContext context,
    DeckLayout deck,
    BusLayoutRenderRequest request,
  ) {
    final canvasW = deck.canvasWidth ?? 0;
    final canvasH = deck.canvasHeight ?? 0;
    if (!canvasW.isFinite ||
        !canvasH.isFinite ||
        canvasW <= 0 ||
        canvasH <= 0) {
      return const SizedBox.shrink();
    }

    final minRenderWidth = DeckResponsiveSizing.computeMinRenderWidthForBoxes(
      canvasWidth: canvasW,
      bookableBoxes: deck.elements
          .where((LayoutElement e) => e.isBookable && _hasValidBox(e))
          .map((LayoutElement e) => (width: e.width!, height: e.height!)),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : canvasW;
        final renderWidth = DeckResponsiveSizing.resolveRenderWidth(
          availableWidth: maxW,
          canvasWidth: canvasW,
          minRenderWidth: minRenderWidth,
        );
        final scale = renderWidth / canvasW;

        return DeckResponsiveSizing.wrapScrollAndCenter(
          availableWidth: maxW,
          contentWidth: renderWidth,
          child: buildPositionStack(
            context,
            elements: deck.elements,
            canvasWidth: canvasW,
            canvasHeight: canvasH,
            scale: scale,
            request: request,
            elementRegistry: elementRegistry,
          ),
        );
      },
    );
  }

  static Widget _buildPositionedElement(
    BuildContext context, {
    required LayoutElement element,
    required double scale,
    required LayoutElementRendererRegistry registry,
    required BusLayoutRenderRequest request,
  }) {
    final unrotatedW = element.width! * scale;
    final unrotatedH = element.height! * scale;
    final child = registry.buildElement(
      context,
      element: element,
      request: request,
    );

    if (element.rotationDeg == 0.0) {
      return Positioned(
        left: element.x! * scale,
        top: element.y! * scale,
        width: unrotatedW,
        height: unrotatedH,
        child: child,
      );
    }

    // Use the rotated axis-aligned bounding box for Positioned/OverflowBox so
    // Flutter's RenderBox hit-test bounds include all rotated corners/ends,
    // while Transform.rotate rotates once around the element's exact center.
    final bounds = LayoutRotationGeometry.computeRotatedBounds(
      x: element.x!,
      y: element.y!,
      width: element.width!,
      height: element.height!,
      rotationDeg: element.rotationDeg,
    );

    return Positioned(
      left: bounds.minX * scale,
      top: bounds.minY * scale,
      width: bounds.width * scale,
      height: bounds.height * scale,
      child: OverflowBox(
        minWidth: unrotatedW,
        maxWidth: unrotatedW,
        minHeight: unrotatedH,
        maxHeight: unrotatedH,
        child: Transform.rotate(
          angle: element.rotationDeg * math.pi / 180.0,
          child: child,
        ),
      ),
    );
  }

  static bool _hasValidBox(LayoutElement e) =>
      e.x != null &&
      e.y != null &&
      e.width != null &&
      e.height != null &&
      e.x!.isFinite &&
      e.y!.isFinite &&
      e.width!.isFinite &&
      e.height!.isFinite &&
      e.rotationDeg.isFinite &&
      e.width! > 0 &&
      e.height! > 0;
}
