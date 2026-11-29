import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_date_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_date_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/select_date_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Dedicated calendar date-selection screen recreated from
/// `references/search/select_date.jpg`.
class SelectDatePage extends StatelessWidget {
  const SelectDatePage({super.key, this.initialDate});

  final DateTime? initialDate;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SelectDateBloc>(
      create: (_) =>
          getIt<SelectDateBloc>()
            ..add(SelectDateStarted(initialDate: initialDate)),
      child: const _SelectDateView(),
    );
  }
}

class _SelectDateView extends StatelessWidget {
  const _SelectDateView();

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybeOf(context)?.maybePop();
    }
  }

  void _handleConfirm(BuildContext context, DateTime selectedDate) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(selectedDate);
    } else {
      Navigator.of(context).maybePop(selectedDate);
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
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
                key: const Key('select_date_background'),
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
            SafeArea(
              child: BlocBuilder<SelectDateBloc, SelectDateState>(
                builder: (BuildContext context, SelectDateState state) {
                  return LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                          return SingleChildScrollView(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: constraints.maxHeight,
                              ),
                              child: IntrinsicHeight(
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
                                            key: const Key(
                                              'select_date_back_button',
                                            ),
                                            onPressed: () =>
                                                _handleBack(context),
                                            icon: Icon(
                                              Icons.arrow_back_ios_new_rounded,
                                              size: 22.sp,
                                              color: headingColor,
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              l10n.selectDateTitle,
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
                                    AppSpacing.verticalMd,
                                    // Calendar Card
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 20.w,
                                      ),
                                      child: _CalendarCard(
                                        state: state,
                                        localeCode: localeCode,
                                      ),
                                    ),
                                    const Spacer(),
                                    AppSpacing.verticalXl,
                                    // Bottom Confirm CTA
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 20.w,
                                      ),
                                      child: SizedBox(
                                        width: double.infinity,
                                        height: 54.h,
                                        child: ElevatedButton(
                                          key: const Key(
                                            'select_date_confirm_button',
                                          ),
                                          onPressed: () => _handleConfirm(
                                            context,
                                            state.selectedDate,
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: isDark
                                                ? colorScheme.primary
                                                : AppColors
                                                      .onboardingButtonNavy,
                                            foregroundColor: AppColors.white,
                                            elevation: 0,
                                            shape: const StadiumBorder(),
                                          ),
                                          child: Text(
                                            l10n.confirm,
                                            style: TextStyle(
                                              fontSize: 17.sp,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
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

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({required this.state, required this.localeCode});

  final SelectDateState state;
  final String localeCode;

  List<DateTime> _buildGridDays(DateTime month) {
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final leadingDays = firstOfMonth.weekday % 7; // Sunday = 0 .. Saturday = 6
    final startDate = firstOfMonth.subtract(Duration(days: leadingDays));
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final totalCells = ((leadingDays + daysInMonth) <= 35) ? 35 : 42;
    return List<DateTime>.generate(
      totalCells,
      (int i) => DateTime(startDate.year, startDate.month, startDate.day + i),
    );
  }

  List<String> _weekdayLabels() {
    // 2025-04-20 is a Sunday.
    final sunday = DateTime(2025, 4, 20);
    final fmt = DateFormat.E(localeCode);
    return List<String>.generate(
      7,
      (int i) => fmt.format(sunday.add(Duration(days: i))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark
        ? colorScheme.surfaceContainerHighest
        : AppColors.white;
    final borderColor = isDark
        ? colorScheme.outlineVariant
        : AppColors.homeSurfaceBorder;
    final headingColor = isDark
        ? colorScheme.onSurface
        : AppColors.onboardingHeadingNavy;
    final mutedColor = isDark
        ? colorScheme.onSurfaceVariant
        : AppColors.homeTextMuted;

    final monthTitle = DateFormat(
      'MMMM yyyy',
      localeCode,
    ).format(state.displayedMonth);
    final weekdays = _weekdayLabels();
    final gridDays = _buildGridDays(state.displayedMonth);
    final numberFormat = NumberFormat('#', localeCode);

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 18.h),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: borderColor),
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
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Month Navigation Row
          Row(
            children: <Widget>[
              IconButton(
                key: const Key('select_date_prev_month_button'),
                onPressed: state.canGoPreviousMonth
                    ? () => context.read<SelectDateBloc>().add(
                        const SelectDatePreviousMonthRequested(),
                      )
                    : null,
                icon: Icon(
                  Icons.chevron_left_rounded,
                  size: 26.sp,
                  color: state.canGoPreviousMonth
                      ? headingColor
                      : mutedColor.withValues(alpha: 0.4),
                ),
              ),
              Expanded(
                child: Text(
                  monthTitle,
                  key: const Key('select_date_month_title'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: headingColor,
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                key: const Key('select_date_next_month_button'),
                onPressed: () => context.read<SelectDateBloc>().add(
                  const SelectDateNextMonthRequested(),
                ),
                icon: Icon(
                  Icons.chevron_right_rounded,
                  size: 26.sp,
                  color: headingColor,
                ),
              ),
            ],
          ),
          AppSpacing.verticalSm,
          // Weekday Labels
          Row(
            children: <Widget>[
              for (final label in weekdays)
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 12.5.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          AppSpacing.verticalSm,
          // Calendar Grid
          for (var weekStart = 0; weekStart < gridDays.length; weekStart += 7)
            Padding(
              padding: EdgeInsets.only(bottom: 6.h),
              child: Row(
                children: <Widget>[
                  for (var offset = 0; offset < 7; offset++)
                    Expanded(
                      child: Builder(
                        builder: (BuildContext context) {
                          final day = gridDays[weekStart + offset];
                          final isCurrentMonth =
                              day.month == state.displayedMonth.month &&
                              day.year == state.displayedMonth.year;
                          final isPast = day.isBefore(state.minDate);
                          final isSelected =
                              day.year == state.selectedDate.year &&
                              day.month == state.selectedDate.month &&
                              day.day == state.selectedDate.day;
                          final isEnabled = isCurrentMonth && !isPast;

                          final textColor = isSelected
                              ? AppColors.white
                              : (isEnabled
                                    ? headingColor
                                    : mutedColor.withValues(alpha: 0.45));

                          return Center(
                            child: InkWell(
                              key: isCurrentMonth
                                  ? Key(
                                      'calendar_day_${day.year}_${day.month}_${day.day}',
                                    )
                                  : null,
                              onTap: isEnabled
                                  ? () => context.read<SelectDateBloc>().add(
                                      SelectDateDaySelected(day),
                                    )
                                  : null,
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 38.w,
                                height: 38.w,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected
                                      ? (isDark
                                            ? colorScheme.primary
                                            : AppColors.secondary)
                                      : Colors.transparent,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  numberFormat.format(day.day),
                                  style: TextStyle(
                                    color: textColor,
                                    fontSize: 15.sp,
                                    fontWeight: isSelected || isEnabled
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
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
