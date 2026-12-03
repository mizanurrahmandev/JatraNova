import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/grid_deck_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/multi_deck_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/position_deck_renderer.dart';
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
  });

  final BusLayout layout;
  final Map<String, TripSeatEntity> seatByCode;
  final Set<String> selectedSeatIds;
  final int activeDeckIndex;
  final ValueChanged<int> onDeckChanged;
  final ValueChanged<TripSeatEntity> onSeatTap;
  final bool isInteractive;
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

/// Factory returning the appropriate [BusLayoutRenderer] or
/// [DeckLayoutRenderer] for a [LayoutRendererKind].
abstract final class BusLayoutRendererFactory {
  static BusLayoutRenderer forLayout(BusLayout layout) {
    return switch (layout.rendererKind) {
      LayoutRendererKind.multiDeck => const MultiDeckBusLayoutRenderer(),
      LayoutRendererKind.grid => const SingleDeckBusLayoutRenderer(
        GridDeckRenderer(),
      ),
      LayoutRendererKind.position => const SingleDeckBusLayoutRenderer(
        PositionDeckRenderer(),
      ),
    };
  }

  static DeckLayoutRenderer forDeck(DeckLayout deck) {
    return switch (deck.rendererKind) {
      LayoutRendererKind.grid => const GridDeckRenderer(),
      LayoutRendererKind.position ||
      LayoutRendererKind.multiDeck => const PositionDeckRenderer(),
    };
  }
}

/// Wrapper delegating a single-deck [BusLayout] to its [DeckLayoutRenderer].
class SingleDeckBusLayoutRenderer extends BusLayoutRenderer {
  const SingleDeckBusLayoutRenderer(this.deckRenderer);

  final DeckLayoutRenderer deckRenderer;

  @override
  Widget buildLayout(BuildContext context, BusLayoutRenderRequest request) {
    if (request.layout.decks.isEmpty) {
      return const SizedBox.shrink();
    }
    return deckRenderer.buildDeck(context, request.layout.decks.first, request);
  }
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

    return Semantics(
      button: true,
      enabled: canSelect,
      selected: isSelected,
      label: '${tripSeat.seatNumber}, $statusLabel',
      child: Material(
        color: style.bg,
        borderRadius: BorderRadius.circular(isSleeper ? 12.r : 10.r),
        child: InkWell(
          key: Key('seat_tile_${tripSeat.id}'),
          onTap: canSelect ? onTap : null,
          borderRadius: BorderRadius.circular(isSleeper ? 12.r : 10.r),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 4.w : 6.w,
              vertical: compact ? 4.h : 6.h,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(isSleeper ? 12.r : 10.r),
              border: Border.all(
                color: style.border,
                width: isSelected ? 2.0 : 1.2,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    isSleeper
                        ? Icons.airline_seat_flat_rounded
                        : Icons.event_seat_rounded,
                    size: isSleeper ? 18.sp : 16.sp,
                    color: style.fg,
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    tripSeat.seatNumber,
                    maxLines: 1,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: style.fg,
                      fontWeight: FontWeight.w700,
                      fontSize: compact ? 11.sp : 12.sp,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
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
        border: AppColors.error.withValues(alpha: 0.5),
        fg: AppColors.error,
      ),
      SeatAvailabilityStatus.blocked => (
        bg: isDark
            ? AppColors.darkSurfaceSecondary
            : AppColors.languageCardUnselectedBorder,
        border: colorScheme.outlineVariant,
        fg: isDark ? AppColors.darkTextMuted : AppColors.homeTextMuted,
      ),
    };
  }
}

/// Non-bookable structural element renderer (`driver`, `door`, `stairs`,
/// `toilet`, `aisle`, `empty`).
class LayoutDecorElementWidget extends StatelessWidget {
  const LayoutDecorElementWidget({super.key, required this.element});

  final LayoutElement element;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    if (element.type == LayoutElementType.empty) {
      return const SizedBox.shrink();
    }

    if (element.type == LayoutElementType.aisle) {
      return Center(
        child: Container(
          width: 4.w,
          height: 22.h,
          decoration: BoxDecoration(
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(99.r),
          ),
        ),
      );
    }

    final ({IconData icon, String label}) spec = switch (element.type) {
      LayoutElementType.driver => (
        icon: Icons.album_outlined,
        label: l10n.layoutDriverLabel,
      ),
      LayoutElementType.door => (
        icon: Icons.sensor_door_outlined,
        label: l10n.layoutDoorLabel,
      ),
      LayoutElementType.stairs => (
        icon: Icons.stairs_outlined,
        label: l10n.layoutStairsLabel,
      ),
      LayoutElementType.toilet => (
        icon: Icons.wc_outlined,
        label: l10n.layoutToiletLabel,
      ),
      LayoutElementType.aisle ||
      LayoutElementType.empty ||
      LayoutElementType.seat ||
      LayoutElementType.sleeper => (
        icon: Icons.space_bar,
        label: l10n.layoutAisleLabel,
      ),
    };

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceSecondary
            : AppColors.lightSurfaceSecondary,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(spec.icon, size: 14.sp, color: colorScheme.onSurfaceVariant),
            AppSpacing.horizontalXs,
            Text(
              spec.label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
