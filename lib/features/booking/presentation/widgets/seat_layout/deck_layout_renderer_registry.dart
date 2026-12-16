import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/grid_deck_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/hybrid_deck_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/position_deck_renderer.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Compile-time extensible registry resolving a [DeckLayoutRenderer] from
/// `deck.renderMode` (`DeckRenderMode`) cleanly without relying on the legacy
/// `deck.rendererKind` compatibility getter.
class DeckLayoutRendererRegistry {
  const DeckLayoutRendererRegistry({
    required Map<DeckRenderMode, DeckLayoutRenderer> renderers,
  }) : _renderers = renderers;

  /// Default registry supporting `DeckRenderMode.grid`,
  /// `DeckRenderMode.position`, and `DeckRenderMode.hybrid`.
  factory DeckLayoutRendererRegistry.standard({
    LayoutElementRendererRegistry? elementRegistry,
  }) {
    if (elementRegistry == null) {
      return _defaultStandard;
    }
    return DeckLayoutRendererRegistry(
      renderers: <DeckRenderMode, DeckLayoutRenderer>{
        DeckRenderMode.grid: GridDeckRenderer(elementRegistry: elementRegistry),
        DeckRenderMode.position: PositionDeckRenderer(
          elementRegistry: elementRegistry,
        ),
        DeckRenderMode.hybrid: HybridDeckRenderer(
          elementRegistry: elementRegistry,
        ),
      },
    );
  }

  static final DeckLayoutRendererRegistry _defaultStandard =
      DeckLayoutRendererRegistry(
        renderers: const <DeckRenderMode, DeckLayoutRenderer>{
          DeckRenderMode.grid: GridDeckRenderer(),
          DeckRenderMode.position: PositionDeckRenderer(),
          DeckRenderMode.hybrid: HybridDeckRenderer(),
        },
      );

  final Map<DeckRenderMode, DeckLayoutRenderer> _renderers;

  bool supportsMode(DeckRenderMode mode) => _renderers.containsKey(mode);

  /// Resolves the renderer registered for [deck.renderMode] or returns an
  /// explicit validation [Failure] (never falling back silently to another
  /// mode).
  Either<Failure, DeckLayoutRenderer> resolveDeckRenderer(DeckLayout deck) {
    final renderer = _renderers[deck.renderMode];
    if (renderer != null) {
      return Right<Failure, DeckLayoutRenderer>(renderer);
    }

    return Left<Failure, DeckLayoutRenderer>(
      Failure(
        type: FailureType.validation,
        code: 'unsupported_deck_render_mode',
        debugMessage:
            'Deck "${deck.id}" requested unregistered renderMode "${deck.renderMode.name}".',
      ),
    );
  }

  /// Renders [deck] using the registered renderer, or renders a fail-closed
  /// [UnsupportedDeckRenderModeWidget] diagnostic card.
  Widget buildDeck(
    BuildContext context,
    DeckLayout deck,
    BusLayoutRenderRequest request,
  ) {
    return resolveDeckRenderer(deck).fold(
      (Failure failure) => UnsupportedDeckRenderModeWidget(
        key: Key('seat_layout_unsupported_deck_${deck.id}'),
        deck: deck,
        failure: failure,
      ),
      (DeckLayoutRenderer renderer) =>
          renderer.buildDeck(context, deck, request),
    );
  }
}

/// Fail-closed diagnostic widget shown when a deck requests an unregistered
/// [DeckRenderMode] (such as `DeckRenderMode.hybrid` prior to Layout-1C.5).
class UnsupportedDeckRenderModeWidget extends StatelessWidget {
  const UnsupportedDeckRenderModeWidget({
    super.key,
    required this.deck,
    required this.failure,
  });

  final DeckLayout deck;
  final Failure failure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark
        ? AppColors.destructiveSurfaceDark
        : AppColors.destructiveSurfaceLight;
    final fgColor = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;

    final l10n = AppLocalizations.of(context);
    final message = l10n?.errorValidation ?? failure.code ?? 'Unsupported';
    return Semantics(
      button: false,
      container: true,
      label: 'Unsupported deck mode ${deck.renderMode.name} (${failure.code})',
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(AppSpacing.md.w),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: AppColors.error),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.error_outline_rounded,
              size: 20.sp,
              color: AppColors.error,
            ),
            AppSpacing.horizontalSm,
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: fgColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
