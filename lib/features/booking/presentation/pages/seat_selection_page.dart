import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/core/widgets/profile_menu_card.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/seat_selection_state.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Seat Selection screen powered by the Hybrid Seat Layout Engine and
/// Phase 2.4A atomic lazy-expiring seat hold use cases.
class SeatSelectionPage extends StatelessWidget {
  const SeatSelectionPage({super.key, required this.args});

  final SeatSelectionArgs args;

  @override
  Widget build(BuildContext context) {
    final languageCode = context.read<LocaleBloc>().state.locale.languageCode;
    return BlocProvider<SeatSelectionBloc>(
      create: (_) => getIt<SeatSelectionBloc>()
        ..add(
          SeatSelectionStarted(
            isConnecting: args.isConnecting,
            leg1TripId: args.leg1TripId,
            leg2TripId: args.leg2TripId,
            requiredSeatCount: args.requiredSeatCount,
            infantCount: args.infantCount,
            languageCode: languageCode,
          ),
        ),
      child: _SeatSelectionView(args: args),
    );
  }
}

class _SeatSelectionView extends StatelessWidget {
  const _SeatSelectionView({required this.args});

  final SeatSelectionArgs args;

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybeOf(context)?.maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final localeCode = context.watch<LocaleBloc>().state.locale.languageCode;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.seatSelectionTitle),
        leading: IconButton(
          key: const Key('seat_selection_back_button'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => _navigateBack(context),
        ),
        actions: <Widget>[
          BlocBuilder<SeatSelectionBloc, SeatSelectionState>(
            builder: (BuildContext context, SeatSelectionState state) {
              if (state.isInitialLoading) {
                return const SizedBox.shrink();
              }
              return IconButton(
                key: const Key('seat_selection_refresh_button'),
                tooltip: l10n.refreshSeatsTooltip,
                onPressed: state.isSubmitting || state.isRefreshing
                    ? null
                    : () => context.read<SeatSelectionBloc>().add(
                        const SeatSelectionRefreshRequested(),
                      ),
                icon: const Icon(Icons.refresh_rounded),
              );
            },
          ),
        ],
      ),
      body: BlocBuilder<SeatSelectionBloc, SeatSelectionState>(
        builder: (BuildContext context, SeatSelectionState state) {
          if (state.isInitialLoading) {
            return const LoadingView(key: Key('seat_selection_loading_view'));
          }

          if (state.status == SeatSelectionStatus.failure ||
              state.leg1Layout == null) {
            return ErrorView(
              key: const Key('seat_selection_error_view'),
              failureType: state.fatalFailure?.type ?? FailureType.database,
              message: BookingL10nMapper.resolveFailureMessage(
                l10n,
                state.fatalFailure,
              ),
              onRetry: () => context.read<SeatSelectionBloc>().add(
                SeatSelectionStarted(
                  isConnecting: args.isConnecting,
                  leg1TripId: args.leg1TripId,
                  leg2TripId: args.leg2TripId,
                  requiredSeatCount: args.requiredSeatCount,
                  infantCount: args.infantCount,
                  languageCode: localeCode,
                ),
              ),
            );
          }

          final activeLegIndex = state.isConnecting ? state.activeLegIndex : 0;
          final activeTrip = activeLegIndex == 0
              ? state.leg1Trip!
              : state.leg2Trip!;
          final activeLayout = activeLegIndex == 0
              ? state.leg1Layout!
              : state.leg2Layout!;
          final activeSeatByCode = activeLegIndex == 0
              ? state.leg1SeatByCode
              : state.leg2SeatByCode;
          final activeSelectedIds =
              (activeLegIndex == 0
                      ? state.selectedLeg1SeatIds
                      : state.selectedLeg2SeatIds)
                  .toSet();
          final activeDeckIndex = activeLegIndex == 0
              ? state.leg1ActiveDeckIndex
              : state.leg2ActiveDeckIndex;

          final String? noticeMessage = _resolveNoticeText(l10n, state);
          final bool isErrorBanner =
              state.bannerFailure != null ||
              state.inlineNoticeCode == 'hold_expired' ||
              state.inlineNoticeCode == 'seat_count_exceeded' ||
              state.inlineNoticeCode == 'seat_selection_incomplete';

          return Column(
            children: <Widget>[
              if (state.isRefreshing)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(AppSpacing.lg.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ProfileMenuCard(
                        padding: EdgeInsets.all(AppSpacing.md.w),
                        children: <Widget>[
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                state.isConnecting
                                    ? '${state.leg1Trip!.origin.cityName} → ${state.leg2Trip!.destination.cityName}'
                                    : '${state.leg1Trip!.origin.cityName} → ${state.leg1Trip!.destination.cityName}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                activeTrip.busName,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                              AppSpacing.verticalSm,
                              Wrap(
                                spacing: AppSpacing.sm.w,
                                runSpacing: AppSpacing.xs.h,
                                children: <Widget>[
                                  _SummaryChip(
                                    label: l10n.selectSeatsPrompt(
                                      state.requiredSeatCount,
                                    ),
                                    bg: colorScheme.primaryContainer,
                                    fg: colorScheme.primary,
                                  ),
                                  if (state.infantCount > 0)
                                    _SummaryChip(
                                      key: const Key(
                                        'seat_selection_infants_badge',
                                      ),
                                      label: l10n.infantsCount(
                                        state.infantCount,
                                      ),
                                      bg: isDark
                                          ? AppColors.darkSurfaceSecondary
                                          : AppColors.lightSurfaceSecondary,
                                      fg: colorScheme.onSurfaceVariant,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (state.hasActiveHold) ...<Widget>[
                        AppSpacing.verticalMd,
                        Container(
                          key: const Key('seat_selection_hold_timer_banner'),
                          padding: EdgeInsets.symmetric(
                            horizontal: AppSpacing.md.w,
                            vertical: AppSpacing.sm.h,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.successSurfaceDark
                                : AppColors.successSurfaceLight,
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(color: AppColors.accent),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.timer_outlined,
                                size: 20.sp,
                                color: isDark
                                    ? AppColors.accent
                                    : AppColors.primary,
                              ),
                              AppSpacing.horizontalSm,
                              Expanded(
                                child: Text(
                                  l10n.holdTimerActiveLabel(
                                    BookingL10nMapper.formatCountdown(
                                      state.remainingHoldSeconds,
                                      localeCode,
                                    ),
                                  ),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.onboardingHeadingNavy,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (state.status == SeatSelectionStatus.holdConfirmed &&
                          state.hasActiveHold) ...<Widget>[
                        AppSpacing.verticalSm,
                        Container(
                          key: const Key(
                            'seat_selection_hold_confirmed_banner',
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: AppSpacing.md.w,
                            vertical: AppSpacing.sm.h,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkNavSelectedPill
                                : AppColors.homeIconBgBlue,
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(
                              color: AppColors.secondary.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 20.sp,
                                color: AppColors.secondary,
                              ),
                              AppSpacing.horizontalSm,
                              Expanded(
                                child: Text(
                                  l10n.holdAcquiredPassengerPendingNotice,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (noticeMessage != null) ...<Widget>[
                        AppSpacing.verticalMd,
                        Container(
                          key: const Key('seat_selection_notice_banner'),
                          padding: EdgeInsets.symmetric(
                            horizontal: AppSpacing.md.w,
                            vertical: AppSpacing.sm.h,
                          ),
                          decoration: BoxDecoration(
                            color: isErrorBanner
                                ? (isDark
                                      ? AppColors.destructiveSurfaceDark
                                      : AppColors.destructiveSurfaceLight)
                                : (isDark
                                      ? AppColors.darkSurfaceSecondary
                                      : AppColors.lightSurfaceSecondary),
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(
                              color: isErrorBanner
                                  ? colorScheme.error.withValues(alpha: 0.45)
                                  : colorScheme.outlineVariant,
                            ),
                          ),
                          child: Text(
                            noticeMessage,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: isErrorBanner
                                  ? colorScheme.error
                                  : colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      if (state.isConnecting) ...<Widget>[
                        AppSpacing.verticalMd,
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _LegTabButton(
                                key: const Key('seat_selection_leg1_tab'),
                                label:
                                    '${l10n.legLabel(1)} (${state.selectedLeg1SeatIds.length}/${state.requiredSeatCount})',
                                subtitle:
                                    '${state.leg1Trip!.origin.cityName} → ${state.leg1Trip!.destination.cityName}',
                                selected: activeLegIndex == 0,
                                onTap: () => context
                                    .read<SeatSelectionBloc>()
                                    .add(const SeatSelectionLegSwitched(0)),
                              ),
                            ),
                            AppSpacing.horizontalSm,
                            Expanded(
                              child: _LegTabButton(
                                key: const Key('seat_selection_leg2_tab'),
                                label:
                                    '${l10n.legLabel(2)} (${state.selectedLeg2SeatIds.length}/${state.requiredSeatCount})',
                                subtitle:
                                    '${state.leg2Trip!.origin.cityName} → ${state.leg2Trip!.destination.cityName}',
                                selected: activeLegIndex == 1,
                                onTap: () => context
                                    .read<SeatSelectionBloc>()
                                    .add(const SeatSelectionLegSwitched(1)),
                              ),
                            ),
                          ],
                        ),
                      ],
                      AppSpacing.verticalMd,
                      const _SeatLegendBar(),
                      AppSpacing.verticalMd,
                      ProfileMenuCard(
                        padding: EdgeInsets.all(AppSpacing.md.w),
                        children: <Widget>[
                          BusLayoutRendererFactory.forLayout(
                            activeLayout,
                          ).buildLayout(
                            context,
                            BusLayoutRenderRequest(
                              layout: activeLayout,
                              seatByCode: activeSeatByCode,
                              selectedSeatIds: activeSelectedIds,
                              activeDeckIndex: activeDeckIndex,
                              isInteractive: !state.isSubmitting,
                              onDeckChanged: (int deckIdx) =>
                                  context.read<SeatSelectionBloc>().add(
                                    SeatSelectionDeckSwitched(
                                      legIndex: activeLegIndex,
                                      deckIndex: deckIdx,
                                    ),
                                  ),
                              onSeatTap: (TripSeatEntity seat) =>
                                  context.read<SeatSelectionBloc>().add(
                                    SeatSelectionSeatToggled(
                                      legIndex: activeLegIndex,
                                      seatId: seat.id,
                                    ),
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              _SeatSelectionBottomBar(
                state: state,
                localeCode: localeCode,
                l10n: l10n,
              ),
            ],
          );
        },
      ),
    );
  }

  String? _resolveNoticeText(AppLocalizations l10n, SeatSelectionState state) {
    if (state.bannerFailure != null) {
      return BookingL10nMapper.resolveFailureMessage(l10n, state.bannerFailure);
    }
    if (state.inlineNoticeCode == 'seat_count_exceeded') {
      return l10n.seatSelectionCountExceededError(state.requiredSeatCount);
    }
    if (state.inlineNoticeCode == 'seat_selection_incomplete') {
      return l10n.seatSelectionIncompleteError;
    }
    if (state.inlineNoticeCode == 'hold_expired') {
      return l10n.errorHoldExpired;
    }
    if (state.holdReleasedNotice) {
      return l10n.seatHoldReleasedMessage;
    }
    return null;
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999.r),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _LegTabButton extends StatelessWidget {
  const _LegTabButton({
    super.key,
    required this.label,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: selected
          ? AppColors.connectingAccent
          : (isDark ? AppColors.darkSurface : AppColors.white),
      borderRadius: BorderRadius.circular(14.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.md.w,
            vertical: AppSpacing.sm.h,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(
              color: selected
                  ? AppColors.connectingAccent
                  : colorScheme.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: selected ? AppColors.white : colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: selected
                      ? AppColors.white.withValues(alpha: 0.9)
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeatLegendBar extends StatelessWidget {
  const _SeatLegendBar();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;

    return Wrap(
      spacing: AppSpacing.md.w,
      runSpacing: AppSpacing.xs.h,
      children: <Widget>[
        _LegendItem(
          label: l10n.legendAvailable,
          color: isDark ? AppColors.darkSurface : AppColors.white,
          borderColor: AppColors.secondary.withValues(alpha: 0.65),
        ),
        _LegendItem(
          label: l10n.legendSelected,
          color: AppColors.primary,
          borderColor: AppColors.accent,
        ),
        _LegendItem(
          label: l10n.legendHeldBySelf,
          color: isDark
              ? AppColors.darkNavSelectedPill
              : AppColors.homeIconBgTeal,
          borderColor: AppColors.accent,
        ),
        _LegendItem(
          label: l10n.legendHeldByOther,
          color: isDark
              ? AppColors.warningSurfaceDark
              : AppColors.warningSurfaceLight,
          borderColor: AppColors.warning,
        ),
        _LegendItem(
          label: l10n.legendBooked,
          color: isDark
              ? AppColors.destructiveSurfaceDark
              : AppColors.destructiveSurfaceLight,
          borderColor: AppColors.error,
        ),
        _LegendItem(
          label: l10n.legendBlocked,
          color: isDark
              ? AppColors.darkSurfaceSecondary
              : AppColors.languageCardUnselectedBorder,
          borderColor: colorScheme.outlineVariant,
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.label,
    required this.color,
    required this.borderColor,
  });

  final String label;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 14.r,
          height: 14.r,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4.r),
            border: Border.all(color: borderColor, width: 1.3),
          ),
        ),
        SizedBox(width: 5.w),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _SeatSelectionBottomBar extends StatelessWidget {
  const _SeatSelectionBottomBar({
    required this.state,
    required this.localeCode,
    required this.l10n,
  });

  final SeatSelectionState state;
  final String localeCode;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final leg1Labels = state.selectedSeatNumbersForLeg(0);
    final leg2Labels = state.selectedSeatNumbersForLeg(1);

    final String selectedSummary;
    if (!state.isConnecting) {
      selectedSummary = leg1Labels.isEmpty
          ? l10n.noSeatsSelectedYet
          : leg1Labels.join(', ');
    } else {
      final l1Text = leg1Labels.isEmpty ? '-' : leg1Labels.join(', ');
      final l2Text = leg2Labels.isEmpty ? '-' : leg2Labels.join(', ');
      selectedSummary =
          '${l10n.legLabel(1)}: $l1Text  •  ${l10n.legLabel(2)}: $l2Text';
    }

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg.w,
        AppSpacing.md.h,
        AppSpacing.lg.w,
        AppSpacing.lg.h,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.selectedSeatsLabel,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        selectedSummary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.horizontalSm,
                Text(
                  BookingL10nMapper.formatBdt(
                    state.estimatedTotalFareMinor,
                    localeCode,
                  ),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
            AppSpacing.verticalMd,
            AppPrimaryButton(
              key: const Key('seat_selection_confirm_hold_button'),
              label: l10n.confirmSeatsHoldButton,
              leadingIcon: Icons.lock_clock_outlined,
              isLoading: state.isSubmitting,
              onPressed: state.isSelectionComplete && !state.isSubmitting
                  ? () => context.read<SeatSelectionBloc>().add(
                      const SeatSelectionConfirmHoldRequested(),
                    )
                  : null,
            ),
            if (state.hasActiveHold) ...<Widget>[
              AppSpacing.verticalSm,
              AppSecondaryButton(
                key: const Key('seat_selection_release_hold_button'),
                label: l10n.releaseHoldButton,
                onPressed: state.isSubmitting
                    ? null
                    : () => context.read<SeatSelectionBloc>().add(
                        const SeatSelectionReleaseHoldRequested(),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
