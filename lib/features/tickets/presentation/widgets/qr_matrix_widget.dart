import 'package:flutter/material.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/tickets/domain/services/qr_matrix_encoder.dart';

/// Paints a deterministic ISO/IEC 18004 QR code matrix inside an explicit
/// white quiet zone on Light and Dark themes without exposing raw tokens.
class QrMatrixWidget extends StatelessWidget {
  const QrMatrixWidget({
    super.key,
    required this.matrix,
    required this.semanticLabel,
    this.size = 188.0,
  });

  final QrCodeMatrix matrix;
  final String semanticLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(12.0),
        decoration: BoxDecoration(
          // QR codes must always keep a high-contrast white quiet zone even in Dark Mode.
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14.0),
          border: Border.all(color: AppColors.lightCardBorder),
        ),
        child: CustomPaint(
          key: const Key('e_ticket_qr_custom_paint'),
          painter: _QrMatrixPainter(matrix),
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
    final moduleSize = side / matrix.dimension;
    final dxOffset = (size.width - side) / 2;
    final dyOffset = (size.height - side) / 2;

    final paint = Paint()
      ..color = AppColors.lightTextPrimary
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;

    for (var r = 0; r < matrix.dimension; r++) {
      for (var c = 0; c < matrix.dimension; c++) {
        if (!matrix.isDark(r, c)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            dxOffset + c * moduleSize,
            dyOffset + r * moduleSize,
            moduleSize + 0.15,
            moduleSize + 0.15,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrMatrixPainter oldDelegate) =>
      oldDelegate.matrix != matrix;
}
