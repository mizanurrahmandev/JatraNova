import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Shared responsive scaling and centering rules for dynamic coach decks.
///
/// Anchors both [PositionDeckRenderer] and [HybridDeckRenderer] to consistent
/// bounds:
/// - Target minimum bookable seat/berth interactive side: `48.0` logical px
///   (up to [maxBookableScaleFactor] enlargement so malformed tiny boxes do not
///   cause unbounded layout blow-up).
/// - Approved tablet/large-display maximum content width: `480.0` logical px
///   when minimum usable seat geometry fits within it; otherwise honors the
///   required minimum usable width via horizontal scrolling.
/// - Centers deck content horizontally whenever rendered width is narrower
///   than the available viewport.
abstract final class DeckResponsiveSizing {
  static const double maxDeckContentWidth = 480.0;
  static const double minDeckFallbackWidth = 260.0;
  static const double minBookableSeatDimension = 48.0;
  static const double maxBookableScaleFactor = 2.5;

  /// Computes the minimum canvas render width needed for bookable rectangles
  /// in canonical canvas coordinates to reach [minBookableSeatDimension] on
  /// screen where achievable without exceeding [maxBookableScaleFactor].
  static double computeMinRenderWidthForBoxes({
    required double canvasWidth,
    required Iterable<({double width, double height})> bookableBoxes,
  }) {
    if (!canvasWidth.isFinite || canvasWidth <= 0) {
      return minDeckFallbackWidth;
    }

    var requiredScale = 0.0;
    for (final box in bookableBoxes) {
      final minSide = math.min(box.width, box.height);
      if (!minSide.isFinite || minSide <= 0) {
        continue;
      }
      final candidateScale = minBookableSeatDimension / minSide;
      if (candidateScale > requiredScale) {
        requiredScale = candidateScale;
      }
    }

    final boundedScale = math.min(requiredScale, maxBookableScaleFactor);
    final usableWidth = boundedScale > 0
        ? canvasWidth * boundedScale
        : minDeckFallbackWidth;
    return math.max(minDeckFallbackWidth, usableWidth);
  }

  /// Resolves rendered canvas width clamped to `[minRenderWidth, maxWidth]`,
  /// capping wide screens at `max(480.0, minRenderWidth)` so narrow seats never
  /// shrink below usable dimensions while tablets avoid unnecessary blow-up.
  static double resolveRenderWidth({
    required double availableWidth,
    required double canvasWidth,
    required double minRenderWidth,
  }) {
    final maxW = availableWidth.isFinite ? availableWidth : canvasWidth;
    final effectiveMaxWidth = math.max(maxDeckContentWidth, minRenderWidth);
    return maxW.clamp(minRenderWidth, effectiveMaxWidth);
  }

  /// Wraps a deck [child] of exact width [contentWidth] in a horizontal scroll
  /// container that centers [child] whenever [contentWidth] fits inside
  /// [availableWidth].
  static Widget wrapScrollAndCenter({
    required double availableWidth,
    required double contentWidth,
    required Widget child,
  }) {
    final resolvedMaxW = availableWidth.isFinite
        ? availableWidth
        : contentWidth;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: math.max(contentWidth, resolvedMaxW),
        child: Align(alignment: Alignment.topCenter, child: child),
      ),
    );
  }
}
