import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';

/// Normalized coordinate renderer for sleeper, special, and irregular coach
/// arrangements using `(x, y, width, height, rotationDeg)`.
class PositionDeckRenderer extends DeckLayoutRenderer {
  const PositionDeckRenderer();

  @override
  Widget buildDeck(
    BuildContext context,
    DeckLayout deck,
    BusLayoutRenderRequest request,
  ) {
    final canvasW = deck.canvasWidth ?? 0;
    final canvasH = deck.canvasHeight ?? 0;
    if (canvasW <= 0 || canvasH <= 0) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : canvasW;
        final renderWidth = math.max(260.0, maxW);
        final scale = renderWidth / canvasW;
        final renderHeight = canvasH * scale;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: renderWidth,
            height: renderHeight,
            child: Stack(
              children: <Widget>[
                for (final element in deck.elements)
                  if (_hasBox(element) &&
                      element.type != LayoutElementType.empty)
                    Positioned(
                      left: element.x! * scale,
                      top: element.y! * scale,
                      width: element.width! * scale,
                      height: element.height! * scale,
                      child: Transform.rotate(
                        angle: element.rotationDeg * math.pi / 180.0,
                        child: _buildElement(
                          element: element,
                          request: request,
                        ),
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _hasBox(LayoutElement e) =>
      e.x != null && e.y != null && e.width != null && e.height != null;

  Widget _buildElement({
    required LayoutElement element,
    required BusLayoutRenderRequest request,
  }) {
    if (!element.isBookable) {
      return LayoutDecorElementWidget(element: element);
    }

    final code = element.seatCode;
    final tripSeat = code != null ? request.seatByCode[code] : null;
    if (tripSeat == null) {
      return const SizedBox.shrink();
    }

    return SeatLayoutTileWidget(
      element: element,
      tripSeat: tripSeat,
      isSelected: request.selectedSeatIds.contains(tripSeat.id),
      isInteractive: request.isInteractive,
      onTap: () => request.onSeatTap(tripSeat),
      compact: true,
    );
  }
}
