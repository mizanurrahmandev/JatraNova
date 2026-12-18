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
import 'package:jatra_nova/core/utils/ticket_mutation_signal.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_args.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_bloc.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_event.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_state.dart';
import 'package:jatra_nova/features/payment/presentation/widgets/demo_payment_processing_view.dart';
import 'package:jatra_nova/features/payment/presentation/widgets/demo_payment_result_views.dart';
import 'package:jatra_nova/features/payment/presentation/widgets/demo_payment_selection_view.dart';
import 'package:jatra_nova/features/tickets/domain/entities/e_ticket_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Demo Payment & Booking Confirmation screen (`Phase 2.4E Step 5`).
///
/// Hosts method selection, explicit Demo Simulation Outcome (`Success`,
/// `Failed`, `Cancelled`), processing state, atomic 10-step SQLite confirmation
/// with issued ticket numbers, and retryable failed/cancelled states.
class DemoPaymentPage extends StatelessWidget {
  const DemoPaymentPage({
    super.key,
    required this.args,
    this.onNavigateToETicket,
    this.onNavigateToMyTickets,
    this.onNavigateToHome,
  });

  final DemoPaymentArgs args;
  final void Function(ConfirmedTicketSummary ticket)? onNavigateToETicket;
  final VoidCallback? onNavigateToMyTickets;
  final VoidCallback? onNavigateToHome;

  @override
  Widget build(BuildContext context) {
    final languageCode =
        _readLocaleBloc(context)?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;
    return BlocProvider<DemoPaymentBloc>(
      create: (_) => getIt<DemoPaymentBloc>()
        ..add(DemoPaymentStarted(args, languageCode: languageCode)),
      child: _DemoPaymentView(
        args: args,
        onNavigateToETicket: onNavigateToETicket,
        onNavigateToMyTickets: onNavigateToMyTickets,
        onNavigateToHome: onNavigateToHome,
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

class _DemoPaymentView extends StatefulWidget {
  const _DemoPaymentView({
    required this.args,
    this.onNavigateToETicket,
    this.onNavigateToMyTickets,
    this.onNavigateToHome,
  });

  final DemoPaymentArgs args;
  final void Function(ConfirmedTicketSummary ticket)? onNavigateToETicket;
  final VoidCallback? onNavigateToMyTickets;
  final VoidCallback? onNavigateToHome;

  @override
  State<_DemoPaymentView> createState() => _DemoPaymentViewState();
}

class _DemoPaymentViewState extends State<_DemoPaymentView>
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
      context.read<DemoPaymentBloc>().add(
        const DemoPaymentHoldRefreshRequested(),
      );
    }
  }

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      router?.go(RoutePath.guestHome);
    }
  }

  void _returnToSeatSelection(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(true);
    } else {
      router?.go(
        RoutePath.seatSelection,
        extra: widget.args.toSeatSelectionArgs(),
      );
    }
  }

  void _goToETicket(
    BuildContext context,
    ConfirmedTicketSummary ticket,
    DemoPaymentState state,
  ) {
    final hook = widget.onNavigateToETicket;
    if (hook != null) {
      hook(ticket);
      return;
    }
    GoRouter.maybeOf(context)?.push(
      RoutePath.eTicket,
      extra: ETicketViewerArgs(
        ticketNumber: ticket.ticketNumber,
        guestMobile: state.isAuthenticated ? null : ticket.holderMobile,
        bookingNumberHint: state.result?.bookingNumber,
      ),
    );
  }

  void _goToMyTickets(BuildContext context) {
    final hook = widget.onNavigateToMyTickets;
    if (hook != null) {
      hook();
      return;
    }
    GoRouter.maybeOf(context)?.go(RoutePath.myTickets);
  }

  void _goToHome(BuildContext context, bool isAuthenticated) {
    final hook = widget.onNavigateToHome;
    if (hook != null) {
      hook();
      return;
    }
    GoRouter.maybeOf(context)?.go(
      isAuthenticated ? RoutePath.home : RoutePath.guestHome,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final watchedLocaleBloc = _watchLocaleBloc(context);
    final localeCode =
        watchedLocaleBloc?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;
    final metrics = _DemoPaymentMetrics.fromContext(context);

    return MultiBlocListener(
      listeners: <BlocListener<dynamic, dynamic>>[
        BlocListener<DemoPaymentBloc, DemoPaymentState>(
          listenWhen: (DemoPaymentState prev, DemoPaymentState curr) =>
              prev.status != DemoPaymentViewStatus.confirmed &&
              curr.status == DemoPaymentViewStatus.confirmed &&
              curr.isAuthenticated,
          listener: (BuildContext context, DemoPaymentState _) {
            if (getIt.isRegistered<TicketMutationSignal>()) {
              getIt<TicketMutationSignal>().notifyChanged();
            }
          },
        ),
        if (watchedLocaleBloc != null)
          BlocListener<LocaleBloc, LocaleState>(
            listenWhen: (LocaleState prev, LocaleState curr) =>
                prev.locale.languageCode != curr.locale.languageCode,
            listener: (BuildContext context, LocaleState curr) {
              context.read<DemoPaymentBloc>().add(
                DemoPaymentStarted(
                  widget.args,
                  languageCode: curr.locale.languageCode,
                ),
              );
            },
          ),
      ],
      child: BlocBuilder<DemoPaymentBloc, DemoPaymentState>(
        builder: (BuildContext context, DemoPaymentState state) {
          final isLockedBack =
              state.status == DemoPaymentViewStatus.processing ||
              state.status == DemoPaymentViewStatus.confirmed;

          final String appBarTitle = switch (state.status) {
            DemoPaymentViewStatus.processing => l10n.paymentProcessingTitle,
            DemoPaymentViewStatus.confirmed => l10n.paymentSuccessfulTitle,
            DemoPaymentViewStatus.failed ||
            DemoPaymentViewStatus.cancelled => l10n.bookingFailedTitle,
            _ => l10n.demoPaymentTitle,
          };

          return PopScope(
            canPop: !isLockedBack,
            onPopInvokedWithResult: (bool didPop, Object? result) {
              if (!didPop && state.status == DemoPaymentViewStatus.confirmed) {
                _goToHome(context, state.isAuthenticated);
              }
            },
            child: Scaffold(
              backgroundColor: theme.scaffoldBackgroundColor,
              appBar: AppBar(
                automaticallyImplyLeading: false,
                leading: isLockedBack
                    ? null
                    : IconButton(
                        key: const Key('demo_payment_back_button'),
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).backButtonTooltip,
                        onPressed: () => _navigateBack(context),
                        icon: const Icon(Icons.arrow_back_ios_new_rounded),
                      ),
                title: Text(appBarTitle),
              ),
              body: _buildBody(
                context: context,
                state: state,
                l10n: l10n,
                localeCode: localeCode,
                metrics: metrics,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required DemoPaymentState state,
    required AppLocalizations l10n,
    required String localeCode,
    required _DemoPaymentMetrics metrics,
  }) {
    if (state.status == DemoPaymentViewStatus.initial ||
        state.status == DemoPaymentViewStatus.loading) {
      return const LoadingView(key: Key('demo_payment_loading_view'));
    }

    if (state.status == DemoPaymentViewStatus.processing) {
      return DemoPaymentProcessingView(l10n: l10n);
    }

    if (state.status == DemoPaymentViewStatus.confirmed &&
        state.result != null) {
      return DemoPaymentSuccessView(
        state: state,
        result: state.result!,
        l10n: l10n,
        localeCode: localeCode,
        horizontalPadding: metrics.pageHorizontalPadding,
        verticalPadding: metrics.pageVerticalPadding,
        onViewETicket: (ConfirmedTicketSummary ticket) =>
            _goToETicket(context, ticket, state),
        onGoToMyTickets: () => _goToMyTickets(context),
        onBackToHome: () => _goToHome(context, state.isAuthenticated),
      );
    }

    if (state.status == DemoPaymentViewStatus.failed ||
        state.status == DemoPaymentViewStatus.cancelled) {
      return DemoPaymentFailureResultView(
        state: state,
        isCancelled: state.status == DemoPaymentViewStatus.cancelled,
        l10n: l10n,
        localeCode: localeCode,
        horizontalPadding: metrics.pageHorizontalPadding,
        verticalPadding: metrics.pageVerticalPadding,
        onTryAgain: () => context.read<DemoPaymentBloc>().add(
          const DemoPaymentRetryRequested(),
        ),
        onGoToHome: () => _goToHome(context, state.isAuthenticated),
      );
    }

    if (state.status == DemoPaymentViewStatus.holdExpired ||
        state.status == DemoPaymentViewStatus.requiresSeatSelection) {
      return _PaymentHoldRecoveryView(
        isExpired: state.status == DemoPaymentViewStatus.holdExpired,
        seatCount:
            state.passengerBreakdown?.seatCount ??
            widget.args.requiredSeatCount,
        message: BookingL10nMapper.resolveFailureMessage(
          l10n,
          state.fatalFailure ?? state.bannerFailure,
        ),
        l10n: l10n,
        onSelectSeatsAgain: () => _returnToSeatSelection(context),
      );
    }

    if (state.status == DemoPaymentViewStatus.failure ||
        state.fareSummary == null) {
      return ErrorView(
        key: const Key('demo_payment_error_view'),
        failureType: state.fatalFailure?.type ?? FailureType.database,
        message: BookingL10nMapper.resolveFailureMessage(
          l10n,
          state.fatalFailure,
        ),
        onRetry: () => context.read<DemoPaymentBloc>().add(
          DemoPaymentStarted(widget.args, languageCode: localeCode),
        ),
      );
    }

    return DemoPaymentSelectionView(
      state: state,
      l10n: l10n,
      localeCode: localeCode,
      horizontalPadding: metrics.pageHorizontalPadding,
      verticalPadding: metrics.pageVerticalPadding,
      bottomBarVerticalPadding: metrics.bottomBarVerticalPadding,
      onMethodSelected: (method) => context.read<DemoPaymentBloc>().add(
        DemoPaymentMethodSelected(method),
      ),
      onOutcomeSelected: (outcome) => context.read<DemoPaymentBloc>().add(
        DemoPaymentOutcomeSelected(outcome),
      ),
      onConfirmPressed: state.canSubmit
          ? () => context.read<DemoPaymentBloc>().add(
              const DemoPaymentConfirmed(),
            )
          : null,
      onCancelPressed: state.canSubmit
          ? () => context.read<DemoPaymentBloc>().add(
              const DemoPaymentCancelled(),
            )
          : null,
    );
  }
}

class _PaymentHoldRecoveryView extends StatelessWidget {
  const _PaymentHoldRecoveryView({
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
    final accent = isExpired ? AppColors.warning : AppColors.error;
    final surface = isExpired
        ? (isDark
              ? AppColors.warningSurfaceDark
              : AppColors.warningSurfaceLight)
        : (isDark
              ? AppColors.destructiveSurfaceDark
              : AppColors.destructiveSurfaceLight);

    return Center(
      key: Key(
        isExpired
            ? 'demo_payment_hold_expired_view'
            : 'demo_payment_session_changed_view',
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 68.0,
                height: 68.0,
                decoration: BoxDecoration(
                  color: surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isExpired
                      ? Icons.timer_off_outlined
                      : Icons.event_busy_outlined,
                  size: 32.0,
                  color: accent,
                ),
              ),
              AppSpacing.verticalMd,
              Text(
                isExpired
                    ? l10n.seatHoldExpiredTitle
                    : l10n.selectSeatsPrompt(seatCount),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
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
              AppSpacing.verticalLg,
              AppPrimaryButton(
                key: const Key('demo_payment_select_seats_again_button'),
                label: l10n.selectSeatsAgainButton,
                onPressed: onSelectSeatsAgain,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoPaymentMetrics {
  const _DemoPaymentMetrics({
    required this.pageHorizontalPadding,
    required this.pageVerticalPadding,
    required this.bottomBarVerticalPadding,
  });

  factory _DemoPaymentMetrics.fromContext(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 600.0) {
      return const _DemoPaymentMetrics(
        pageHorizontalPadding: AppSpacing.xl,
        pageVerticalPadding: AppSpacing.lg,
        bottomBarVerticalPadding: AppSpacing.md,
      );
    }
    if (width <= 360.0) {
      return const _DemoPaymentMetrics(
        pageHorizontalPadding: AppSpacing.md,
        pageVerticalPadding: AppSpacing.md,
        bottomBarVerticalPadding: AppSpacing.sm,
      );
    }
    return const _DemoPaymentMetrics(
      pageHorizontalPadding: AppSpacing.lg,
      pageVerticalPadding: AppSpacing.md,
      bottomBarVerticalPadding: AppSpacing.md,
    );
  }

  final double pageHorizontalPadding;
  final double pageVerticalPadding;
  final double bottomBarVerticalPadding;
}
