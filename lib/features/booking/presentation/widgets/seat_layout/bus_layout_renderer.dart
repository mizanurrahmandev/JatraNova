import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/deck_layout_renderer_registry.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/multi_deck_renderer.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Immutable render context passed into any [BusLayoutRenderer] strategy.
class BusLayoutRenderRequest {
  const BusLayoutRenderRequest({
    required this.layout,
    required this.seatByCode,
    required this.selectedSeatIds,
    required this.activeDeckIndex,
    required this.onDeckChanged,
    required this.onSeatTap,
    this.isInteractive = true,
    this.deckRegistry,
    this.elementRegistry,
  });

  final BusLayout layout;
  final Map<String, TripSeatEntity> seatByCode;
  final Set<String> selectedSeatIds;
  final int activeDeckIndex;
  final ValueChanged<int> onDeckChanged;
  final ValueChanged<TripSeatEntity> onSeatTap;
  final bool isInteractive;
  final DeckLayoutRendererRegistry? deckRegistry;
  final LayoutElementRendererRegistry? elementRegistry;
}

/// Strategy contract for Hybrid Seat Layout renderers.
abstract class BusLayoutRenderer {
  const BusLayoutRenderer();

  Widget buildLayout(BuildContext context, BusLayoutRenderRequest request);
}

/// Strategy contract for rendering a single [DeckLayout].
abstract class DeckLayoutRenderer {
  const DeckLayoutRenderer();

  Widget buildDeck(
    BuildContext context,
    DeckLayout deck,
    BusLayoutRenderRequest request,
  );
}

/// Factory returning the appropriate [BusLayoutRenderer] for layout-level
/// strategies and resolving deck renderers via [DeckLayoutRendererRegistry].
abstract final class BusLayoutRendererFactory {
  static BusLayoutRenderer forLayout(
    BusLayout layout, {
    DeckLayoutRendererRegistry? deckRegistry,
  }) {
    if (layout.rendererKind == LayoutRendererKind.multiDeck) {
      return MultiDeckBusLayoutRenderer(deckRegistry: deckRegistry);
    }
    return SingleDeckBusLayoutRenderer.fromRegistry(deckRegistry: deckRegistry);
  }

  static DeckLayoutRenderer forDeck(
    DeckLayout deck, {
    DeckLayoutRendererRegistry? deckRegistry,
  }) {
    final effectiveRegistry =
        deckRegistry ?? DeckLayoutRendererRegistry.standard();
    return effectiveRegistry
        .resolveDeckRenderer(deck)
        .fold(
          (Failure failure) => _UnsupportedDeckRenderer(failure),
          (DeckLayoutRenderer renderer) => renderer,
        );
  }
}

class _UnsupportedDeckRenderer extends DeckLayoutRenderer {
  const _UnsupportedDeckRenderer(this.failure);

  final Failure failure;

  @override
  Widget buildDeck(
    BuildContext context,
    DeckLayout deck,
    BusLayoutRenderRequest request,
  ) {
    return UnsupportedDeckRenderModeWidget(
      key: Key('seat_layout_unsupported_deck_${deck.id}'),
      deck: deck,
      failure: failure,
    );
  }
}

/// Wrapper delegating a single-deck [BusLayout] to its [DeckLayoutRenderer] or
/// [DeckLayoutRendererRegistry].
class SingleDeckBusLayoutRenderer extends BusLayoutRenderer {
  const SingleDeckBusLayoutRenderer(DeckLayoutRenderer deckRenderer)
    : _deckRenderer = deckRenderer,
      _deckRegistry = null;

  const SingleDeckBusLayoutRenderer.fromRegistry({
    DeckLayoutRendererRegistry? deckRegistry,
  }) : _deckRenderer = null,
       _deckRegistry = deckRegistry;

  final DeckLayoutRenderer? _deckRenderer;
  final DeckLayoutRendererRegistry? _deckRegistry;

  @override
  Widget buildLayout(BuildContext context, BusLayoutRenderRequest request) {
    if (request.layout.decks.isEmpty) {
      return const SizedBox.shrink();
    }
    final deck = request.layout.decks.first;
    final explicitRenderer = _deckRenderer;
    if (explicitRenderer != null) {
      return explicitRenderer.buildDeck(context, deck, request);
    }
    final effectiveRegistry =
        request.deckRegistry ??
        _deckRegistry ??
        DeckLayoutRendererRegistry.standard(
          elementRegistry: request.elementRegistry,
        );
    return effectiveRegistry.buildDeck(context, deck, request);
  }
}

/// Visual orientation values represented in the layout JSON schema (`hints['orientation']`).
///
/// Unknown or omitted values fall back safely to [LayoutVisualOrientation.standard].
enum LayoutVisualOrientation { standard, forward, vertical, horizontal }

/// Resolves [LayoutVisualOrientation] from [element.hints]['orientation']
/// without altering physical identity, seat code, or geometry rotation.
LayoutVisualOrientation resolveLayoutVisualOrientation(LayoutElement element) {
  final raw = element.hints['orientation'];
  if (raw is! String) {
    return LayoutVisualOrientation.standard;
  }
  return switch (raw.trim().toLowerCase()) {
    'vertical' => LayoutVisualOrientation.vertical,
    'horizontal' => LayoutVisualOrientation.horizontal,
    'forward' => LayoutVisualOrientation.forward,
    _ => LayoutVisualOrientation.standard,
  };
}

/// Shared accessible tile rendering a bookable [LayoutElementType.seat] or
/// [LayoutElementType.sleeper] mapped to a [TripSeatEntity].
class SeatLayoutTileWidget extends StatelessWidget {
  const SeatLayoutTileWidget({
    super.key,
    required this.element,
    required this.tripSeat,
    required this.isSelected,
    required this.onTap,
    this.isInteractive = true,
    this.compact = false,
  });

  final LayoutElement element;
  final TripSeatEntity tripSeat;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isInteractive;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isSleeper = element.type == LayoutElementType.sleeper;
    final canSelect = isInteractive && tripSeat.isSelectable;
    final orientation = resolveLayoutVisualOrientation(element);
    final isHorizontal = orientation == LayoutVisualOrientation.horizontal;

    final ({Color bg, Color border, Color fg}) style = _resolveColors(
      colorScheme: colorScheme,
      isDark: isDark,
      status: tripSeat.status,
      isSelected: isSelected,
    );

    final statusLabel = BookingL10nMapper.resolveSeatStatusLabel(
      l10n,
      tripSeat.status,
      isSelected: isSelected,
    );

    final TextStyle baseLabelStyle =
        (theme.textTheme.labelMedium ?? const TextStyle()).copyWith(
          color: style.fg,
          fontWeight: FontWeight.w700,
          height: 1.15,
        );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final metrics = _SeatTileMetrics.resolve(
          constraints: constraints,
          compact: compact,
          isSleeper: isSleeper,
          isSelected: isSelected,
          isHorizontal: isHorizontal,
        );

        final resolvedText = _resolveReadableTextMetrics(
          context,
          label: tripSeat.seatNumber,
          baseStyle: baseLabelStyle,
          nominalFontSize: metrics.nominalFontSize,
          minFontSize: _SeatTileMetrics.minReadableFontSize,
          maxWidth: metrics.initialTextMaxWidth,
        );

        final double maxAllowedIconHeight = isHorizontal
            ? math.max(10.0, metrics.innerHeight)
            : math.max(
                10.0,
                metrics.innerHeight - resolvedText.height - metrics.spacing,
              );
        final double maxAllowedIconWidth = isHorizontal
            ? math.max(
                10.0,
                metrics.innerWidth -
                    _SeatTileMetrics.minHorizontalLabelReserve -
                    metrics.spacing,
              )
            : math.max(10.0, metrics.innerWidth);
        final double iconSize = math.min(
          metrics.baseIconSize,
          math.min(maxAllowedIconWidth, maxAllowedIconHeight),
        );

        final double finalTextMaxWidth = isHorizontal
            ? math.max(0.0, metrics.innerWidth - iconSize - metrics.spacing)
            : metrics.innerWidth;
        final finalTextMetrics = isHorizontal
            ? _resolveReadableTextMetrics(
                context,
                label: tripSeat.seatNumber,
                baseStyle: baseLabelStyle,
                nominalFontSize: metrics.nominalFontSize,
                minFontSize: _SeatTileMetrics.minReadableFontSize,
                maxWidth: finalTextMaxWidth,
              )
            : resolvedText;

        final Widget iconWidget =
            isSleeper && orientation == LayoutVisualOrientation.vertical
            ? RotatedBox(
                quarterTurns: 3,
                child: Icon(
                  Icons.airline_seat_flat_rounded,
                  size: iconSize,
                  color: style.fg,
                ),
              )
            : Icon(
                isSleeper
                    ? Icons.airline_seat_flat_rounded
                    : Icons.event_seat_rounded,
                size: iconSize,
                color: style.fg,
              );

        final Widget textWidget = Text(
          tripSeat.seatNumber,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: baseLabelStyle.copyWith(fontSize: finalTextMetrics.fontSize),
        );

        final Widget arrangedContent = isHorizontal
            ? Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  iconWidget,
                  SizedBox(width: metrics.spacing),
                  Flexible(child: textWidget),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  iconWidget,
                  SizedBox(height: metrics.spacing),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: finalTextMaxWidth),
                    child: textWidget,
                  ),
                ],
              );

        return Semantics(
          button: true,
          enabled: canSelect,
          selected: isSelected,
          excludeSemantics: true,
          label: '${tripSeat.seatNumber}, $statusLabel',
          child: Tooltip(
            message: tripSeat.seatNumber,
            excludeFromSemantics: true,
            child: Material(
              color: style.bg,
              borderRadius: BorderRadius.circular(metrics.borderRadius),
              child: InkWell(
                key: Key('seat_tile_${tripSeat.id}'),
                onTap: canSelect ? onTap : null,
                borderRadius: BorderRadius.circular(metrics.borderRadius),
                child: Container(
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(
                    horizontal: metrics.horizontalPadding,
                    vertical: metrics.verticalPadding,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(metrics.borderRadius),
                    border: Border.all(
                      color: style.border,
                      width: metrics.borderWidth,
                    ),
                  ),
                  child: arrangedContent,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  ({double fontSize, double height}) _resolveReadableTextMetrics(
    BuildContext context, {
    required String label,
    required TextStyle baseStyle,
    required double nominalFontSize,
    required double minFontSize,
    required double maxWidth,
  }) {
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);

    TextPainter measure(double fontSize) {
      return TextPainter(
        text: TextSpan(
          text: label,
          style: baseStyle.copyWith(fontSize: fontSize),
        ),
        maxLines: 1,
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout();
    }

    final nominalPainter = measure(nominalFontSize);
    if (maxWidth <= 0) {
      final minPainter = measure(minFontSize);
      return (fontSize: minFontSize, height: minPainter.height);
    }
    if (nominalPainter.width <= maxWidth + 0.5) {
      return (fontSize: nominalFontSize, height: nominalPainter.height);
    }

    var candidateSize = (nominalFontSize * (maxWidth / nominalPainter.width))
        .clamp(minFontSize, nominalFontSize);
    var candidatePainter = measure(candidateSize);
    if (candidatePainter.width > maxWidth + 0.5 &&
        candidateSize > minFontSize) {
      candidateSize = math.max(minFontSize, candidateSize - 0.5);
      candidatePainter = measure(candidateSize);
    }
    return (fontSize: candidateSize, height: candidatePainter.height);
  }

  ({Color bg, Color border, Color fg}) _resolveColors({
    required ColorScheme colorScheme,
    required bool isDark,
    required SeatAvailabilityStatus status,
    required bool isSelected,
  }) {
    if (isSelected) {
      return (
        bg: AppColors.primary,
        border: AppColors.accent,
        fg: AppColors.white,
      );
    }

    return switch (status) {
      SeatAvailabilityStatus.available => (
        bg: isDark ? AppColors.darkSurface : AppColors.white,
        border: AppColors.secondary.withValues(alpha: 0.55),
        fg: isDark
            ? AppColors.darkTextPrimary
            : AppColors.onboardingHeadingNavy,
      ),
      SeatAvailabilityStatus.heldBySelf => (
        bg: isDark ? AppColors.darkNavSelectedPill : AppColors.homeIconBgTeal,
        border: AppColors.accent,
        fg: isDark ? AppColors.accent : AppColors.primary,
      ),
      SeatAvailabilityStatus.heldByOther => (
        bg: isDark
            ? AppColors.warningSurfaceDark
            : AppColors.warningSurfaceLight,
        border: AppColors.warning.withValues(alpha: 0.65),
        fg: isDark ? AppColors.warning : AppColors.onboardingHeadingNavy,
      ),
      SeatAvailabilityStatus.booked => (
        bg: isDark
            ? AppColors.destructiveSurfaceDark
            : AppColors.destructiveSurfaceLight,
        border: AppColors.error,
        fg: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
      ),
      SeatAvailabilityStatus.blocked => (
        bg: isDark
            ? AppColors.darkSurfaceSecondary
            : AppColors.languageCardUnselectedBorder,
        border: colorScheme.outlineVariant,
        fg: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
      ),
    };
  }
}

/// Geometry-derived, viewport-independent visual metrics for [SeatLayoutTileWidget].
class _SeatTileMetrics {
  const _SeatTileMetrics({
    required this.horizontalPadding,
    required this.verticalPadding,
    required this.borderWidth,
    required this.borderRadius,
    required this.innerWidth,
    required this.innerHeight,
    required this.spacing,
    required this.nominalFontSize,
    required this.baseIconSize,
    required this.initialTextMaxWidth,
  });

  static const double minReadableFontSize = 9.5;
  static const double minHorizontalLabelReserve = 16.0;

  final double horizontalPadding;
  final double verticalPadding;
  final double borderWidth;
  final double borderRadius;
  final double innerWidth;
  final double innerHeight;
  final double spacing;
  final double nominalFontSize;
  final double baseIconSize;
  final double initialTextMaxWidth;

  factory _SeatTileMetrics.resolve({
    required BoxConstraints constraints,
    required bool compact,
    required bool isSleeper,
    required bool isSelected,
    required bool isHorizontal,
  }) {
    final double width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : 64.0;
    final double height = constraints.hasBoundedHeight
        ? constraints.maxHeight
        : 64.0;
    final double minSide = math.min(width, height);

    final double hPad = compact
        ? (width * 0.08).clamp(3.0, 5.5)
        : (width * 0.09).clamp(4.0, 7.0);
    final double vPad = compact
        ? (height * 0.07).clamp(2.5, 5.5)
        : (height * 0.09).clamp(3.5, 7.0);
    final double borderWidth = isSelected ? 2.0 : 1.2;
    final double borderRadius = isSleeper
        ? (minSide * 0.19).clamp(8.0, 12.0)
        : (minSide * 0.16).clamp(7.0, 10.0);

    final double innerWidth = math.max(
      0.0,
      width - (hPad * 2) - (borderWidth * 2),
    );
    final double innerHeight = math.max(
      0.0,
      height - (vPad * 2) - (borderWidth * 2),
    );
    final double spacing = isHorizontal
        ? (width * 0.05).clamp(2.0, 4.0)
        : (height * 0.03).clamp(1.5, 3.0);
    final double nominalFontSize = compact
        ? (minSide * 0.175).clamp(10.5, 12.0)
        : (minSide * 0.19).clamp(11.0, 13.0);
    final double baseIconSize = isSleeper
        ? (minSide * 0.28).clamp(13.0, 20.0)
        : (minSide * 0.25).clamp(12.0, 18.0);
    final double initialTextMaxWidth = isHorizontal
        ? math.max(0.0, innerWidth - baseIconSize - spacing)
        : innerWidth;

    return _SeatTileMetrics(
      horizontalPadding: hPad,
      verticalPadding: vPad,
      borderWidth: borderWidth,
      borderRadius: borderRadius,
      innerWidth: innerWidth,
      innerHeight: innerHeight,
      spacing: spacing,
      nominalFontSize: nominalFontSize,
      baseIconSize: baseIconSize,
      initialTextMaxWidth: initialTextMaxWidth,
    );
  }
}

/// Non-bookable structural element renderer delegating to
/// [LayoutElementRendererRegistry].
class LayoutDecorElementWidget extends StatelessWidget {
  const LayoutDecorElementWidget({
    super.key,
    required this.element,
    this.elementRegistry,
  });

  final LayoutElement element;
  final LayoutElementRendererRegistry? elementRegistry;

  @override
  Widget build(BuildContext context) {
    final registry =
        elementRegistry ?? LayoutElementRendererRegistry.standard();
    return registry.buildDecor(context, element);
  }
}
