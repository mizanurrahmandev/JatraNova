import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/bus_type_l10n.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_results_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_results_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_results_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Dedicated Search Results screen recreated from
/// `references/search/search_result.jpg`.
class SearchResultsPage extends StatelessWidget {
  const SearchResultsPage({
    super.key,
    required this.criteria,
    this.initialFilter,
  });

  final SearchCriteria criteria;
  final SearchFilterOptions? initialFilter;

  @override
  Widget build(BuildContext context) {
    final localeCode = context.read<LocaleBloc>().state.locale.languageCode;
    return BlocProvider<SearchResultsBloc>(
      create: (_) => getIt<SearchResultsBloc>()
        ..add(
          SearchResultsStarted(
            criteria: criteria,
            languageCode: localeCode,
            initialFilter: initialFilter,
          ),
        ),
      child: _SearchResultsView(criteria: criteria),
    );
  }
}

class _SearchResultsView extends StatelessWidget {
  const _SearchResultsView({required this.criteria});

  final SearchCriteria criteria;

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybeOf(context)?.maybePop();
    }
  }

  Future<void> _openFilterSort(
    BuildContext context,
    SearchResultsState state,
  ) async {
    final updated = await context.push<SearchFilterOptions>(
      RoutePath.searchFilter,
      extra: SearchFilterArgs(
        options: state.filterOptions,
        results: state.allResults,
        showJourneyModeFilter: false,
      ),
    );
    if (updated != null && context.mounted) {
      context.read<SearchResultsBloc>().add(
        SearchResultsFilterUpdated(updated),
      );
    }
  }

  String _formatDuration(
    AppLocalizations l10n,
    Duration duration,
    String localeCode,
  ) {
    final numFmt = NumberFormat('#', localeCode);
    final totalMinutes = duration.inMinutes < 0 ? 0 : duration.inMinutes;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    return l10n.durationHoursMinutes(
      numFmt.format(hours),
      numFmt.format(minutes),
    );
  }

  String _formatMoneyBdt(int minorAmount, String localeCode) {
    final major = minorAmount ~/ 100;
    final fmt = NumberFormat('#,##0', localeCode);
    return '৳ ${fmt.format(major)}';
  }

  String _localizedFailureMessage(AppLocalizations l10n, Failure? failure) {
    if (failure == null) {
      return l10n.searchResultsLoadError;
    }
    return switch (failure.type) {
      FailureType.validation => l10n.invalidPassengersError,
      FailureType.notFound => l10n.noBusesFoundTitle,
      _ => l10n.searchResultsLoadError,
    };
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

    return BlocListener<LocaleBloc, LocaleState>(
      listenWhen: (LocaleState prev, LocaleState curr) =>
          prev.locale.languageCode != curr.locale.languageCode,
      listener: (BuildContext context, LocaleState localeState) {
        context.read<SearchResultsBloc>().add(
          SearchResultsRetried(languageCode: localeState.locale.languageCode),
        );
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (!isDark)
              Positioned.fill(
                child: Image.asset(
                  AppAssets.searchResultBackground,
                  key: const Key('search_results_background'),
                  fit: BoxFit.cover,
                ),
              ),
            SafeArea(
              child: BlocBuilder<SearchResultsBloc, SearchResultsState>(
                builder: (BuildContext context, SearchResultsState state) {
                  final activeCriteria = state.criteria ?? criteria;
                  final formattedDate = DateFormat(
                    'EEE, d MMM',
                    localeCode,
                  ).format(activeCriteria.journeyDate);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 6.h,
                        ),
                        child: Row(
                          children: <Widget>[
                            IconButton(
                              key: const Key('search_results_back_button'),
                              onPressed: () => _handleBack(context),
                              icon: Icon(
                                Icons.arrow_back_ios_new_rounded,
                                color: headingColor,
                                size: 20.r,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                l10n.searchResultsTitle,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: headingColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 21.sp,
                                ),
                              ),
                            ),
                            Stack(
                              clipBehavior: Clip.none,
                              children: <Widget>[
                                IconButton(
                                  key: const Key(
                                    'search_results_filter_button',
                                  ),
                                  onPressed: () =>
                                      _openFilterSort(context, state),
                                  icon: Icon(
                                    Icons.tune_rounded,
                                    color: headingColor,
                                    size: 22.r,
                                  ),
                                ),
                                if (state.filterOptions
                                    .hasActiveFiltersExcludingMode())
                                  Positioned(
                                    right: 10.w,
                                    top: 10.h,
                                    child: Container(
                                      width: 8.r,
                                      height: 8.r,
                                      decoration: const BoxDecoration(
                                        color: AppColors.accent,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 20.w),
                        child: _SummaryBannerCard(
                          busCountText:
                              state.status == SearchResultsStatus.loading
                              ? '...'
                              : l10n.busesFoundCount(
                                  state.filteredResults.length,
                                ),
                          routeDateText:
                              '${activeCriteria.originStop.name} → ${activeCriteria.destinationStop.name} • $formattedDate',
                          headingColor: headingColor,
                          mutedColor: isDark
                              ? colorScheme.onSurfaceVariant
                              : AppColors.onboardingSubtitleSlate,
                          cardColor: isDark
                              ? colorScheme.primaryContainer
                              : AppColors.languageCardSelectedFill,
                        ),
                      ),
                      AppSpacing.verticalMd,
                      if (state.journeyMode ==
                          SearchJourneyMode.connecting) ...<Widget>[
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20.w),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _ModeChip(
                              key: const Key('mode_chip_connecting'),
                              label: l10n.filterConnecting,
                              selected: true,
                            ),
                          ),
                        ),
                        AppSpacing.verticalMd,
                      ],
                      Expanded(
                        child: _buildBody(
                          context: context,
                          state: state,
                          activeCriteria: activeCriteria,
                          l10n: l10n,
                          theme: theme,
                          colorScheme: colorScheme,
                          isDark: isDark,
                          headingColor: headingColor,
                          mutedColor: mutedColor,
                          localeCode: localeCode,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required SearchResultsState state,
    required SearchCriteria activeCriteria,
    required AppLocalizations l10n,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required bool isDark,
    required Color headingColor,
    required Color mutedColor,
    required String localeCode,
  }) {
    switch (state.status) {
      case SearchResultsStatus.initial:
      case SearchResultsStatus.loading:
        return Center(
          child: CircularProgressIndicator(
            key: const Key('search_results_loading'),
            color: colorScheme.primary,
          ),
        );
      case SearchResultsStatus.failure:
        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.w),
            child: Container(
              padding: EdgeInsets.all(20.r),
              decoration: BoxDecoration(
                color: isDark ? colorScheme.surface : AppColors.white,
                borderRadius: BorderRadius.circular(18.r),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.error_outline_rounded,
                    color: colorScheme.error,
                    size: 40.r,
                  ),
                  AppSpacing.verticalMd,
                  Text(
                    _localizedFailureMessage(l10n, state.failure),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: headingColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  AppSpacing.verticalLg,
                  FilledButton(
                    key: const Key('search_results_retry_button'),
                    onPressed: () {
                      context.read<SearchResultsBloc>().add(
                        SearchResultsRetried(languageCode: localeCode),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark
                          ? colorScheme.primary
                          : AppColors.onboardingButtonNavy,
                      foregroundColor: AppColors.white,
                    ),
                    child: Text(l10n.retry),
                  ),
                ],
              ),
            ),
          ),
        );
      case SearchResultsStatus.loaded:
        if (state.filteredResults.isEmpty) {
          final showTransitDiscovery = state.canShowTransitDiscovery;
          return Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
              child: Container(
                key: const Key('search_results_empty'),
                padding: EdgeInsets.all(24.r),
                decoration: BoxDecoration(
                  color: isDark ? colorScheme.surface : AppColors.white,
                  borderRadius: BorderRadius.circular(18.r),
                  border: isDark
                      ? Border.all(color: colorScheme.outline)
                      : null,
                  boxShadow: isDark
                      ? null
                      : <BoxShadow>[
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.06),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.directions_bus_outlined,
                      size: 44.r,
                      color: mutedColor,
                    ),
                    AppSpacing.verticalMd,
                    Text(
                      showTransitDiscovery
                          ? l10n.noDirectBusesTitle
                          : l10n.noBusesFoundTitle,
                      key: showTransitDiscovery
                          ? const Key('search_results_no_direct_title')
                          : null,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: headingColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    AppSpacing.verticalXs,
                    Text(
                      showTransitDiscovery
                          ? l10n.noDirectBusesSubtitle
                          : l10n.noBusesFoundSubtitle,
                      key: showTransitDiscovery
                          ? const Key('search_results_no_direct_subtitle')
                          : null,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: mutedColor,
                      ),
                    ),
                    if (showTransitDiscovery) ...<Widget>[
                      AppSpacing.verticalLg,
                      AppSecondaryButton(
                        key: const Key('search_results_find_transit_button'),
                        label: l10n.findTransitJourneyCta,
                        leadingIcon: Icons.alt_route_rounded,
                        onPressed: () {
                          context.push(
                            RoutePath.connectingJourney,
                            extra: activeCriteria,
                          );
                        },
                      ),
                    ],
                    if (state.filterOptions
                        .hasActiveFiltersExcludingMode()) ...<Widget>[
                      AppSpacing.verticalMd,
                      OutlinedButton(
                        key: const Key('search_results_clear_filters_button'),
                        onPressed: () {
                          context.read<SearchResultsBloc>().add(
                            SearchResultsFilterUpdated(
                              SearchFilterOptions(
                                journeyMode: state.journeyMode,
                              ),
                            ),
                          );
                        },
                        child: Text(l10n.clearFilters),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }

        return ListView.separated(
          key: const Key('search_results_list'),
          padding: EdgeInsets.fromLTRB(20.w, 2.h, 20.w, 24.h),
          itemCount: state.filteredResults.length,
          separatorBuilder: (_, _) => SizedBox(height: 12.h),
          itemBuilder: (BuildContext context, int index) {
            final item = state.filteredResults[index];
            return _SearchResultCard(
              item: item,
              isDark: isDark,
              headingColor: headingColor,
              mutedColor: mutedColor,
              seatsText: l10n.seatsCountBadge(item.minAvailableSeats),
              priceText: _formatMoneyBdt(item.totalFareMinor, localeCode),
              formatDuration: (Duration d) =>
                  _formatDuration(l10n, d, localeCode),
              localeCode: localeCode,
              onTap: () {
                if (item.legs.isEmpty) {
                  return;
                }
                context.push(
                  RoutePath.seatSelection,
                  extra: SeatSelectionArgs(
                    isConnecting: item.isConnecting,
                    leg1TripId: item.legs[0].tripId,
                    leg2TripId: item.isConnecting && item.legs.length >= 2
                        ? item.legs[1].tripId
                        : null,
                    requiredSeatCount: activeCriteria.requiredSeats,
                    infantCount: activeCriteria.passengers.infants,
                    passengerBreakdown: activeCriteria.passengers,
                  ),
                );
              },
              onDetailsTap: () {
                if (item.isConnecting && item.legs.length >= 2) {
                  context.push(
                    RoutePath.connectionDetails,
                    extra: ConnectionDetailsArgs(
                      leg1TripId: item.legs[0].tripId,
                      leg2TripId: item.legs[1].tripId,
                      criteria: activeCriteria,
                    ),
                  );
                } else {
                  context.push(
                    RoutePath.busDetails,
                    extra: BusDetailsArgs(
                      tripId: item.legs.first.tripId,
                      criteria: activeCriteria,
                    ),
                  );
                }
              },
            );
          },
        );
    }
  }
}

class _SummaryBannerCard extends StatelessWidget {
  const _SummaryBannerCard({
    required this.busCountText,
    required this.routeDateText,
    required this.headingColor,
    required this.mutedColor,
    required this.cardColor,
  });

  final String busCountText;
  final String routeDateText;
  final Color headingColor;
  final Color mutedColor;
  final Color cardColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.directions_bus_rounded, color: headingColor, size: 30.r),
          AppSpacing.horizontalMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  busCountText,
                  key: const Key('search_results_count_text'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: headingColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 16.sp,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  routeDateText,
                  key: const Key('search_results_route_date_text'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: mutedColor,
                    fontSize: 13.sp,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    super.key,
    required this.label,
    required this.selected,
  });

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = selected
        ? (isDark ? colorScheme.primary : AppColors.onboardingButtonNavy)
        : (isDark ? colorScheme.surface : AppColors.white);
    final textColor = selected
        ? AppColors.white
        : (isDark ? colorScheme.onSurface : AppColors.onboardingHeadingNavy);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(24.r),
      elevation: (selected || isDark) ? 0 : 1,
      shadowColor: AppColors.primary.withValues(alpha: 0.08),
      child: Container(
        height: 36.h,
        padding: EdgeInsets.symmetric(horizontal: 14.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24.r),
          border: selected
              ? null
              : Border.all(
                  color: isDark
                      ? colorScheme.outline
                      : AppColors.languageCardUnselectedBorder,
                ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.alt_route_rounded, size: 15.r, color: textColor),
            AppSpacing.horizontalXs,
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                color: textColor,
                fontWeight: FontWeight.w600,
                fontSize: 13.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchResultCard extends StatelessWidget {
  const _SearchResultCard({
    required this.item,
    required this.isDark,
    required this.headingColor,
    required this.mutedColor,
    required this.seatsText,
    required this.priceText,
    required this.formatDuration,
    required this.localeCode,
    required this.onTap,
    required this.onDetailsTap,
  });

  final SearchResultItem item;
  final bool isDark;
  final Color headingColor;
  final Color mutedColor;
  final String seatsText;
  final String priceText;
  final String Function(Duration) formatDuration;
  final String localeCode;
  final VoidCallback onTap;
  final VoidCallback onDetailsTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final timeFmt = DateFormat.jm(localeCode);
    final normalizedBusType = BusTypeL10n.normalize(item.busType);
    final isNonAc = normalizedBusType == 'non_ac';
    final isSleeper = normalizedBusType == 'ac_sleeper';
    final busTypeColor = isSleeper
        ? AppColors.connectingAccent
        : (isNonAc
              ? (isDark ? AppColors.darkNavSelectedPill : AppColors.secondary)
              : (isDark
                    ? AppColors.successSurfaceDark
                    : AppColors.successSurfaceLight));
    final busTypeTextColor = isSleeper
        ? AppColors.white
        : (isNonAc
              ? (isDark ? AppColors.darkTextPrimary : AppColors.white)
              : (isDark ? AppColors.success : AppColors.lightTextPrimary));
    final busTypeBorderColor = isSleeper || isNonAc ? null : AppColors.success;
    final busTypeLabel = BusTypeL10n.resolve(l10n, item.busType);

    return Material(
      key: Key('search_result_card_${item.id}'),
      color: isDark ? colorScheme.surface : AppColors.white,
      shape: isDark
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18.r),
              side: BorderSide(color: colorScheme.outline),
            )
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
      elevation: isDark ? 0 : 2,
      shadowColor: isDark
          ? Colors.transparent
          : AppColors.primary.withValues(alpha: 0.08),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18.r),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Wrap(
                      spacing: 8.w,
                      runSpacing: 6.h,
                      children: <Widget>[
                        _PillBadge(
                          label: busTypeLabel,
                          backgroundColor: busTypeColor,
                          textColor: busTypeTextColor,
                          borderColor: busTypeBorderColor,
                        ),
                        if (item.isConnecting)
                          _PillBadge(
                            label: l10n.connectingJourneyBadge,
                            backgroundColor: AppColors.connectingAccent,
                            textColor: AppColors.white,
                          ),
                      ],
                    ),
                  ),
                  AppSpacing.horizontalSm,
                  _PillBadge(
                    label: seatsText,
                    backgroundColor: isDark
                        ? AppColors.successSurfaceDark
                        : AppColors.successSurfaceLight,
                    textColor: isDark
                        ? AppColors.success
                        : AppColors.lightTextPrimary,
                    borderColor: isDark ? AppColors.success : AppColors.accent,
                  ),
                ],
              ),
              AppSpacing.verticalSm,
              Text(
                item.operatorName,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: headingColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 18.sp,
                ),
              ),
              SizedBox(height: 4.h),
              if (!item.isConnecting) ...<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${item.legs.first.originName} → ${item.legs.first.destinationName}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: headingColor,
                          fontSize: 14.sp,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: headingColor,
                      size: 20.r,
                    ),
                  ],
                ),
                SizedBox(height: 2.h),
                Text(
                  '${timeFmt.format(item.departureAt)} – ${timeFmt.format(item.arrivalAt)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: headingColor,
                    fontSize: 14.sp,
                  ),
                ),
                SizedBox(height: 4.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      formatDuration(item.totalDuration),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: mutedColor,
                        fontSize: 13.sp,
                      ),
                    ),
                    Text(
                      priceText,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: headingColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 18.sp,
                      ),
                    ),
                  ],
                ),
              ] else ...<Widget>[
                if (item.hubStopName != null && item.bufferMinutes != null)
                  Padding(
                    padding: EdgeInsets.only(bottom: 6.h),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurfaceSecondary
                            : AppColors.connectingAccent.withValues(
                                alpha: 0.12,
                              ),
                        borderRadius: BorderRadius.circular(10.r),
                        border: isDark
                            ? Border.all(
                                color: AppColors.connectingAccent.withValues(
                                  alpha: 0.6,
                                ),
                              )
                            : null,
                      ),
                      child: Text(
                        l10n.viaHubWait(
                          item.hubStopName!,
                          formatDuration(
                            Duration(minutes: item.bufferMinutes!),
                          ),
                        ),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.connectingAccent,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.sp,
                        ),
                      ),
                    ),
                  ),
                for (var i = 0; i < item.legs.length; i++) ...<Widget>[
                  Text(
                    '${item.legs[i].originName} → ${item.legs[i].destinationName}  •  '
                    '${timeFmt.format(item.legs[i].departureAt)} – ${timeFmt.format(item.legs[i].arrivalAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: headingColor,
                      fontSize: 13.sp,
                    ),
                  ),
                  if (i == 0) SizedBox(height: 2.h),
                ],
                SizedBox(height: 6.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      l10n.totalDurationLabel(
                        formatDuration(item.totalDuration),
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: mutedColor,
                        fontSize: 13.sp,
                      ),
                    ),
                    Text(
                      priceText,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: headingColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 18.sp,
                      ),
                    ),
                  ],
                ),
              ],
              AppSpacing.verticalSm,
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.6),
              ),
              AppSpacing.verticalSm,
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  OutlinedButton.icon(
                    key: Key('search_result_details_${item.id}'),
                    onPressed: onDetailsTap,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colorScheme.primary,
                      side: BorderSide(
                        color: colorScheme.outlineVariant,
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: 12.w,
                        vertical: 6.h,
                      ),
                      minimumSize: Size(0, 36.h),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: Icon(Icons.info_outline_rounded, size: 16.r),
                    label: Text(
                      l10n.detailsActionButton,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  AppSpacing.horizontalSm,
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            l10n.selectSeatsButton,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        SizedBox(width: 2.w),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: colorScheme.primary,
                          size: 18.r,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.borderColor,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14.r),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: textColor,
          fontWeight: FontWeight.w700,
          fontSize: 12.sp,
        ),
      ),
    );
  }
}
