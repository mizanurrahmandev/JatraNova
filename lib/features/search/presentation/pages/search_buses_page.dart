import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_state.dart';
import 'package:jatra_nova/features/search/presentation/pages/select_location_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Dedicated Search Buses screen recreated from
/// `references/search/search_buses.jpg`.
class SearchBusesPage extends StatelessWidget {
  const SearchBusesPage({super.key, this.initialCriteria});

  final SearchCriteria? initialCriteria;

  @override
  Widget build(BuildContext context) {
    final languageCode = context.read<LocaleBloc>().state.locale.languageCode;
    final searchBloc = context.read<SearchBloc>();
    if (initialCriteria != null ||
        searchBloc.state.status == SearchStatus.initial ||
        searchBloc.state.languageCode != languageCode) {
      searchBloc.add(
        SearchStarted(
          languageCode: languageCode,
          initialCriteria: initialCriteria,
        ),
      );
    }
    return const _SearchBusesView();
  }
}

class _SearchBusesView extends StatelessWidget {
  const _SearchBusesView();

  void _showSnack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _openSelectLocation(
    BuildContext context,
    SearchState state,
    SelectLocationField field,
  ) async {
    final selected = await context.push<StopEntity>(
      RoutePath.selectLocation,
      extra: SelectLocationArgs(
        field: field,
        selectedStop: field == SelectLocationField.from
            ? state.originStop
            : state.destinationStop,
        oppositeStop: field == SelectLocationField.from
            ? state.destinationStop
            : state.originStop,
      ),
    );
    if (selected != null && context.mounted) {
      context.read<SearchBloc>().add(
        field == SelectLocationField.from
            ? SearchOriginUpdated(selected)
            : SearchDestinationUpdated(selected),
      );
    }
  }

  Future<void> _openSelectDate(BuildContext context, SearchState state) async {
    final picked = await context.push<DateTime>(
      RoutePath.selectDate,
      extra: state.journeyDate,
    );
    if (picked != null && context.mounted) {
      context.read<SearchBloc>().add(SearchDateUpdated(picked));
    }
  }

  Future<void> _openPassengers(BuildContext context, SearchState state) async {
    final updated = await context.push<PassengerBreakdown>(
      RoutePath.passengers,
      extra: state.passengers,
    );
    if (updated != null && context.mounted) {
      context.read<SearchBloc>().add(SearchPassengersUpdated(updated));
    }
  }

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (router != null) {
      final isAuthenticated = context.read<SessionBloc>().state.isAuthenticated;
      router.go(isAuthenticated ? RoutePath.home : RoutePath.guestHome);
    } else {
      Navigator.maybeOf(context)?.maybePop();
    }
  }

  String _formatPassengerSummary(AppLocalizations l10n, SearchState state) {
    final seatCount = state.passengers.seatCount;
    final infantCount = state.passengers.infants;
    if (infantCount == 0) {
      return seatCount == 1
          ? l10n.passengerSingular(seatCount)
          : l10n.passengerPlural(seatCount);
    }
    return l10n.seatsWithInfantsSummary(
      l10n.seatsRequiredSummary(seatCount),
      l10n.infantsCount(infantCount),
    );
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

    return MultiBlocListener(
      listeners: <BlocListener<dynamic, dynamic>>[
        BlocListener<SearchBloc, SearchState>(
          listenWhen: (SearchState prev, SearchState curr) =>
              curr.validationError != null &&
              prev.validationError != curr.validationError,
          listener: (BuildContext context, SearchState state) {
            if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
              return;
            }
            final error = state.validationError;
            if (error == null) {
              return;
            }
            final message = switch (error) {
              SearchValidationError.sameOriginDestination =>
                l10n.sameOriginDestinationError,
              SearchValidationError.pastDate => l10n.pastDateError,
              SearchValidationError.invalidPassengers =>
                l10n.invalidPassengersError,
            };
            _showSnack(context, message);
            context.read<SearchBloc>().add(const SearchValidationCleared());
          },
        ),
        BlocListener<SearchBloc, SearchState>(
          listenWhen: (SearchState prev, SearchState curr) =>
              curr.submittedCriteria != null &&
              prev.submittedCriteria != curr.submittedCriteria,
          listener: (BuildContext context, SearchState state) {
            if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
              return;
            }
            final criteria = state.submittedCriteria;
            if (criteria == null) {
              return;
            }
            context.read<SearchBloc>().add(const SearchNavigationHandled());
            context.push(RoutePath.searchResults, extra: criteria);
          },
        ),
      ],
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (!isDark)
              Image.asset(
                AppAssets.searchBackground,
                key: const Key('search_buses_background'),
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
            SafeArea(
              child: BlocBuilder<SearchBloc, SearchState>(
                builder: (BuildContext context, SearchState state) {
                  if (state.status == SearchStatus.initial ||
                      state.status == SearchStatus.loading) {
                    return Center(
                      child: CircularProgressIndicator(
                        color: colorScheme.primary,
                      ),
                    );
                  }

                  if (state.status == SearchStatus.failure) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              l10n.errorGeneric,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: headingColor,
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            AppSpacing.verticalLg,
                            ElevatedButton(
                              onPressed: () => context.read<SearchBloc>().add(
                                SearchStarted(languageCode: localeCode),
                              ),
                              child: Text(l10n.retry),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final dateText = state.journeyDate != null
                      ? DateFormat(
                          'EEE, MMM d, y',
                          localeCode,
                        ).format(state.journeyDate!)
                      : '';
                  final passengerText = _formatPassengerSummary(l10n, state);

                  return LayoutBuilder(
                    builder: (BuildContext context, BoxConstraints constraints) {
                      return SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: IntrinsicHeight(
                            child: Column(
                              children: <Widget>[
                                // Top Header Bar
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 10.w,
                                    vertical: 6.h,
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      IconButton(
                                        key: const Key(
                                          'search_buses_back_button',
                                        ),
                                        onPressed: () => _handleBack(context),
                                        icon: Icon(
                                          Icons.arrow_back_ios_new_rounded,
                                          size: 22.sp,
                                          color: headingColor,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          l10n.searchBuses,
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
                                      IconButton(
                                        key: const Key(
                                          'search_buses_filter_button',
                                        ),
                                        onPressed: () => _showSnack(
                                          context,
                                          l10n.searchSubScreenPendingNotice,
                                        ),
                                        icon: Icon(
                                          Icons.tune_rounded,
                                          size: 24.sp,
                                          color: headingColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                AppSpacing.verticalSm,
                                // Search Criteria Card
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 20.w,
                                  ),
                                  child: _SearchCriteriaCard(
                                    fromValue:
                                        state.originStop?.name ??
                                        l10n.selectOriginTitle,
                                    toValue:
                                        state.destinationStop?.name ??
                                        l10n.selectDestinationTitle,
                                    dateValue: dateText,
                                    passengersValue: passengerText,
                                    onFromTap: () => _openSelectLocation(
                                      context,
                                      state,
                                      SelectLocationField.from,
                                    ),
                                    onToTap: () => _openSelectLocation(
                                      context,
                                      state,
                                      SelectLocationField.to,
                                    ),
                                    onDateTap: () =>
                                        _openSelectDate(context, state),
                                    onPassengersTap: () =>
                                        _openPassengers(context, state),
                                  ),
                                ),
                                SizedBox(height: 20.h),
                                // Primary Search CTA Button
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 20.w,
                                  ),
                                  child: SizedBox(
                                    width: double.infinity,
                                    height: 54.h,
                                    child: ElevatedButton(
                                      key: const Key(
                                        'search_buses_submit_button',
                                      ),
                                      onPressed: () => context
                                          .read<SearchBloc>()
                                          .add(const SearchSubmitted()),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isDark
                                            ? colorScheme.primary
                                            : AppColors.onboardingButtonNavy,
                                        foregroundColor: AppColors.white,
                                        elevation: 0,
                                        shape: const StadiumBorder(),
                                      ),
                                      child: Text(
                                        l10n.searchBuses,
                                        style: TextStyle(
                                          fontSize: 17.sp,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: 10.h),
                                // Supplied Bus Illustration (edge-to-edge in Light Mode,
                                // muted framed presentation in Dark Mode)
                                Expanded(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: 150.h,
                                      maxHeight: 230.h,
                                    ),
                                    child: isDark
                                        ? Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 20.w,
                                            ),
                                            child: Container(
                                              key: const Key(
                                                'search_buses_illustration_dark_frame',
                                              ),
                                              width: double.infinity,
                                              decoration: BoxDecoration(
                                                color: colorScheme.surface,
                                                borderRadius:
                                                    BorderRadius.circular(20.r),
                                                border: Border.all(
                                                  color: colorScheme.outline,
                                                ),
                                              ),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(19.r),
                                                child: ColorFiltered(
                                                  colorFilter:
                                                      const ColorFilter.mode(
                                                        AppColors.darkTextMuted,
                                                        BlendMode.modulate,
                                                      ),
                                                  child: Image.asset(
                                                    AppAssets
                                                        .searchBusIllustration,
                                                    key: const Key(
                                                      'search_buses_illustration',
                                                    ),
                                                    width: double.infinity,
                                                    fit: BoxFit.cover,
                                                    alignment:
                                                        Alignment.bottomCenter,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          )
                                        : SizedBox(
                                            width: double.infinity,
                                            child: ShaderMask(
                                              shaderCallback: (Rect bounds) {
                                                return const LinearGradient(
                                                  begin: Alignment.topCenter,
                                                  end: Alignment.bottomCenter,
                                                  colors: <Color>[
                                                    Colors.transparent,
                                                    Colors.black,
                                                  ],
                                                  stops: <double>[0.0, 0.22],
                                                ).createShader(bounds);
                                              },
                                              blendMode: BlendMode.dstIn,
                                              child: Image.asset(
                                                AppAssets.searchBusIllustration,
                                                key: const Key(
                                                  'search_buses_illustration',
                                                ),
                                                width: double.infinity,
                                                fit: BoxFit.cover,
                                                alignment:
                                                    Alignment.bottomCenter,
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                                SizedBox(height: 12.h),
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 24.w,
                                  ),
                                  child: Text(
                                    l10n.searchTagline,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: headingColor,
                                      fontSize: 25.sp,
                                      fontWeight: FontWeight.w800,
                                      height: 1.15,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                ),
                                SizedBox(height: 36.h),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchCriteriaCard extends StatelessWidget {
  const _SearchCriteriaCard({
    required this.fromValue,
    required this.toValue,
    required this.dateValue,
    required this.passengersValue,
    required this.onFromTap,
    required this.onToTap,
    required this.onDateTap,
    required this.onPassengersTap,
  });

  final String fromValue;
  final String toValue;
  final String dateValue;
  final String passengersValue;
  final VoidCallback onFromTap;
  final VoidCallback onToTap;
  final VoidCallback onDateTap;
  final VoidCallback onPassengersTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? theme.colorScheme.surface : AppColors.white;
    final dividerColor = isDark
        ? theme.colorScheme.outline
        : AppColors.homeSurfaceBorder;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: dividerColor),
        boxShadow: isDark
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: AppColors.onboardingHeadingNavy.withValues(
                    alpha: 0.06,
                  ),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Column(
        children: <Widget>[
          _SearchFieldRow(
            rowKey: const Key('search_from_field'),
            icon: Icons.location_on_rounded,
            label: l10n.fromLabel,
            value: fromValue,
            onTap: onFromTap,
          ),
          Divider(color: dividerColor, height: 1),
          _SearchFieldRow(
            rowKey: const Key('search_to_field'),
            icon: Icons.location_on_rounded,
            label: l10n.toLabel,
            value: toValue,
            onTap: onToTap,
          ),
          Divider(color: dividerColor, height: 1),
          _SearchFieldRow(
            rowKey: const Key('search_date_field'),
            icon: Icons.calendar_today_rounded,
            label: l10n.dateLabel,
            value: dateValue,
            onTap: onDateTap,
          ),
          Divider(color: dividerColor, height: 1),
          _SearchFieldRow(
            rowKey: const Key('search_passengers_field'),
            icon: Icons.person_outline_rounded,
            label: l10n.passengersLabel,
            value: passengersValue,
            onTap: onPassengersTap,
          ),
        ],
      ),
    );
  }
}

class _SearchFieldRow extends StatelessWidget {
  const _SearchFieldRow({
    required this.rowKey,
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final Key rowKey;
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final labelColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.homeTextMuted;
    final valueColor = isDark
        ? theme.colorScheme.onSurface
        : AppColors.onboardingHeadingNavy;
    final iconBg = isDark
        ? theme.colorScheme.primaryContainer
        : AppColors.homeIconBgBlue;
    final iconColor = isDark
        ? theme.colorScheme.onPrimaryContainer
        : AppColors.primary;

    return InkWell(
      key: rowKey,
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 4.w),
        child: Row(
          children: <Widget>[
            Container(
              width: 38.w,
              height: 38.w,
              decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
              child: Icon(icon, color: iconColor, size: 20.sp),
            ),
            AppSpacing.horizontalMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(
                      color: labelColor,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: labelColor, size: 22.sp),
          ],
        ),
      ),
    );
  }
}
