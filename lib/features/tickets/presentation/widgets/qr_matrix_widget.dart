import 'package:flutter/material.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/tickets/domain/services/qr_matrix_encoder.dart';

/// Paints a deterministic ISO/IEC 18004 QR code matrix inside an explicit
/// 4-module white quiet zone on Light and Dark themes without exposing raw
/// tokens.
class QrMatrixWidget extends StatelessWidget {
  const QrMatrixWidget({
    super.key,
    required this.matrix,
    required this.semanticLabel,
    this.size = 188.0,
  });

  /// ISO/IEC 18004 minimum quiet zone width in modules around all four sides.
  static const int quietZoneModules = 4;

  final QrCodeMatrix matrix;
  final String semanticLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: size, maxHeight: size),
        child: AspectRatio(
          aspectRatio: 1.0,
          child: Container(
            decoration: BoxDecoration(
              // QR codes must always keep a high-contrast white quiet zone even in Dark Mode.
              color: AppColors.white,
              borderRadius: BorderRadius.circular(14.0),
              border: Border.all(color: AppColors.lightCardBorder),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13.0),
              child: CustomPaint(
                key: const Key('e_ticket_qr_custom_paint'),
                painter: _QrMatrixPainter(matrix),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QrMatrixPainter extends CustomPainter {
  const _QrMatrixPainter(this.matrix);

  final QrCodeMatrix matrix;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    if (side <= 0) return;

    final totalModules =
        matrix.dimension + (QrMatrixWidget.quietZoneModules * 2);
    final moduleSize = side / totalModules;
    final dxOffset = (size.width - side) / 2;
    final dyOffset = (size.height - side) / 2;

    final quietZonePaint = Paint()
      ..color = AppColors.white
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(dxOffset, dyOffset, side, side),
      quietZonePaint,
    );

    final modulePaint = Paint()
      ..color = AppColors.lightTextPrimary
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;

    for (var r = 0; r < matrix.dimension; r++) {
      for (var c = 0; c < matrix.dimension; c++) {
        if (!matrix.isDark(r, c)) continue;
        final left =
            dxOffset + (c + QrMatrixWidget.quietZoneModules) * moduleSize;
        final top =
            dyOffset + (r + QrMatrixWidget.quietZoneModules) * moduleSize;
        canvas.drawRect(
          Rect.fromLTWH(left, top, moduleSize + 0.1, moduleSize + 0.1),
          modulePaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrMatrixPainter oldDelegate) =>
      oldDelegate.matrix != matrix;
}
