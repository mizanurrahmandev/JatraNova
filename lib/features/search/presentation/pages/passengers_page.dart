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
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/presentation/bloc/passengers_bloc.dart';
import 'package:jatra_nova/features/search/presentation/bloc/passengers_event.dart';
import 'package:jatra_nova/features/search/presentation/bloc/passengers_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Dedicated passenger breakdown screen recreated from
/// `references/search/passenger.jpg`.
class PassengersPage extends StatelessWidget {
  const PassengersPage({
    super.key,
    this.initialBreakdown = const PassengerBreakdown(),
  });

  final PassengerBreakdown initialBreakdown;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PassengersBloc>(
      create: (_) =>
          getIt<PassengersBloc>()..add(PassengersStarted(initialBreakdown)),
      child: const _PassengersView(),
    );
  }
}

class _PassengersView extends StatelessWidget {
  const _PassengersView();

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybeOf(context)?.maybePop();
    }
  }

  void _handleApply(BuildContext context, PassengerBreakdown breakdown) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(breakdown);
    } else {
      Navigator.of(context).maybePop(breakdown);
    }
  }

  String _formatBreakdownSummary(AppLocalizations l10n, PassengerBreakdown b) {
    final parts = <String>[
      l10n.adultsCount(b.adults),
      if (b.children > 0) l10n.childrenCount(b.children),
      if (b.infants > 0) l10n.infantsCount(b.infants),
    ];
    final seatsText = l10n.seatsRequiredSummary(b.seatCount);
    return '${parts.join(' • ')} ($seatsText)';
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
                key: const Key('passengers_background'),
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
            SafeArea(
              child: BlocBuilder<PassengersBloc, PassengersState>(
                builder: (BuildContext context, PassengersState state) {
                  final b = state.breakdown;
                  final numFmt = NumberFormat('#', localeCode);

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
                                          'passengers_back_button',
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
                                          l10n.passengersLabel,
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
                                // Counter Card
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 20.w,
                                  ),
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 16.w,
                                      vertical: 8.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      borderRadius: BorderRadius.circular(24.r),
                                      border: Border.all(color: borderColor),
                                      boxShadow: isDark
                                          ? null
                                          : <BoxShadow>[
                                              BoxShadow(
                                                color: AppColors
                                                    .onboardingHeadingNavy
                                                    .withValues(alpha: 0.06),
                                                blurRadius: 18,
                                                offset: const Offset(0, 8),
                                              ),
                                            ],
                                    ),
                                    child: Column(
                                      children: <Widget>[
                                        _PassengerCounterRow(
                                          icon: Icons.person_rounded,
                                          title: l10n.adultsLabel,
                                          subtitle: l10n.adultsAgeRange,
                                          countText: numFmt.format(b.adults),
                                          countKey: const Key(
                                            'adults_count_text',
                                          ),
                                          minusKey: const Key(
                                            'adults_minus_button',
                                          ),
                                          plusKey: const Key(
                                            'adults_plus_button',
                                          ),
                                          onMinus: state.canDecrementAdults
                                              ? () => context
                                                    .read<PassengersBloc>()
                                                    .add(
                                                      const PassengersAdultsDecremented(),
                                                    )
                                              : null,
                                          onPlus: state.canIncrementAdults
                                              ? () => context
                                                    .read<PassengersBloc>()
                                                    .add(
                                                      const PassengersAdultsIncremented(),
                                                    )
                                              : null,
                                        ),
                                        Divider(color: borderColor, height: 1),
                                        _PassengerCounterRow(
                                          icon: Icons.boy_rounded,
                                          title: l10n.childrenLabel,
                                          subtitle: l10n.childrenAgeRange,
                                          countText: numFmt.format(b.children),
                                          countKey: const Key(
                                            'children_count_text',
                                          ),
                                          minusKey: const Key(
                                            'children_minus_button',
                                          ),
                                          plusKey: const Key(
                                            'children_plus_button',
                                          ),
                                          onMinus: state.canDecrementChildren
                                              ? () => context
                                                    .read<PassengersBloc>()
                                                    .add(
                                                      const PassengersChildrenDecremented(),
                                                    )
                                              : null,
                                          onPlus: state.canIncrementChildren
                                              ? () => context
                                                    .read<PassengersBloc>()
                                                    .add(
                                                      const PassengersChildrenIncremented(),
                                                    )
                                              : null,
                                        ),
                                        Divider(color: borderColor, height: 1),
                                        _PassengerCounterRow(
                                          icon: Icons.child_care_rounded,
                                          title: l10n.infantsLabel,
                                          subtitle: l10n.infantsAgeRange,
                                          countText: numFmt.format(b.infants),
                                          countKey: const Key(
                                            'infants_count_text',
                                          ),
                                          minusKey: const Key(
                                            'infants_minus_button',
                                          ),
                                          plusKey: const Key(
                                            'infants_plus_button',
                                          ),
                                          onMinus: state.canDecrementInfants
                                              ? () => context
                                                    .read<PassengersBloc>()
                                                    .add(
                                                      const PassengersInfantsDecremented(),
                                                    )
                                              : null,
                                          onPlus: state.canIncrementInfants
                                              ? () => context
                                                    .read<PassengersBloc>()
                                                    .add(
                                                      const PassengersInfantsIncremented(),
                                                    )
                                              : null,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                AppSpacing.verticalLg,
                                // Breakdown & Limit Feedback Card
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 20.w,
                                  ),
                                  child: Container(
                                    width: double.infinity,
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 16.w,
                                      vertical: 14.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cardBg.withValues(alpha: 0.92),
                                      borderRadius: BorderRadius.circular(18.r),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          _formatBreakdownSummary(l10n, b),
                                          key: const Key(
                                            'passengers_summary_text',
                                          ),
                                          style: TextStyle(
                                            color: headingColor,
                                            fontSize: 15.sp,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        if (state.isSeatLimitReached ||
                                            state.isInfantLimitReached) ...<
                                          Widget
                                        >[
                                          AppSpacing.verticalXs,
                                          Text(
                                            state.isSeatLimitReached
                                                ? l10n.maxSeatsLimitNote
                                                : l10n.infantsLimitNote,
                                            key: const Key(
                                              'passengers_limit_feedback_text',
                                            ),
                                            style: TextStyle(
                                              color: mutedColor,
                                              fontSize: 12.5.sp,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                AppSpacing.verticalXl,
                                // Apply CTA Button
                                Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 20.w,
                                  ),
                                  child: SizedBox(
                                    width: double.infinity,
                                    height: 54.h,
                                    child: ElevatedButton(
                                      key: const Key('passengers_apply_button'),
                                      onPressed: b.isValid
                                          ? () => _handleApply(context, b)
                                          : null,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isDark
                                            ? colorScheme.primary
                                            : AppColors.onboardingButtonNavy,
                                        foregroundColor: AppColors.white,
                                        elevation: 0,
                                        shape: const StadiumBorder(),
                                      ),
                                      child: Text(
                                        l10n.apply,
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

class _PassengerCounterRow extends StatelessWidget {
  const _PassengerCounterRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.countText,
    required this.countKey,
    required this.minusKey,
    required this.plusKey,
    required this.onMinus,
    required this.onPlus,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String countText;
  final Key countKey;
  final Key minusKey;
  final Key plusKey;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final headingColor = isDark
        ? colorScheme.onSurface
        : AppColors.onboardingHeadingNavy;
    final mutedColor = isDark
        ? colorScheme.onSurfaceVariant
        : AppColors.homeTextMuted;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: 16.h),
      child: Row(
        children: <Widget>[
          Icon(icon, color: headingColor, size: 26.sp),
          AppSpacing.horizontalMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    color: headingColor,
                    fontSize: 17.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.horizontalSm,
          _CircleCounterButton(
            buttonKey: minusKey,
            icon: Icons.remove_rounded,
            onTap: onMinus,
          ),
          SizedBox(
            width: 34.w,
            child: Text(
              countText,
              key: countKey,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: headingColor,
                fontSize: 18.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _CircleCounterButton(
            buttonKey: plusKey,
            icon: Icons.add_rounded,
            onTap: onPlus,
          ),
        ],
      ),
    );
  }
}

class _CircleCounterButton extends StatelessWidget {
  const _CircleCounterButton({
    required this.buttonKey,
    required this.icon,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final activeColor = AppColors.secondary;
    final disabledColor = AppColors.homeTextMuted.withValues(alpha: 0.35);

    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 34.w,
          height: 34.w,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: enabled ? activeColor : disabledColor,
              width: 1.4,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 19.sp,
            color: enabled ? activeColor : disabledColor,
          ),
        ),
      ),
    );
  }
}
