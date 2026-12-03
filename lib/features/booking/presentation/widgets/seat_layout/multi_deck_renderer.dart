import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Composite renderer for double-decker / multi-deck coaches with localized
/// deck navigation delegating each deck to its own grid or position renderer.
class MultiDeckBusLayoutRenderer extends BusLayoutRenderer {
  const MultiDeckBusLayoutRenderer();

  @override
  Widget buildLayout(BuildContext context, BusLayoutRenderRequest request) {
    final decks = request.layout.decks;
    if (decks.isEmpty) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final safeIndex = request.activeDeckIndex.clamp(0, decks.length - 1);
    final activeDeck = decks[safeIndex];
    final deckRenderer = BusLayoutRendererFactory.forDeck(activeDeck);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.sm.w,
          runSpacing: AppSpacing.xs.h,
          children: <Widget>[
            for (var i = 0; i < decks.length; i++)
              ChoiceChip(
                key: Key('seat_layout_deck_tab_${decks[i].id}'),
                label: Text(
                  BookingL10nMapper.resolveDeckLabel(l10n, decks[i].labelKey),
                ),
                selected: i == safeIndex,
                selectedColor: isDark
                    ? AppColors.darkNavSelectedPill
                    : AppColors.languageCardSelectedFill,
                onSelected: (_) => request.onDeckChanged(i),
              ),
          ],
        ),
        AppSpacing.verticalMd,
        Container(
          padding: EdgeInsets.all(AppSpacing.sm.w),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.darkSurfaceSecondary.withValues(alpha: 0.45)
                : AppColors.lightSurfaceSecondary,
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: deckRenderer.buildDeck(context, activeDeck, request),
        ),
      ],
    );
  }
}
