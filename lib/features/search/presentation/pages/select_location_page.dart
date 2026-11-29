import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_location_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_location_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_location_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

enum SelectLocationField { from, to }

/// Arguments passed when opening [SelectLocationPage] from Search Buses.
class SelectLocationArgs {
  const SelectLocationArgs({
    required this.field,
    this.selectedStop,
    this.oppositeStop,
  });

  final SelectLocationField field;
  final StopEntity? selectedStop;
  final StopEntity? oppositeStop;
}

/// Dedicated city selection screen recreated from
/// `references/search/select_location.jpg`.
class SelectLocationPage extends StatelessWidget {
  const SelectLocationPage({required this.args, super.key});

  final SelectLocationArgs args;

  @override
  Widget build(BuildContext context) {
    final languageCode = context.read<LocaleBloc>().state.locale.languageCode;
    return BlocProvider<SelectLocationBloc>(
      create: (_) =>
          getIt<SelectLocationBloc>()
            ..add(SelectLocationStarted(languageCode: languageCode)),
      child: _SelectLocationView(args: args),
    );
  }
}

class _SelectLocationView extends StatefulWidget {
  const _SelectLocationView({required this.args});

  final SelectLocationArgs args;

  @override
  State<_SelectLocationView> createState() => _SelectLocationViewState();
}

class _SelectLocationViewState extends State<_SelectLocationView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybeOf(context)?.maybePop();
    }
  }

  void _handleCityTap(BuildContext context, StopEntity stop) {
    final l10n = AppLocalizations.of(context)!;
    final opposite = widget.args.oppositeStop;
    if (opposite != null && stop.id == opposite.id) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.sameOriginDestinationError),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(stop);
    } else {
      Navigator.of(context).maybePop(stop);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final localeCode = context.watch<LocaleBloc>().state.locale.languageCode;
    final headingColor = isDark
        ? colorScheme.onSurface
        : AppColors.onboardingHeadingNavy;
    final mutedColor = isDark
        ? colorScheme.onSurfaceVariant
        : AppColors.homeTextMuted;
    final cardBg = isDark
        ? colorScheme.surfaceContainerHighest
        : AppColors.white;
    final borderColor = isDark
        ? colorScheme.outlineVariant
        : AppColors.homeSurfaceBorder;

    return BlocListener<LocaleBloc, LocaleState>(
      listenWhen: (LocaleState prev, LocaleState curr) =>
          prev.locale.languageCode != curr.locale.languageCode,
      listener: (BuildContext context, LocaleState localeState) {
        context.read<SelectLocationBloc>().add(
          SelectLocationStarted(languageCode: localeState.locale.languageCode),
        );
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: isDark
              ? colorScheme.surface
              : AppColors.onboardingBackgroundFallback,
          body: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (!isDark)
                Image.asset(
                  AppAssets.searchBackground,
                  key: const Key('select_location_background'),
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                ),
              SafeArea(
                child: Column(
                  children: <Widget>[
                    // Header
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 6.h,
                      ),
                      child: Row(
                        children: <Widget>[
                          IconButton(
                            key: const Key('select_location_back_button'),
                            onPressed: () => _handleBack(context),
                            icon: Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 22.sp,
                              color: headingColor,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              l10n.selectLocationTitle,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: headingColor,
                                fontSize: 21.sp,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          SizedBox(width: 48.w),
                        ],
                      ),
                    ),
                    // City Search Input
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 18.w),
                      child: BlocBuilder<SelectLocationBloc, SelectLocationState>(
                        buildWhen: (prev, curr) => prev.query != curr.query,
                        builder: (BuildContext context, SelectLocationState state) {
                          return Container(
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(18.r),
                              border: Border.all(color: borderColor),
                              boxShadow: isDark
                                  ? null
                                  : <BoxShadow>[
                                      BoxShadow(
                                        color: AppColors.onboardingHeadingNavy
                                            .withValues(alpha: 0.05),
                                        blurRadius: 14,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                            ),
                            child: TextField(
                              key: const Key('select_location_search_field'),
                              controller: _searchController,
                              onChanged: (String value) => context
                                  .read<SelectLocationBloc>()
                                  .add(SelectLocationQueryChanged(value)),
                              style: TextStyle(
                                color: headingColor,
                                fontSize: 15.5.sp,
                                fontWeight: FontWeight.w500,
                              ),
                              decoration: InputDecoration(
                                hintText: l10n.searchCityHint,
                                hintStyle: TextStyle(
                                  color: mutedColor,
                                  fontSize: 15.5.sp,
                                  fontWeight: FontWeight.w400,
                                ),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 14.w,
                                  vertical: 14.h,
                                ),
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  color: mutedColor,
                                  size: 22.sp,
                                ),
                                suffixIcon: state.query.isNotEmpty
                                    ? IconButton(
                                        key: const Key(
                                          'select_location_clear_button',
                                        ),
                                        onPressed: () {
                                          _searchController.clear();
                                          context.read<SelectLocationBloc>().add(
                                            const SelectLocationQueryChanged(
                                              '',
                                            ),
                                          );
                                        },
                                        icon: Icon(
                                          Icons.close_rounded,
                                          color: mutedColor,
                                          size: 20.sp,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    AppSpacing.verticalMd,
                    // Main Cities Card
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(18.w, 0, 18.w, 18.h),
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(22.r),
                            border: Border.all(color: borderColor),
                            boxShadow: isDark
                                ? null
                                : <BoxShadow>[
                                    BoxShadow(
                                      color: AppColors.onboardingHeadingNavy
                                          .withValues(alpha: 0.06),
                                      blurRadius: 18,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                          ),
                          child:
                              BlocBuilder<
                                SelectLocationBloc,
                                SelectLocationState
                              >(
                                builder:
                                    (
                                      BuildContext context,
                                      SelectLocationState state,
                                    ) {
                                      if (state.status ==
                                              SelectLocationStatus.initial ||
                                          state.status ==
                                              SelectLocationStatus.loading) {
                                        return Center(
                                          child: CircularProgressIndicator(
                                            color: colorScheme.primary,
                                          ),
                                        );
                                      }

                                      if (state.status ==
                                          SelectLocationStatus.failure) {
                                        return Center(
                                          child: Padding(
                                            padding: const EdgeInsets.all(
                                              AppSpacing.xl,
                                            ),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                Text(
                                                  l10n.errorGeneric,
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    color: headingColor,
                                                    fontSize: 15.sp,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                AppSpacing.verticalMd,
                                                ElevatedButton(
                                                  onPressed: () => context
                                                      .read<
                                                        SelectLocationBloc
                                                      >()
                                                      .add(
                                                        SelectLocationStarted(
                                                          languageCode:
                                                              localeCode,
                                                        ),
                                                      ),
                                                  child: Text(l10n.retry),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }

                                      if (state.isEmpty) {
                                        return Center(
                                          child: Padding(
                                            padding: const EdgeInsets.all(
                                              AppSpacing.xl,
                                            ),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                Icon(
                                                  Icons.location_off_rounded,
                                                  size: 40.sp,
                                                  color: mutedColor,
                                                ),
                                                AppSpacing.verticalSm,
                                                Text(
                                                  l10n.noCitiesFound,
                                                  key: const Key(
                                                    'select_location_empty_text',
                                                  ),
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    color: mutedColor,
                                                    fontSize: 15.sp,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }

                                      return ListView(
                                        padding: EdgeInsets.all(16.w),
                                        children: <Widget>[
                                          if (state
                                              .popularCities
                                              .isNotEmpty) ...<Widget>[
                                            Text(
                                              l10n.popularCities,
                                              style: TextStyle(
                                                color: headingColor,
                                                fontSize: 17.sp,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            AppSpacing.verticalSm,
                                            for (final stop
                                                in state.popularCities)
                                              _CityPillTile(
                                                stop: stop,
                                                isSelected:
                                                    widget
                                                        .args
                                                        .selectedStop
                                                        ?.id ==
                                                    stop.id,
                                                isOpposite:
                                                    widget
                                                        .args
                                                        .oppositeStop
                                                        ?.id ==
                                                    stop.id,
                                                onTap: () => _handleCityTap(
                                                  context,
                                                  stop,
                                                ),
                                              ),
                                            if (state.otherCities.isNotEmpty)
                                              AppSpacing.verticalMd,
                                          ],
                                          if (state
                                              .otherCities
                                              .isNotEmpty) ...<Widget>[
                                            Text(
                                              l10n.allCities,
                                              style: TextStyle(
                                                color: headingColor,
                                                fontSize: 17.sp,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            AppSpacing.verticalSm,
                                            for (final stop
                                                in state.otherCities)
                                              _CityPillTile(
                                                stop: stop,
                                                isSelected:
                                                    widget
                                                        .args
                                                        .selectedStop
                                                        ?.id ==
                                                    stop.id,
                                                isOpposite:
                                                    widget
                                                        .args
                                                        .oppositeStop
                                                        ?.id ==
                                                    stop.id,
                                                onTap: () => _handleCityTap(
                                                  context,
                                                  stop,
                                                ),
                                              ),
                                          ],
                                        ],
                                      );
                                    },
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CityPillTile extends StatelessWidget {
  const _CityPillTile({
    required this.stop,
    required this.isSelected,
    required this.isOpposite,
    required this.onTap,
  });

  final StopEntity stop;
  final bool isSelected;
  final bool isOpposite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final defaultFill = isDark
        ? colorScheme.surface
        : AppColors.onboardingBackgroundFallback;
    final selectedFill = isDark
        ? colorScheme.primaryContainer
        : AppColors.languageCardSelectedFill;
    final borderColor = isSelected
        ? AppColors.secondary
        : (isDark ? colorScheme.outlineVariant : AppColors.homeSurfaceBorder);
    final textColor = isDark
        ? colorScheme.onSurface
        : AppColors.onboardingHeadingNavy;

    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Material(
        color: isSelected ? selectedFill : defaultFill,
        borderRadius: BorderRadius.circular(26.r),
        child: InkWell(
          key: Key('city_tile_${stop.id}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(26.r),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26.r),
              border: Border.all(
                color: borderColor,
                width: isSelected ? 1.5 : 1.0,
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.location_on_rounded,
                  size: 20.sp,
                  color: isOpposite
                      ? AppColors.homeTextMuted
                      : AppColors.secondary,
                ),
                AppSpacing.horizontalMd,
                Expanded(
                  child: Text(
                    stop.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isOpposite ? AppColors.homeTextMuted : textColor,
                      fontSize: 16.sp,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    size: 20.sp,
                    color: AppColors.secondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
