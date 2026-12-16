import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/deck_layout_renderer_registry.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Composite renderer for double-decker / multi-deck coaches with localized
/// deck navigation delegating each ordered deck to [DeckLayoutRendererRegistry].
class MultiDeckBusLayoutRenderer extends BusLayoutRenderer {
  const MultiDeckBusLayoutRenderer({this.deckRegistry});

  final DeckLayoutRendererRegistry? deckRegistry;

  /// Returns an immutable presentation list of [decks] sorted by `deckOrder`
  /// ascending with original list index as deterministic tie-breaker.
  static List<DeckLayout> orderDecks(List<DeckLayout> decks) {
    if (decks.length <= 1) {
      return List<DeckLayout>.unmodifiable(decks);
    }
    final indexed =
        List<({int index, DeckLayout deck})>.generate(
          decks.length,
          (int i) => (index: i, deck: decks[i]),
        )..sort((a, b) {
          final orderCmp = a.deck.deckOrder.compareTo(b.deck.deckOrder);
          return orderCmp != 0 ? orderCmp : a.index.compareTo(b.index);
        });
    return List<DeckLayout>.unmodifiable(indexed.map((e) => e.deck));
  }

  @override
  Widget buildLayout(BuildContext context, BusLayoutRenderRequest request) {
    if (request.layout.decks.isEmpty) {
      return const SizedBox.shrink();
    }

    final decks = orderDecks(request.layout.decks);
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final safeIndex = request.activeDeckIndex.clamp(0, decks.length - 1);
    final activeDeck = decks[safeIndex];
    final effectiveRegistry =
        request.deckRegistry ??
        deckRegistry ??
        DeckLayoutRendererRegistry.standard(
          elementRegistry: request.elementRegistry,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: <Widget>[
            for (var i = 0; i < decks.length; i++)
              ChoiceChip(
                key: Key('seat_layout_deck_tab_${decks[i].id}'),
                label: Text(
                  BookingL10nMapper.resolveDeckLabelForLocale(
                    l10n,
                    locale,
                    decks[i],
                  ),
                ),
                selected: i == safeIndex,
                onSelected: (_) => request.onDeckChanged(i),
              ),
          ],
        ),
        AppSpacing.verticalMd,
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final containerPadding =
                constraints.hasBoundedWidth && constraints.maxWidth < 340
                ? 6.0
                : AppSpacing.sm;
            return Container(
              padding: EdgeInsets.all(containerPadding),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceSecondary.withValues(alpha: 0.45)
                    : AppColors.lightSurfaceSecondary,
                borderRadius: BorderRadius.circular(14.0),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: effectiveRegistry.buildDeck(
                  context,
                  activeDeck,
                  request,
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
