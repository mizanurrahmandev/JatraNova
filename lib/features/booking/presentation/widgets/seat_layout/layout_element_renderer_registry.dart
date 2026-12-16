import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

typedef BookableElementWidgetBuilder =
    Widget Function(
      BuildContext context,
      LayoutElement element,
      TripSeatEntity tripSeat,
      BusLayoutRenderRequest request,
    );

typedef DecorElementWidgetBuilder =
    Widget Function(
      BuildContext context,
      LayoutElement element,
      String resolvedLabel,
    );

/// Compile-time extensible registry separating **bookable** seat/berth
/// renderers from non-interactive **decorative** element renderers by canonical
/// `element.elementTypeKey`.
class LayoutElementRendererRegistry {
  const LayoutElementRendererRegistry({
    required Map<String, BookableElementWidgetBuilder> bookableRenderers,
    required Map<String, DecorElementWidgetBuilder> decorRenderers,
  }) : _bookableRenderers = bookableRenderers,
       _decorRenderers = decorRenderers;

  /// Default registry matching all currently supported JatraNova bookable and
  /// decorative layout elements.
  factory LayoutElementRendererRegistry.standard() => _standardInstance;

  static final LayoutElementRendererRegistry _standardInstance =
      LayoutElementRendererRegistry(
        bookableRenderers: <String, BookableElementWidgetBuilder>{
          'seat': _buildStandardSeatOrSleeperTile,
          'sleeper': _buildStandardSeatOrSleeperTile,
        },
        decorRenderers: <String, DecorElementWidgetBuilder>{
          'empty': (_, _, _) => const SizedBox.shrink(),
          'aisle': _buildAisleDecor,
          'driver': (context, element, label) => BuiltInDecorElementWidget(
            element: element,
            icon: Icons.album_outlined,
            label: label,
          ),
          'door': (context, element, label) => BuiltInDecorElementWidget(
            element: element,
            icon: Icons.sensor_door_outlined,
            label: label,
          ),
          'stairs': (context, element, label) => BuiltInDecorElementWidget(
            element: element,
            icon: Icons.stairs_outlined,
            label: label,
          ),
          'toilet': (context, element, label) => BuiltInDecorElementWidget(
            element: element,
            icon: Icons.wc_outlined,
            label: label,
          ),
        },
      );

  final Map<String, BookableElementWidgetBuilder> _bookableRenderers;
  final Map<String, DecorElementWidgetBuilder> _decorRenderers;

  static String _canonicalKey(LayoutElement element) =>
      element.elementTypeKey.trim().toLowerCase();

  bool supportsBookableType(String elementTypeKey) =>
      _bookableRenderers.containsKey(elementTypeKey.trim().toLowerCase());

  bool supportsDecorType(String elementTypeKey) =>
      _decorRenderers.containsKey(elementTypeKey.trim().toLowerCase());

  /// Verifies that every bookable element in [layout] has a registered
  /// bookable renderer (`unsupported_bookable_element` on failure).
  Either<Failure, Unit> validateBookableSupport(BusLayout layout) {
    for (final element in layout.bookableElements) {
      if (!supportsBookableType(element.elementTypeKey)) {
        return Left<Failure, Unit>(
          Failure(
            type: FailureType.validation,
            code: 'unsupported_bookable_element',
            debugMessage:
                'No bookable renderer registered for "${element.elementTypeKey}" (${element.id}).',
          ),
        );
      }
    }
    return const Right<Failure, Unit>(unit);
  }

  /// Dispatches a single [LayoutElement] cleanly using explicit bookable vs
  /// decorative separation.
  ///
  /// - Bookable elements with no registered builder fail closed via
  ///   [UnsupportedBookableElementWidget] (never rendered as available or
  ///   clickable seats, never downgraded to decorative widgets).
  /// - Non-bookable unknown decorative elements never inspect trip inventory and
  ///   render safely via [GenericDecorElementWidget].
  Widget buildElement(
    BuildContext context, {
    required LayoutElement? element,
    required BusLayoutRenderRequest request,
  }) {
    if (element == null) {
      return const SizedBox.shrink();
    }

    final key = _canonicalKey(element);
    if (!element.isBookable && key == 'empty') {
      return const SizedBox.shrink();
    }

    if (element.isBookable) {
      final builder = _bookableRenderers[key];
      if (builder == null) {
        return UnsupportedBookableElementWidget(
          key: Key('seat_layout_unsupported_bookable_${element.id}'),
          element: element,
        );
      }
      final code = element.seatCode;
      final tripSeat = code != null ? request.seatByCode[code] : null;
      if (tripSeat == null) {
        return const SizedBox.shrink();
      }
      return builder(context, element, tripSeat, request);
    }

    return buildDecor(context, element);
  }

  /// Builds a non-interactive decorative widget without reading trip inventory.
  Widget buildDecor(BuildContext context, LayoutElement element) {
    final key = _canonicalKey(element);
    if (key == 'empty') {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final resolvedLabel = BookingL10nMapper.resolveElementLabelForLocale(
      l10n,
      locale,
      element,
    );

    final builder = _decorRenderers[key];
    if (builder != null) {
      return builder(context, element, resolvedLabel);
    }

    return GenericDecorElementWidget(
      key: Key('seat_layout_decor_${element.id}'),
      element: element,
      label: resolvedLabel,
    );
  }

  static Widget _buildStandardSeatOrSleeperTile(
    BuildContext context,
    LayoutElement element,
    TripSeatEntity tripSeat,
    BusLayoutRenderRequest request,
  ) {
    return SeatLayoutTileWidget(
      element: element,
      tripSeat: tripSeat,
      isSelected: request.selectedSeatIds.contains(tripSeat.id),
      isInteractive: request.isInteractive,
      onTap: () => request.onSeatTap(tripSeat),
      compact: true,
    );
  }

  static Widget _buildAisleDecor(
    BuildContext context,
    LayoutElement element,
    String resolvedLabel,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final isHorizontal =
        resolveLayoutVisualOrientation(element) ==
        LayoutVisualOrientation.horizontal;
    return Semantics(
      button: false,
      container: true,
      label: resolvedLabel,
      excludeSemantics: true,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            width: isHorizontal ? 22.h : 4.w,
            height: isHorizontal ? 4.w : 22.h,
            decoration: BoxDecoration(
              color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(99.r),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _buildOrientedDecorContainer(
  BuildContext context, {
  required LayoutElement element,
  required IconData icon,
  required String label,
}) {
  final theme = Theme.of(context);
  final colorScheme = theme.colorScheme;
  final isDark = theme.brightness == Brightness.dark;
  final bgColor = isDark
      ? AppColors.darkSurfaceSecondary
      : AppColors.lightSurfaceSecondary;
  final fgColor = isDark
      ? AppColors.darkTextSecondary
      : AppColors.lightTextSecondary;
  final isVertical =
      resolveLayoutVisualOrientation(element) ==
      LayoutVisualOrientation.vertical;
  final iconWidget = Icon(icon, size: 14.sp, color: fgColor);
  final textWidget = Text(
    label,
    maxLines: 1,
    style: theme.textTheme.labelSmall?.copyWith(
      color: fgColor,
      fontWeight: FontWeight.w600,
    ),
  );

  return Semantics(
    button: false,
    container: true,
    label: label,
    child: Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: isVertical
            ? Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  iconWidget,
                  SizedBox(height: 2.h),
                  textWidget,
                ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  iconWidget,
                  AppSpacing.horizontalXs,
                  textWidget,
                ],
              ),
      ),
    ),
  );
}

/// Non-interactive built-in decorative coach element (`driver`, `door`, `stairs`,
/// `toilet`) styled with theme-aware solid surfaces.
class BuiltInDecorElementWidget extends StatelessWidget {
  const BuiltInDecorElementWidget({
    super.key,
    required this.element,
    required this.icon,
    required this.label,
  });

  final LayoutElement element;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return _buildOrientedDecorContainer(
      context,
      element: element,
      icon: icon,
      label: label,
    );
  }
}

/// Safe, non-interactive fallback widget for unknown decorative elements.
class GenericDecorElementWidget extends StatelessWidget {
  const GenericDecorElementWidget({
    super.key,
    required this.element,
    this.label,
  });

  final LayoutElement element;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final resolvedLabel =
        label ??
        BookingL10nMapper.resolveElementLabelForLocale(
          AppLocalizations.of(context)!,
          Localizations.localeOf(context),
          element,
        );

    return _buildOrientedDecorContainer(
      context,
      element: element,
      icon: Icons.info_outline_rounded,
      label: resolvedLabel,
    );
  }
}

/// Fail-closed non-interactive diagnostic placeholder rendered when a bookable
/// element has no registered renderer in [LayoutElementRendererRegistry].
class UnsupportedBookableElementWidget extends StatelessWidget {
  const UnsupportedBookableElementWidget({super.key, required this.element});

  final LayoutElement element;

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

    return Semantics(
      button: false,
      enabled: false,
      label: 'Unsupported bookable element: ${element.elementTypeKey}',
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: AppColors.error),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.block_rounded, size: 14.sp, color: AppColors.error),
              SizedBox(height: 2.h),
              Text(
                element.seatCode ?? element.elementTypeKey,
                maxLines: 1,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: fgColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
