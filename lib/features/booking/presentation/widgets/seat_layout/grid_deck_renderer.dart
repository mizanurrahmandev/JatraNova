import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';

/// Matrix renderer for standard grid coach layouts (e.g. `2+2` and `2+1`).
class GridDeckRenderer extends DeckLayoutRenderer {
  const GridDeckRenderer();

  @override
  Widget buildDeck(
    BuildContext context,
    DeckLayout deck,
    BusLayoutRenderRequest request,
  ) {
    final rows = deck.rows ?? 0;
    final cols = deck.columns ?? 0;
    if (rows <= 0 || cols <= 0) {
      return const SizedBox.shrink();
    }

    final byCell = <String, LayoutElement>{
      for (final element in deck.elements)
        if (element.row != null && element.column != null)
          '${element.row}:${element.column}': element,
    };

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 320.0;
        const gap = 8.0;
        final rawTileWidth = (availableWidth - (gap * (cols - 1))) / cols;
        final tileWidth = math.max(44.0, math.min(68.0, rawTileWidth));
        final tileHeight = math.max(50.0, tileWidth * 1.02);
        final gridWidth = tileWidth * cols + gap * (cols - 1);

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: math.max(gridWidth, availableWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (var r = 0; r < rows; r++) ...<Widget>[
                  if (r > 0) SizedBox(height: 10.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      for (var c = 0; c < cols; c++) ...<Widget>[
                        if (c > 0) const SizedBox(width: gap),
                        SizedBox(
                          width: tileWidth,
                          height: tileHeight,
                          child: _buildCell(
                            element: byCell['$r:$c'],
                            request: request,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCell({
    required LayoutElement? element,
    required BusLayoutRenderRequest request,
  }) {
    if (element == null || element.type == LayoutElementType.empty) {
      return const SizedBox.shrink();
    }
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
