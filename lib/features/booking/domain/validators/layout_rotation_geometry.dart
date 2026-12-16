import 'dart:math' as math;

/// Axis-aligned bounding rectangle enclosing a rotated rectangular element in
/// deck canvas coordinates.
class RotatedRectBounds {
  const RotatedRectBounds({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  double get width => maxX - minX;

  double get height => maxY - minY;
}

/// Pure geometry utility for position-based rectangular elements rotated
/// clockwise around their bounding-box center `(x + w/2, y + h/2)` in
/// top-left canvas coordinates (`+x` right, `+y` down).
abstract final class LayoutRotationGeometry {
  static const double epsilon = 1e-6;

  /// Computes the tight axis-aligned bounding box of `(x, y, width, height)`
  /// rotated clockwise by [rotationDeg] degrees around its center.
  static RotatedRectBounds computeRotatedBounds({
    required double x,
    required double y,
    required double width,
    required double height,
    required double rotationDeg,
  }) {
    final cx = x + (width / 2.0);
    final cy = y + (height / 2.0);
    final rad = rotationDeg * math.pi / 180.0;
    final absCos = math.cos(rad).abs();
    final absSin = math.sin(rad).abs();

    final halfExtX = (width / 2.0) * absCos + (height / 2.0) * absSin;
    final halfExtY = (width / 2.0) * absSin + (height / 2.0) * absCos;

    return RotatedRectBounds(
      minX: cx - halfExtX,
      minY: cy - halfExtY,
      maxX: cx + halfExtX,
      maxY: cy + halfExtY,
    );
  }

  /// Returns `true` if two oriented rectangles `(x, y, width, height, rotationDeg)`
  /// overlap beyond edge-touching [eps] tolerance, using 2D Separating Axis
  /// Theorem (SAT) across the 4 local box axes.
  static bool overlapsRotatedRects({
    required double ax,
    required double ay,
    required double aw,
    required double ah,
    required double aRotationDeg,
    required double bx,
    required double by,
    required double bw,
    required double bh,
    required double bRotationDeg,
    double eps = epsilon,
  }) {
    final aBounds = computeRotatedBounds(
      x: ax,
      y: ay,
      width: aw,
      height: ah,
      rotationDeg: aRotationDeg,
    );
    final bBounds = computeRotatedBounds(
      x: bx,
      y: by,
      width: bw,
      height: bh,
      rotationDeg: bRotationDeg,
    );

    if (aBounds.minX >= bBounds.maxX - eps ||
        aBounds.maxX <= bBounds.minX + eps ||
        aBounds.minY >= bBounds.maxY - eps ||
        aBounds.maxY <= bBounds.minY + eps) {
      return false;
    }

    final acx = ax + (aw / 2.0);
    final acy = ay + (ah / 2.0);
    final bcx = bx + (bw / 2.0);
    final bcy = by + (bh / 2.0);
    final dx = bcx - acx;
    final dy = bcy - acy;

    final aRad = aRotationDeg * math.pi / 180.0;
    final aCos = math.cos(aRad);
    final aSin = math.sin(aRad);
    final bRad = bRotationDeg * math.pi / 180.0;
    final bCos = math.cos(bRad);
    final bSin = math.sin(bRad);

    // Local orthonormal axes of A: uA = (aCos, aSin), vA = (-aSin, aCos)
    // Local orthonormal axes of B: uB = (bCos, bSin), vB = (-bSin, bCos)
    final axes = <(double nx, double ny)>[
      (aCos, aSin),
      (-aSin, aCos),
      (bCos, bSin),
      (-bSin, bCos),
    ];

    final aHalfW = aw / 2.0;
    final aHalfH = ah / 2.0;
    final bHalfW = bw / 2.0;
    final bHalfH = bh / 2.0;

    for (final (nx, ny) in axes) {
      final centerDist = (dx * nx + dy * ny).abs();
      final aRadius =
          aHalfW * (aCos * nx + aSin * ny).abs() +
          aHalfH * (-aSin * nx + aCos * ny).abs();
      final bRadius =
          bHalfW * (bCos * nx + bSin * ny).abs() +
          bHalfH * (-bSin * nx + bCos * ny).abs();
      if (centerDist >= (aRadius + bRadius) - eps) {
        return false;
      }
    }

    return true;
  }
}
