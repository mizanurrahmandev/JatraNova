import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_draft_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_state.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_review/booking_review_fare_card.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_review/booking_review_journey_card.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_review/booking_review_passengers_card.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_args.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Booking Review screen (`Phase 2.4E Step 4`).
///
/// Displays the final validated summary of journey/legs, selected seats,
/// captured passenger snapshots, authoritative poisha fare breakdown, and
/// operator cancellation/exchange policies before Demo Payment (`Step 5`).
class BookingReviewPage extends StatelessWidget {
  const BookingReviewPage({
    super.key,
    required this.args,
    this.onProceedToPayment,
  });

  final BookingReviewArgs args;

  /// Optional boundary hook invoked once when [BookingReviewStatus.readyForPayment]
  /// is verified. Demo Payment UI remains deferred to Step 5.
  final void Function(BookingReviewState state)? onProceedToPayment;

  @override
  Widget build(BuildContext context) {
    final languageCode =
        _readLocaleBloc(context)?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;
    return BlocProvider<BookingReviewBloc>(
      create: (_) => getIt<BookingReviewBloc>()
        ..add(BookingReviewStarted(args, languageCode: languageCode)),
      child: _BookingReviewView(
        args: args,
        onProceedToPayment: onProceedToPayment,
      ),
    );
  }
}

LocaleBloc? _readLocaleBloc(BuildContext context) {
  try {
    return BlocProvider.of<LocaleBloc>(context, listen: false);
  } catch (_) {
    return null;
  }
}

LocaleBloc? _watchLocaleBloc(BuildContext context) {
  try {
    return BlocProvider.of<LocaleBloc>(context, listen: true);
  } catch (_) {
    return null;
  }
}

class _BookingReviewView extends StatefulWidget {
  const _BookingReviewView({
    required this.args,
    this.onProceedToPayment,
  });

  final BookingReviewArgs args;
  final void Function(BookingReviewState state)? onProceedToPayment;

  @override
  State<_BookingReviewView> createState() => _BookingReviewViewState();
}

class _BookingReviewViewState extends State<_BookingReviewView>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<BookingReviewBloc>().add(
        const BookingReviewHoldRefreshRequested(),
      );
    }
  }

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(false);
    } else {
      Navigator.maybeOf(context)?.maybePop(false);
    }
  }

  void _returnToSeatSelection(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop(true);
      } else {
        router.go(
          RoutePath.seatSelection,
          extra: widget.args.toSeatSelectionArgs(),
        );
      }
      return;
    }
    Navigator.maybeOf(context)?.maybePop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final watchedLocaleBloc = _watchLocaleBloc(context);
    final localeCode =
        watchedLocaleBloc?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;
    final metrics = _BookingReviewMetrics.of(context);

    return MultiBlocListener(
      listeners: <BlocListener<dynamic, dynamic>>[
        if (watchedLocaleBloc != null)
          BlocListener<LocaleBloc, LocaleState>(
            listenWhen: (LocaleState prev, LocaleState curr) =>
                prev.locale.languageCode != curr.locale.languageCode,
            listener: (BuildContext context, LocaleState curr) {
              context.read<BookingReviewBloc>().add(
                BookingReviewStarted(
                  widget.args,
                  languageCode: curr.locale.languageCode,
                ),
              );
            },
          ),
        BlocListener<BookingReviewBloc, BookingReviewState>(
          listenWhen: (BookingReviewState prev, BookingReviewState curr) =>
              prev.status != BookingReviewStatus.readyForPayment &&
              curr.status == BookingReviewStatus.readyForPayment,
          listener: (BuildContext context, BookingReviewState state) {
            final bloc = context.read<BookingReviewBloc>();
            bloc.add(const BookingReviewAcknowledgedPaymentBoundary());

            final callback = widget.onProceedToPayment;
            if (callback != null) {
              callback(state);
              return;
            }

            final fareSummary = state.fareSummary;
            final router = GoRouter.maybeOf(context);
            if (router != null && fareSummary != null) {
              final demoArgs = DemoPaymentArgs(
                isConnecting: state.isConnecting,
                leg1TripId: widget.args.leg1TripId.trim(),
                leg2TripId: state.isConnecting
                    ? widget.args.leg2TripId?.trim()
                    : null,
                passengerBreakdown: widget.args.passengerBreakdown,
                leg1SelectedSeatIds: List<String>.unmodifiable(
                  widget.args.leg1SelectedSeatIds,
                ),
                leg2SelectedSeatIds: state.isConnecting
                    ? List<String>.unmodifiable(widget.args.leg2SelectedSeatIds)
                    : const <String>[],
                passengers: List<BookingDraftPassengerEntity>.unmodifiable(
                  state.passengers.map(
                    (p) => BookingDraftPassengerEntity(
                      passengerGroupIndex: p.passengerGroupIndex,
                      fullName: p.fullName,
                      mobile: p.mobile,
                      email: p.email,
                      savedPassengerId: p.savedPassengerId,
                    ),
                  ),
                ),
                expectedTotalAmountMinor: fareSummary.totalPayableMinor,
                isAuthenticatedCheckout: state.isAuthenticated,
              );
              router
                  .push<Object?>(RoutePath.demoPayment, extra: demoArgs)
                  .then((Object? result) {
                    if (!context.mounted) return;
                    if (result == true) {
                      _returnToSeatSelection(context);
                    } else {
                      bloc.add(const BookingReviewHoldRefreshRequested());
                    }
                  });
              return;
            }

            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  key: const Key('booking_review_payment_pending_snackbar'),
                  content: Text(l10n.bookingReviewPaymentPendingNotice),
                ),
              );
          },
        ),
      ],
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          leading: IconButton(
            key: const Key('booking_review_back_button'),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => _navigateBack(context),
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
          ),
          title: Text(l10n.bookingReviewTitle),
        ),
        body: BlocBuilder<BookingReviewBloc, BookingReviewState>(
          builder: (BuildContext context, BookingReviewState state) {
            if (state.status == BookingReviewStatus.initial ||
                state.status == BookingReviewStatus.loading) {
              return const LoadingView(
                key: Key('booking_review_loading_view'),
              );
            }

            if (state.status == BookingReviewStatus.failure) {
              return ErrorView(
                key: const Key('booking_review_error_view'),
                failureType: state.fatalFailure?.type ?? FailureType.database,
                message: BookingL10nMapper.resolveFailureMessage(
                  l10n,
                  state.fatalFailure,
                ),
                onRetry: () => context.read<BookingReviewBloc>().add(
                  BookingReviewStarted(
                    widget.args,
                    languageCode: localeCode,
                  ),
                ),
              );
            }

            if (state.status == BookingReviewStatus.holdExpired ||
                state.status == BookingReviewStatus.requiresSeatSelection) {
              return _HoldRecoveryView(
                isExpired: state.status == BookingReviewStatus.holdExpired,
                seatCount: state.seatCount,
                message: BookingL10nMapper.resolveFailureMessage(
                  l10n,
                  state.fatalFailure ?? state.bannerFailure,
                ),
                l10n: l10n,
                onSelectSeatsAgain: () => _returnToSeatSelection(context),
              );
            }

            final trip = state.leg1Trip;
            final fareSummary = state.fareSummary;
            if (trip == null || fareSummary == null) {
              return ErrorView(
                key: const Key('booking_review_error_view'),
                failureType: FailureType.notFound,
                message: l10n.bookingReviewMissingTripDataError,
                onRetry: () => context.read<BookingReviewBloc>().add(
                  BookingReviewStarted(
                    widget.args,
                    languageCode: localeCode,
                  ),
                ),
              );
            }

            return Column(
              children: <Widget>[
                if (state.hasActiveHold)
                  _HoldTimerBar(
                    remainingSeconds: state.remainingHoldSeconds,
                    localeCode: localeCode,
                    l10n: l10n,
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: metrics.pageHorizontalPadding,
                      vertical: metrics.pageVerticalPadding,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            BookingReviewJourneyCard(
                              state: state,
                              l10n: l10n,
                              localeCode: localeCode,
                            ),
                            AppSpacing.verticalMd,
                            BookingReviewPassengersCard(
                              state: state,
                              l10n: l10n,
                            ),
                            AppSpacing.verticalMd,
                            BookingReviewFareCard(
                              fareSummary: fareSummary,
                              l10n: l10n,
                              localeCode: localeCode,
                            ),
                            AppSpacing.verticalMd,
                            BookingReviewPolicyNotice(
                              operatorEntity: trip.operator,
                              isConnecting: state.isConnecting,
                              l10n: l10n,
                            ),
                            AppSpacing.verticalLg,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  key: const Key('booking_review_bottom_bar'),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    border: Border(
                      top: BorderSide(color: colorScheme.outlineVariant),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        metrics.pageHorizontalPadding,
                        metrics.bottomBarVerticalPadding,
                        metrics.pageHorizontalPadding,
                        metrics.bottomBarVerticalPadding,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680.0),
                          child: AppPrimaryButton(
                            key: const Key('booking_review_proceed_button'),
                            label: l10n.proceedToPaymentButton,
                            isLoading: state.isSubmitting,
                            onPressed: state.isSubmitting || !state.hasActiveHold
                                ? null
                                : () => context.read<BookingReviewBloc>().add(
                                    const BookingReviewProceedRequested(),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HoldTimerBar extends StatelessWidget {
  const _HoldTimerBar({
    required this.remainingSeconds,
    required this.localeCode,
    required this.l10n,
  });

  final int remainingSeconds;
  final String localeCode;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isUrgent = remainingSeconds <= 60;

    final bg = isUrgent
        ? (isDark
              ? AppColors.warningSurfaceDark
              : AppColors.warningSurfaceLight)
        : colorScheme.primaryContainer.withValues(alpha: isDark ? 0.45 : 0.7);
    final fg = isUrgent ? AppColors.warning : colorScheme.primary;

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('booking_review_hold_timer_banner'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            bottom: BorderSide(color: fg.withValues(alpha: 0.25)),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.timer_outlined, size: 18.0, color: fg),
            AppSpacing.horizontalSm,
            Flexible(
              child: Text(
                l10n.holdTimerActiveLabel(
                  BookingL10nMapper.formatCountdown(
                    remainingSeconds,
                    localeCode,
                  ),
                ),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HoldRecoveryView extends StatelessWidget {
  const _HoldRecoveryView({
    required this.isExpired,
    required this.seatCount,
    required this.message,
    required this.l10n,
    required this.onSelectSeatsAgain,
  });

  final bool isExpired;
  final int seatCount;
  final String message;
  final AppLocalizations l10n;
  final VoidCallback onSelectSeatsAgain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final accent = isExpired ? AppColors.warning : colorScheme.error;
    final iconBg = isExpired
        ? (isDark
              ? AppColors.warningSurfaceDark
              : AppColors.warningSurfaceLight)
        : (isDark
              ? AppColors.destructiveSurfaceDark
              : AppColors.destructiveSurfaceLight);

    return Center(
      key: const Key('booking_review_hold_expired_view'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 72.0,
                height: 72.0,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isExpired
                      ? Icons.timer_off_outlined
                      : Icons.event_seat_outlined,
                  size: 36.0,
                  color: accent,
                ),
              ),
              AppSpacing.verticalLg,
              Text(
                isExpired
                    ? l10n.seatHoldExpiredTitle
                    : l10n.selectSeatsPrompt(seatCount),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
              AppSpacing.verticalSm,
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              AppSpacing.verticalXl,
              AppPrimaryButton(
                key: const Key('booking_review_select_seats_again_button'),
                label: l10n.selectSeatsAgainButton,
                leadingIcon: Icons.event_seat_rounded,
                onPressed: onSelectSeatsAgain,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingReviewMetrics {
  const _BookingReviewMetrics({
    required this.pageHorizontalPadding,
    required this.pageVerticalPadding,
    required this.bottomBarVerticalPadding,
  });

  final double pageHorizontalPadding;
  final double pageVerticalPadding;
  final double bottomBarVerticalPadding;

  factory _BookingReviewMetrics.of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isCompactWidth = size.width < 360.0;
    final isTabletWidth = size.width >= 600.0;
    final isShortHeight = size.height < 500.0;

    return _BookingReviewMetrics(
      pageHorizontalPadding: isCompactWidth
          ? AppSpacing.md
          : (isTabletWidth ? AppSpacing.xl : AppSpacing.lg),
      pageVerticalPadding: isCompactWidth || isShortHeight
          ? AppSpacing.md
          : AppSpacing.lg,
      bottomBarVerticalPadding: isShortHeight ? AppSpacing.sm : AppSpacing.md,
    );
  }
}
