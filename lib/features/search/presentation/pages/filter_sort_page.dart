import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/bus_type_l10n.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/presentation/bloc/filter_sort_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/filter_sort_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/filter_sort_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Dedicated Filter & Sort screen recreated from
/// `references/search/filter_and_sort.jpg`.
class FilterSortPage extends StatelessWidget {
  const FilterSortPage({super.key, required this.args});

  final SearchFilterArgs args;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<FilterSortBloc>(
      create: (_) => getIt<FilterSortBloc>()
        ..add(
          FilterSortStarted(
            initialOptions: args.options,
            results: args.results,
            showJourneyModeFilter: args.showJourneyModeFilter,
          ),
        ),
      child: const _FilterSortView(),
    );
  }
}

class _FilterSortView extends StatelessWidget {
  const _FilterSortView();

  void _handleClose(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybeOf(context)?.maybePop();
    }
  }

  void _handleApply(BuildContext context, SearchFilterOptions options) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(options);
    } else {
      Navigator.of(context).maybePop(options);
    }
  }

  String _formatMoneyBdt(int minorAmount, String localeCode) {
    final major = minorAmount ~/ 100;
    final fmt = NumberFormat('#,##0', localeCode);
    return '৳ ${fmt.format(major)}';
  }

  String _busTypeLabel(AppLocalizations l10n, String rawKey) {
    return BusTypeL10n.resolve(l10n, rawKey);
  }

  String _timeSlotLabel(AppLocalizations l10n, SearchTimeSlot? slot) {
    return switch (slot) {
      null => l10n.anyTime,
      SearchTimeSlot.morning => l10n.timeSlotMorning,
      SearchTimeSlot.afternoon => l10n.timeSlotAfternoon,
      SearchTimeSlot.evening => l10n.timeSlotEvening,
      SearchTimeSlot.night => l10n.timeSlotNight,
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
    final borderColor = isDark
        ? colorScheme.outline
        : AppColors.languageCardUnselectedBorder;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (!isDark)
            Positioned.fill(
              child: Image.asset(
                AppAssets.searchBackground,
                key: const Key('filter_sort_background'),
                fit: BoxFit.cover,
              ),
            ),
          SafeArea(
            child: BlocBuilder<FilterSortBloc, FilterSortState>(
              builder: (BuildContext context, FilterSortState state) {
                final bloc = context.read<FilterSortBloc>();
                final selectedTimeSlot = state.options.timeSlots.isEmpty
                    ? null
                    : state.options.timeSlots.first;
                final selectedOperatorId = state.options.operatorIds.isEmpty
                    ? null
                    : state.options.operatorIds.first;
                final validOperatorId =
                    state.availableOperators.any(
                      (op) => op.id == selectedOperatorId,
                    )
                    ? selectedOperatorId
                    : null;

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
                          TextButton(
                            key: const Key('filter_reset_button'),
                            onPressed: () =>
                                bloc.add(const FilterSortResetRequested()),
                            child: Text(
                              l10n.resetLabel,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: isDark
                                    ? colorScheme.primary
                                    : AppColors.secondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              l10n.filterAndSortTitle,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: headingColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 21.sp,
                              ),
                            ),
                          ),
                          IconButton(
                            key: const Key('filter_close_button'),
                            onPressed: () => _handleClose(context),
                            icon: Icon(
                              Icons.close_rounded,
                              color: headingColor,
                              size: 24.r,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(20.w, 6.h, 20.w, 20.h),
                        child: Container(
                          padding: EdgeInsets.all(20.r),
                          decoration: BoxDecoration(
                            color: isDark
                                ? colorScheme.surface
                                : AppColors.white,
                            borderRadius: BorderRadius.circular(22.r),
                            border: isDark
                                ? Border.all(color: colorScheme.outline)
                                : null,
                            boxShadow: isDark
                                ? null
                                : <BoxShadow>[
                                    BoxShadow(
                                      color: AppColors.primary.withValues(
                                        alpha: 0.08,
                                      ),
                                      blurRadius: 20,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              if (state.showJourneyModeFilter) ...<Widget>[
                                _SectionTitle(
                                  title: l10n.journeyTypeSection,
                                  color: headingColor,
                                ),
                                AppSpacing.verticalSm,
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: _JourneyChip(
                                        key: const Key('filter_mode_all'),
                                        label: l10n.filterAll,
                                        selected:
                                            state.options.journeyMode ==
                                            SearchJourneyMode.all,
                                        onTap: () => bloc.add(
                                          const FilterSortJourneyModeChanged(
                                            SearchJourneyMode.all,
                                          ),
                                        ),
                                      ),
                                    ),
                                    AppSpacing.horizontalSm,
                                    Expanded(
                                      child: _JourneyChip(
                                        key: const Key('filter_mode_direct'),
                                        label: l10n.filterDirect,
                                        selected:
                                            state.options.journeyMode ==
                                            SearchJourneyMode.direct,
                                        onTap: () => bloc.add(
                                          const FilterSortJourneyModeChanged(
                                            SearchJourneyMode.direct,
                                          ),
                                        ),
                                      ),
                                    ),
                                    AppSpacing.horizontalSm,
                                    Expanded(
                                      child: _JourneyChip(
                                        key: const Key(
                                          'filter_mode_connecting',
                                        ),
                                        label: l10n.filterConnecting,
                                        selected:
                                            state.options.journeyMode ==
                                            SearchJourneyMode.connecting,
                                        onTap: () => bloc.add(
                                          const FilterSortJourneyModeChanged(
                                            SearchJourneyMode.connecting,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Divider(height: 24.h, color: borderColor),
                              ],
                              _SectionTitle(
                                title: l10n.sortBySection,
                                color: headingColor,
                              ),
                              AppSpacing.verticalXs,
                              _SortRadioRow(
                                key: const Key('sort_departure_time'),
                                label: l10n.sortDepartureTime,
                                selected:
                                    state.options.sortBy ==
                                    SearchSortBy.departureTime,
                                textColor: headingColor,
                                onTap: () => bloc.add(
                                  const FilterSortSortByChanged(
                                    SearchSortBy.departureTime,
                                  ),
                                ),
                              ),
                              _SortRadioRow(
                                key: const Key('sort_arrival_time'),
                                label: l10n.sortArrivalTime,
                                selected:
                                    state.options.sortBy ==
                                    SearchSortBy.arrivalTime,
                                textColor: headingColor,
                                onTap: () => bloc.add(
                                  const FilterSortSortByChanged(
                                    SearchSortBy.arrivalTime,
                                  ),
                                ),
                              ),
                              _SortRadioRow(
                                key: const Key('sort_lowest_fare'),
                                label: l10n.sortLowestFare,
                                selected:
                                    state.options.sortBy ==
                                    SearchSortBy.lowestFare,
                                textColor: headingColor,
                                onTap: () => bloc.add(
                                  const FilterSortSortByChanged(
                                    SearchSortBy.lowestFare,
                                  ),
                                ),
                              ),
                              _SortRadioRow(
                                key: const Key('sort_highest_fare'),
                                label: l10n.sortHighestFare,
                                selected:
                                    state.options.sortBy ==
                                    SearchSortBy.highestFare,
                                textColor: headingColor,
                                onTap: () => bloc.add(
                                  const FilterSortSortByChanged(
                                    SearchSortBy.highestFare,
                                  ),
                                ),
                              ),
                              Divider(height: 22.h, color: borderColor),
                              _SectionTitle(
                                title: l10n.busTypeSection,
                                color: headingColor,
                              ),
                              AppSpacing.verticalXs,
                              for (final typeKey in state.availableBusTypes)
                                _BusTypeCheckboxRow(
                                  key: Key('bus_type_$typeKey'),
                                  label: _busTypeLabel(l10n, typeKey),
                                  checked: state.options.busTypes.contains(
                                    typeKey,
                                  ),
                                  textColor: headingColor,
                                  onTap: () => bloc.add(
                                    FilterSortBusTypeToggled(typeKey),
                                  ),
                                ),
                              AppSpacing.verticalMd,
                              _SectionTitle(
                                title: l10n.departureTimeSection,
                                color: headingColor,
                              ),
                              AppSpacing.verticalSm,
                              _StyledDropdown<SearchTimeSlot?>(
                                key: const Key('departure_time_dropdown'),
                                value: selectedTimeSlot,
                                borderColor: borderColor,
                                textColor: headingColor,
                                items: <DropdownMenuItem<SearchTimeSlot?>>[
                                  DropdownMenuItem<SearchTimeSlot?>(
                                    value: null,
                                    child: Text(_timeSlotLabel(l10n, null)),
                                  ),
                                  for (final slot in SearchTimeSlot.values)
                                    DropdownMenuItem<SearchTimeSlot?>(
                                      value: slot,
                                      child: Text(_timeSlotLabel(l10n, slot)),
                                    ),
                                ],
                                onChanged: (SearchTimeSlot? value) =>
                                    bloc.add(FilterSortTimeSlotChanged(value)),
                              ),
                              AppSpacing.verticalLg,
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Flexible(
                                    child: _SectionTitle(
                                      title: l10n.fareRangeSection,
                                      color: headingColor,
                                    ),
                                  ),
                                  AppSpacing.horizontalSm,
                                  Flexible(
                                    child: Text(
                                      state.maxFareBoundMinor > 0
                                          ? '${_formatMoneyBdt(state.effectiveMinFareMinor, localeCode)} – '
                                                '${_formatMoneyBdt(state.effectiveMaxFareMinor, localeCode)}'
                                          : '—',
                                      key: const Key('fare_range_label'),
                                      textAlign: TextAlign.end,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            color: headingColor,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              if (state.hasFareRange)
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    activeTrackColor: AppColors.secondary,
                                    inactiveTrackColor: borderColor,
                                    thumbColor: AppColors.secondary,
                                  ),
                                  child: RangeSlider(
                                    key: const Key('fare_range_slider'),
                                    min: (state.minFareBoundMinor ~/ 100)
                                        .toDouble(),
                                    max: (state.maxFareBoundMinor ~/ 100)
                                        .toDouble(),
                                    values: RangeValues(
                                      (state.effectiveMinFareMinor ~/ 100)
                                          .toDouble(),
                                      (state.effectiveMaxFareMinor ~/ 100)
                                          .toDouble(),
                                    ),
                                    onChanged: (RangeValues values) {
                                      bloc.add(
                                        FilterSortFareRangeChanged(
                                          minFareMinor:
                                              values.start.round() * 100,
                                          maxFareMinor:
                                              values.end.round() * 100,
                                        ),
                                      );
                                    },
                                  ),
                                )
                              else
                                AppSpacing.verticalSm,
                              AppSpacing.verticalSm,
                              _SectionTitle(
                                title: l10n.operatorSection,
                                color: headingColor,
                              ),
                              AppSpacing.verticalSm,
                              _StyledDropdown<String?>(
                                key: const Key('operator_dropdown'),
                                value: validOperatorId,
                                borderColor: borderColor,
                                textColor: headingColor,
                                items: <DropdownMenuItem<String?>>[
                                  DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text(l10n.allOperators),
                                  ),
                                  for (final op in state.availableOperators)
                                    DropdownMenuItem<String?>(
                                      value: op.id,
                                      child: Text(op.name),
                                    ),
                                ],
                                onChanged: (String? value) =>
                                    bloc.add(FilterSortOperatorChanged(value)),
                              ),
                              AppSpacing.verticalXl,
                              SizedBox(
                                height: 52.h,
                                child: FilledButton(
                                  key: const Key('filter_apply_filters_button'),
                                  onPressed: () =>
                                      _handleApply(context, state.options),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: isDark
                                        ? colorScheme.primary
                                        : AppColors.onboardingButtonNavy,
                                    foregroundColor: AppColors.white,
                                    shape: const StadiumBorder(),
                                  ),
                                  child: Text(
                                    l10n.applyFilters,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          color: AppColors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16.sp,
                                        ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: color,
        fontWeight: FontWeight.w700,
        fontSize: 16.sp,
      ),
    );
  }
}

class _JourneyChip extends StatelessWidget {
  const _JourneyChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: selected
          ? (isDark ? colorScheme.primary : AppColors.onboardingButtonNavy)
          : (isDark
                ? colorScheme.surfaceContainerHighest
                : AppColors.onboardingBackgroundFallback),
      borderRadius: BorderRadius.circular(20.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20.r),
        child: Container(
          height: 36.h,
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: 6.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20.r),
            border: (!selected && isDark)
                ? Border.all(color: colorScheme.outline)
                : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: selected
                  ? AppColors.white
                  : (isDark
                        ? colorScheme.onSurface
                        : AppColors.onboardingHeadingNavy),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _SortRadioRow extends StatelessWidget {
  const _SortRadioRow({
    super.key,
    required this.label,
    required this.selected,
    required this.textColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final activeColor = isDark ? colorScheme.primary : AppColors.secondary;
    final unselectedBorderColor = isDark
        ? colorScheme.outline
        : AppColors.languageRadioUnselectedBorder;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10.r),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 7.h),
        child: Row(
          children: <Widget>[
            Container(
              width: 22.r,
              height: 22.r,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? activeColor : unselectedBorderColor,
                  width: selected ? 2 : 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 11.r,
                      height: 11.r,
                      decoration: BoxDecoration(
                        color: activeColor,
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
            AppSpacing.horizontalMd,
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: textColor,
                  fontSize: 15.sp,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BusTypeCheckboxRow extends StatelessWidget {
  const _BusTypeCheckboxRow({
    super.key,
    required this.label,
    required this.checked,
    required this.textColor,
    required this.onTap,
  });

  final String label;
  final bool checked;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final activeColor = isDark ? colorScheme.primary : AppColors.secondary;
    final unselectedBorderColor = isDark
        ? colorScheme.outline
        : AppColors.languageRadioUnselectedBorder;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10.r),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 7.h),
        child: Row(
          children: <Widget>[
            Container(
              width: 22.r,
              height: 22.r,
              decoration: BoxDecoration(
                color: checked ? activeColor : Colors.transparent,
                borderRadius: BorderRadius.circular(6.r),
                border: Border.all(
                  color: checked ? activeColor : unselectedBorderColor,
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: checked
                  ? Icon(
                      Icons.check_rounded,
                      color: AppColors.white,
                      size: 16.r,
                    )
                  : null,
            ),
            AppSpacing.horizontalMd,
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: textColor,
                  fontSize: 15.sp,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StyledDropdown<T> extends StatelessWidget {
  const _StyledDropdown({
    super.key,
    required this.value,
    required this.borderColor,
    required this.textColor,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final Color borderColor;
  final Color textColor;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w),
      decoration: BoxDecoration(
        color: isDark ? colorScheme.surfaceContainerHighest : null,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: borderColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          dropdownColor: isDark
              ? colorScheme.surfaceContainerHighest
              : AppColors.white,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: textColor,
            fontSize: 15.sp,
          ),
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: textColor),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
