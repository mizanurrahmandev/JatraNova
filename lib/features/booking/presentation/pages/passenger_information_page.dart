import 'dart:async';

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
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_fare_summary.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_args.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/passenger_info/passenger_info_trip_summary_card.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/passenger_info/passenger_slot_card.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/passenger_info/saved_passenger_picker_sheet.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Passenger Details checkout screen (`Phase 2.4E Step 3`).
///
/// Renders passenger slots matching the active SQLite-backed seat holds and
/// original `PassengerBreakdown` (read-only P1 for authenticated users,
/// owned Saved Passenger picker for authenticated P2..N, manual editable fields
/// for guests), while keeping SQLite hold expiry authoritative across app
/// background/resume transitions.
class PassengerInformationPage extends StatelessWidget {
  const PassengerInformationPage({
    super.key,
    required this.args,
    this.onContinueValidated,
  });

  final PassengerInfoArgs args;

  /// Optional hook invoked once when [PassengerInfoStatus.validated] completes.
  /// Left null in Step 3 until Booking Review (`Step 4`) is approved.
  final void Function(PassengerInfoState validatedState)? onContinueValidated;

  @override
  Widget build(BuildContext context) {
    final languageCode =
        _readLocaleBloc(context)?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;
    return BlocProvider<PassengerInfoBloc>(
      create: (_) => getIt<PassengerInfoBloc>()
        ..add(PassengerInfoStarted(args, languageCode: languageCode)),
      child: _PassengerInformationView(
        args: args,
        onContinueValidated: onContinueValidated,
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

class _PassengerInformationView extends StatefulWidget {
  const _PassengerInformationView({
    required this.args,
    this.onContinueValidated,
  });

  final PassengerInfoArgs args;
  final void Function(PassengerInfoState validatedState)? onContinueValidated;

  @override
  State<_PassengerInformationView> createState() =>
      _PassengerInformationViewState();
}

class _PassengerInformationViewState extends State<_PassengerInformationView>
    with WidgetsBindingObserver {
  final Map<int, GlobalKey> _slotKeys = <int, GlobalKey>{};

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
      context.read<PassengerInfoBloc>().add(
        const PassengerInfoHoldRefreshRequested(),
      );
    }
  }

  GlobalKey _keyForSlot(int groupIndex) =>
      _slotKeys.putIfAbsent(groupIndex, GlobalKey.new);

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybeOf(context)?.maybePop();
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

  Future<void> _openBookingReview(
    BuildContext context,
    GoRouter router,
    BookingReviewArgs reviewArgs,
  ) async {
    final result = await router.push(RoutePath.bookingReview, extra: reviewArgs);
    if (!context.mounted) {
      return;
    }
    if (result == true) {
      _returnToSeatSelection(context);
      return;
    }
    context.read<PassengerInfoBloc>().add(
      const PassengerInfoHoldRefreshRequested(),
    );
  }

  Future<void> _openDemoPayment(
    BuildContext context,
    GoRouter router,
    DemoPaymentArgs paymentArgs,
  ) async {
    final result = await router.push(RoutePath.demoPayment, extra: paymentArgs);
    if (!context.mounted) {
      return;
    }
    if (result == true) {
      _returnToSeatSelection(context);
      return;
    }
    context.read<PassengerInfoBloc>().add(
      const PassengerInfoHoldRefreshRequested(),
    );
  }

  DemoPaymentArgs? _buildDemoPaymentArgs(PassengerInfoState state) {
    final BookingFareSummary? fareSummary;
    if (state.isConnecting && state.connectionDetails != null) {
      fareSummary = BookingFareSummary.forConnecting(
        connection: state.connectionDetails!,
        passengerBreakdown: state.passengerBreakdown,
      );
    } else if (state.leg1Trip != null) {
      fareSummary = BookingFareSummary.forDirect(
        trip: state.leg1Trip!,
        passengerBreakdown: state.passengerBreakdown,
      );
    } else {
      fareSummary = null;
    }
    if (fareSummary == null) {
      return null;
    }
    final args = DemoPaymentArgs(
      isConnecting: state.isConnecting,
      leg1TripId: state.leg1TripId,
      leg2TripId: state.leg2TripId,
      passengerBreakdown: state.passengerBreakdown,
      leg1SelectedSeatIds: state.leg1SelectedSeatIds,
      leg2SelectedSeatIds: state.leg2SelectedSeatIds,
      passengers: state.validatedPassengers,
      expectedTotalAmountMinor: fareSummary.totalPayableMinor,
      isAuthenticatedCheckout: state.isAuthenticated,
    );
    return args.isValid ? args : null;
  }

  Future<void> _openSavedPassengerPicker(
    BuildContext context,
    PassengerInfoState state,
    PassengerSlotState slot,
    AppLocalizations l10n,
  ) async {
    final bloc = context.read<PassengerInfoBloc>();
    final assignedOtherIds = <String>{
      for (final other in state.slots)
        if (other.passengerGroupIndex != slot.passengerGroupIndex &&
            other.savedPassengerId != null &&
            other.savedPassengerId!.trim().isNotEmpty)
          other.savedPassengerId!.trim(),
    };

    final result = await showSavedPassengerPickerSheet(
      context,
      availableSavedPassengers: state.availableSavedPassengers,
      assignedIdsInOtherSlots: assignedOtherIds,
      currentSelectedId: slot.savedPassengerId,
      l10n: l10n,
    );

    if (!context.mounted || result == null) {
      return;
    }

    switch (result.action) {
      case SavedPassengerPickerAction.selected:
        final id = result.savedPassengerId;
        if (id != null && id.isNotEmpty) {
          bloc.add(
            PassengerInfoSavedPassengerSelected(
              passengerGroupIndex: slot.passengerGroupIndex,
              savedPassengerId: id,
            ),
          );
        }
      case SavedPassengerPickerAction.cleared:
        bloc.add(PassengerInfoSlotCleared(slot.passengerGroupIndex));
      case SavedPassengerPickerAction.addNew:
        final router = GoRouter.maybeOf(context);
        if (router != null) {
          await router.push(RoutePath.addSavedPassenger);
          if (context.mounted) {
            bloc.add(const PassengerInfoSavedPassengersReloadRequested());
          }
        }
    }
  }

  void _scrollToFirstInvalidSlot(PassengerInfoState state) {
    if (state.slotErrors.isEmpty) {
      return;
    }
    final firstIndex = state.slotErrors.keys.reduce(
      (int a, int b) => a < b ? a : b,
    );
    final slotContext = _slotKeys[firstIndex]?.currentContext;
    if (slotContext != null) {
      Scrollable.ensureVisible(
        slotContext,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        alignment: 0.15,
      );
    }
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
    final metrics = _PassengerInfoMetrics.of(context);

    return MultiBlocListener(
      listeners: <BlocListener<dynamic, dynamic>>[
        if (watchedLocaleBloc != null)
          BlocListener<LocaleBloc, LocaleState>(
            listenWhen: (LocaleState prev, LocaleState curr) =>
                prev.locale.languageCode != curr.locale.languageCode,
            listener: (BuildContext context, LocaleState curr) {
              context.read<PassengerInfoBloc>().add(
                PassengerInfoStarted(
                  PassengerInfoArgs(
                    isConnecting: widget.args.isConnecting,
                    leg1TripId: widget.args.leg1TripId,
                    leg2TripId: widget.args.leg2TripId,
                    passengerBreakdown: widget.args.passengerBreakdown,
                    leg1SelectedSeatIds: widget.args.leg1SelectedSeatIds,
                    leg2SelectedSeatIds: widget.args.leg2SelectedSeatIds,
                    restoreFromDraft: true,
                  ),
                  languageCode: curr.locale.languageCode,
                ),
              );
            },
          ),
        BlocListener<PassengerInfoBloc, PassengerInfoState>(
          listenWhen: (PassengerInfoState prev, PassengerInfoState curr) =>
              ((prev.status != PassengerInfoStatus.validated ||
                      prev.isSubmitting) &&
                  !curr.isSubmitting &&
                  curr.status == PassengerInfoStatus.validated) ||
              (prev.slotErrors != curr.slotErrors &&
                  curr.slotErrors.isNotEmpty),
          listener: (BuildContext context, PassengerInfoState state) {
            if (state.status == PassengerInfoStatus.validated) {
              final callback = widget.onContinueValidated;
              if (callback != null) {
                callback(state);
                return;
              }
              final router = GoRouter.maybeOf(context);
              if (router != null) {
                if (state.validatedDestination ==
                    PassengerInfoNextDestination.review) {
                  final reviewArgs = BookingReviewArgs(
                    isConnecting: state.isConnecting,
                    leg1TripId: state.leg1TripId,
                    leg2TripId: state.leg2TripId,
                    passengerBreakdown: state.passengerBreakdown,
                    leg1SelectedSeatIds: state.leg1SelectedSeatIds,
                    leg2SelectedSeatIds: state.leg2SelectedSeatIds,
                    passengers: state.validatedPassengers,
                    isAuthenticatedCheckout: state.isAuthenticated,
                  );
                  if (reviewArgs.isValid) {
                    unawaited(_openBookingReview(context, router, reviewArgs));
                    return;
                  }
                } else {
                  final paymentArgs = _buildDemoPaymentArgs(state);
                  if (paymentArgs != null) {
                    unawaited(_openDemoPayment(context, router, paymentArgs));
                    return;
                  }
                }
              }
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    key: const Key('passenger_info_validated_snackbar'),
                    content: Text(l10n.passengerInfoValidatedNotice),
                  ),
                );
              return;
            }
            if (state.slotErrors.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _scrollToFirstInvalidSlot(state);
                }
              });
            }
          },
        ),
      ],
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          leading: IconButton(
            key: const Key('passenger_info_back_button'),
            onPressed: () => _navigateBack(context),
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
          ),
          title: Text(l10n.passengerDetailsTitle),
        ),
        body: BlocBuilder<PassengerInfoBloc, PassengerInfoState>(
          builder: (BuildContext context, PassengerInfoState state) {
            if (state.status == PassengerInfoStatus.initial ||
                state.status == PassengerInfoStatus.loading) {
              return const LoadingView(
                key: Key('passenger_info_loading_view'),
              );
            }

            if (state.status == PassengerInfoStatus.failure) {
              return ErrorView(
                key: const Key('passenger_info_error_view'),
                failureType: state.fatalFailure?.type ?? FailureType.database,
                message: BookingL10nMapper.resolveFailureMessage(
                  l10n,
                  state.fatalFailure,
                ),
                onRetry: () => context.read<PassengerInfoBloc>().add(
                  PassengerInfoStarted(
                    widget.args,
                    languageCode: localeCode,
                  ),
                ),
              );
            }

            if (state.status == PassengerInfoStatus.holdExpired ||
                state.status == PassengerInfoStatus.requiresSeatSelection) {
              return _HoldRecoveryView(
                isExpired: state.status == PassengerInfoStatus.holdExpired,
                seatCount: state.seatCount,
                message: BookingL10nMapper.resolveFailureMessage(
                  l10n,
                  state.fatalFailure ?? state.bannerFailure,
                ),
                l10n: l10n,
                onSelectSeatsAgain: () => _returnToSeatSelection(context),
              );
            }

            final semanticFailure = state.submissionFailure ?? state.bannerFailure;
            final showRestoredNotice =
                semanticFailure == null && state.draftRestored;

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
                            PassengerInfoTripSummaryCard(
                              state: state,
                              l10n: l10n,
                              localeCode: localeCode,
                            ),
                            if (semanticFailure != null) ...<Widget>[
                              AppSpacing.verticalMd,
                              _SemanticNoticeBanner.error(
                                key: const Key('passenger_info_error_banner'),
                                title: l10n.errorValidation,
                                message: BookingL10nMapper.resolveFailureMessage(
                                  l10n,
                                  semanticFailure,
                                ),
                              ),
                            ] else if (showRestoredNotice) ...<Widget>[
                              AppSpacing.verticalMd,
                              _SemanticNoticeBanner.info(
                                key: const Key('passenger_info_restored_banner'),
                                message: l10n.passengerInfoDraftRestoredNotice,
                              ),
                            ],
                            AppSpacing.verticalLg,
                            _PassengerSectionHeader(
                              state: state,
                              l10n: l10n,
                            ),
                            AppSpacing.verticalMd,
                            for (var i = 0; i < state.slots.length; i++) ...<Widget>[
                              PassengerSlotCard(
                                key: _keyForSlot(
                                  state.slots[i].passengerGroupIndex,
                                ),
                                slot: state.slots[i],
                                isConnecting: state.isConnecting,
                                isAuthenticated: state.isAuthenticated,
                                isDisabled: state.isSubmitting,
                                slotError:
                                    state.slotErrors[state
                                        .slots[i]
                                        .passengerGroupIndex],
                                l10n: l10n,
                                onGuestFieldChanged:
                                    ({
                                      required int passengerGroupIndex,
                                      String? fullName,
                                      String? mobile,
                                      String? email,
                                    }) => context.read<PassengerInfoBloc>().add(
                                      PassengerInfoGuestFieldChanged(
                                        passengerGroupIndex: passengerGroupIndex,
                                        fullName: fullName,
                                        mobile: mobile,
                                        email: email,
                                      ),
                                    ),
                                onSelectSavedPassengerPressed: () =>
                                    _openSavedPassengerPicker(
                                      context,
                                      state,
                                      state.slots[i],
                                      l10n,
                                    ),
                                onClearSavedPassengerPressed: () =>
                                    context.read<PassengerInfoBloc>().add(
                                      PassengerInfoSlotCleared(
                                        state.slots[i].passengerGroupIndex,
                                      ),
                                    ),
                              ),
                              if (i < state.slots.length - 1)
                                AppSpacing.verticalMd,
                            ],
                            AppSpacing.verticalLg,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  key: const Key('passenger_info_bottom_bar'),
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
                          child: LayoutBuilder(
                            builder: (BuildContext context, BoxConstraints box) {
                              final canSubmit =
                                  !state.isSubmitting && state.hasActiveHold;
                              final reviewButton = AppSecondaryButton(
                                key: const Key(
                                  'passenger_info_review_booking_button',
                                ),
                                label: l10n.reviewBookingButton,
                                onPressed: canSubmit
                                    ? () => context.read<PassengerInfoBloc>().add(
                                        const PassengerInfoContinueRequested(
                                          destination:
                                              PassengerInfoNextDestination
                                                  .review,
                                        ),
                                      )
                                    : null,
                              );
                              final paymentButton = AppPrimaryButton(
                                key: const Key('passenger_info_continue_button'),
                                label: l10n.proceedToPaymentButton,
                                isLoading: state.isSubmitting,
                                onPressed: canSubmit
                                    ? () => context.read<PassengerInfoBloc>().add(
                                        const PassengerInfoContinueRequested(
                                          destination:
                                              PassengerInfoNextDestination
                                                  .payment,
                                        ),
                                      )
                                    : null,
                              );
                              if (box.maxWidth >= 420) {
                                return Row(
                                  children: <Widget>[
                                    Expanded(child: reviewButton),
                                    AppSpacing.horizontalMd,
                                    Expanded(child: paymentButton),
                                  ],
                                );
                              }
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  paymentButton,
                                  AppSpacing.verticalSm,
                                  reviewButton,
                                ],
                              );
                            },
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

    return Container(
      key: const Key('passenger_info_hold_timer_banner'),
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
                BookingL10nMapper.formatCountdown(remainingSeconds, localeCode),
              ),
              style: theme.textTheme.labelLarge?.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PassengerSectionHeader extends StatelessWidget {
  const _PassengerSectionHeader({
    required this.state,
    required this.l10n,
  });

  final PassengerInfoState state;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final breakdown = state.passengerBreakdown;
    final parts = <String>[
      if (breakdown.adults > 0) l10n.adultsCount(breakdown.adults),
      if (breakdown.children > 0) l10n.childrenCount(breakdown.children),
      if (breakdown.infants > 0) l10n.infantsCount(breakdown.infants),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          l10n.passengerDetailsTitle,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        if (parts.isNotEmpty) ...<Widget>[
          AppSpacing.verticalXs,
          Text(
            parts.join(' • '),
            key: const Key('passenger_info_breakdown_summary'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}

class _SemanticNoticeBanner extends StatelessWidget {
  const _SemanticNoticeBanner.error({
    super.key,
    required this.title,
    required this.message,
  }) : _isError = true;

  const _SemanticNoticeBanner.info({
    super.key,
    required this.message,
  }) : title = null,
       _isError = false;

  final String? title;
  final String message;
  final bool _isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final bg = _isError
        ? (isDark
              ? AppColors.destructiveSurfaceDark
              : AppColors.destructiveSurfaceLight)
        : (isDark
              ? colorScheme.primaryContainer.withValues(alpha: 0.4)
              : AppColors.lightIconBgBlue);
    final accent = _isError ? colorScheme.error : colorScheme.primary;
    final icon = _isError
        ? Icons.error_outline_rounded
        : Icons.info_outline_rounded;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 30.0,
            height: 30.0,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18.0, color: accent),
          ),
          AppSpacing.horizontalMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title != null) ...<Widget>[
                  Text(
                    title!,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                ],
                Text(
                  message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _isError ? accent : colorScheme.onSurface,
                    fontWeight: FontWeight.w500,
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
      key: const Key('passenger_info_hold_expired_view'),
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
                key: const Key('passenger_info_select_seats_again_button'),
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

class _PassengerInfoMetrics {
  const _PassengerInfoMetrics({
    required this.pageHorizontalPadding,
    required this.pageVerticalPadding,
    required this.bottomBarVerticalPadding,
  });

  final double pageHorizontalPadding;
  final double pageVerticalPadding;
  final double bottomBarVerticalPadding;

  factory _PassengerInfoMetrics.of(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isCompactWidth = size.width < 360.0;
    final isTabletWidth = size.width >= 600.0;
    final isShortHeight = size.height < 500.0;

    return _PassengerInfoMetrics(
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
