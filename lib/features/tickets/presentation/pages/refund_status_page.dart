import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/demo_refund_state.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_cancellation_ui_helpers.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_l10n_helper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Authenticated Demo Refund Status page (`Phase 2.6A Step 5`, ref `031330.png`,
/// `D2`).
///
/// Supports `refund_pending_demo`, `refund_completed_demo`, and
/// `no_refund_applicable` with manual `Simulate Demo Refund Completion`
/// guarded by confirmation dialog and transactional conflict handling.
class RefundStatusPage extends StatefulWidget {
  const RefundStatusPage({
    super.key,
    required this.args,
    this.demoRefundBloc,
  });

  final RefundStatusArgs args;

  /// Optional test-injected BLoC; defaults to [getIt<DemoRefundBloc>()].
  final DemoRefundBloc? demoRefundBloc;

  @override
  State<RefundStatusPage> createState() => _RefundStatusPageState();
}

class _RefundStatusPageState extends State<RefundStatusPage> {
  late final DemoRefundBloc _bloc;
  late final bool _ownsBloc;
  String? _lastLocaleCode;
  bool _didCompleteDemoRefund = false;
  bool _handledCompletionToast = false;

  @override
  void initState() {
    super.initState();
    _ownsBloc = widget.demoRefundBloc == null;
    _bloc = widget.demoRefundBloc ?? getIt<DemoRefundBloc>();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localeCode = Localizations.localeOf(context).languageCode;
    if (_lastLocaleCode == null) {
      _lastLocaleCode = localeCode;
      if (_ownsBloc) {
        _bloc.add(
          DemoRefundStarted(
            ticketNumber: widget.args.ticketNumber,
            languageCode: localeCode,
          ),
        );
      }
      return;
    }
    if (_lastLocaleCode != localeCode) {
      _lastLocaleCode = localeCode;
      if (_ownsBloc) {
        _bloc.add(DemoRefundRefreshRequested(languageCode: localeCode));
      }
    }
  }

  @override
  void didUpdateWidget(covariant RefundStatusPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.args.ticketNumber != widget.args.ticketNumber) {
      _didCompleteDemoRefund = false;
      _handledCompletionToast = false;
      if (_ownsBloc) {
        _bloc.add(
          DemoRefundStarted(
            ticketNumber: widget.args.ticketNumber,
            languageCode:
                _lastLocaleCode ?? Localizations.localeOf(context).languageCode,
            forceRefresh: true,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    if (_ownsBloc) {
      _bloc.close();
    }
    super.dispose();
  }

  void _navigateBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(_didCompleteDemoRefund);
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(_didCompleteDemoRefund);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }
    final colorScheme = Theme.of(context).colorScheme;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? colorScheme.error : AppColors.success,
        ),
      );
  }

  Future<void> _onSimulateRefundTapped(DemoRefundState state) async {
    final summary = state.cancellationSummary;
    if (summary == null) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final localeCode = Localizations.localeOf(context).languageCode;
    final formattedAmount = BookingL10nMapper.formatBdt(
      summary.refundAmountMinor,
      localeCode,
    );

    final confirmed = await ConfirmationDialog.show(
      context,
      icon: Icons.currency_exchange_rounded,
      title: l10n.refundStatusSimulateDialogTitle,
      description: l10n.refundStatusSimulateDialogMessage(formattedAmount),
      cancelLabel: l10n.cancelTicketGoBackButton,
      confirmLabel: l10n.refundStatusSimulateDialogConfirm,
    );

    if (confirmed != true || !mounted) {
      return;
    }

    _handledCompletionToast = false;
    _bloc.add(DemoRefundCompletionRequested(languageCode: localeCode));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          return;
        }
        _navigateBack();
      },
      child: BlocProvider<DemoRefundBloc>.value(
        value: _bloc,
        child: BlocConsumer<DemoRefundBloc, DemoRefundState>(
          listener: (BuildContext context, DemoRefundState state) {
            if (state.status == DemoRefundStatus.success &&
                !_handledCompletionToast) {
              _handledCompletionToast = true;
              _didCompleteDemoRefund = true;
              _showSnackBar(l10n.refundStatusSimulateSuccessNotice);
            } else if (state.status == DemoRefundStatus.failure &&
                state.cancellationSummary != null) {
              _showSnackBar(
                TicketCancellationUiHelpers.refundFailureMessage(
                  l10n,
                  state.failureType,
                  state.failureCode,
                ),
                isError: true,
              );
            }
          },
          builder: (BuildContext context, DemoRefundState state) {
            return Scaffold(
              appBar: AppBar(
                title: Text(l10n.refundStatusTitle),
                leading: IconButton(
                  key: const Key('refund_status_back_button'),
                  icon: const Icon(Icons.arrow_back),
                  onPressed: state.isSubmitting ? null : _navigateBack,
                ),
                actions: <Widget>[
                  if (state.status != DemoRefundStatus.unauthenticated &&
                      state.status != DemoRefundStatus.initial)
                    IconButton(
                      key: const Key('refund_status_refresh_button'),
                      tooltip: l10n.refundStatusRefreshTooltip,
                      icon: const Icon(Icons.refresh_rounded),
                      onPressed: state.isLoading || state.isSubmitting
                          ? null
                          : () => _bloc.add(
                              DemoRefundRefreshRequested(
                                languageCode:
                                    _lastLocaleCode ??
                                    Localizations.localeOf(
                                      context,
                                    ).languageCode,
                              ),
                            ),
                    ),
                ],
              ),
              body: SafeArea(child: _buildBody(context, l10n, state)),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    DemoRefundState state,
  ) {
    switch (state.status) {
      case DemoRefundStatus.initial:
      case DemoRefundStatus.loading:
        return const LoadingView(key: Key('refund_status_loading_view'));
      case DemoRefundStatus.unauthenticated:
        return EmptyView(
          key: const Key('refund_status_unauthenticated_view'),
          icon: Icons.lock_outline_rounded,
          title: l10n.loginRequiredBadge,
          subtitle: l10n.refundStatusSignInSubtitle,
          actionLabel: l10n.login,
          onAction: () => GoRouter.maybeOf(context)?.go(RoutePath.login),
        );
      case DemoRefundStatus.failure:
        if (state.cancellationSummary == null) {
          return ErrorView(
            key: const Key('refund_status_error_view'),
            failureType: state.failureType ?? FailureType.unknown,
            message: TicketCancellationUiHelpers.refundFailureMessage(
              l10n,
              state.failureType,
              state.failureCode,
            ),
            onRetry: state.canRetry
                ? () => _bloc.add(
                    DemoRefundStarted(
                      ticketNumber: widget.args.ticketNumber,
                      languageCode:
                          _lastLocaleCode ??
                          Localizations.localeOf(context).languageCode,
                      forceRefresh: true,
                    ),
                  )
                : null,
          );
        }
        return _RefundLoadedBody(
          state: state,
          l10n: l10n,
          onSimulateRefund: () => _onSimulateRefundTapped(state),
          onBackToTicketDetails: _navigateBack,
        );
      case DemoRefundStatus.loaded:
      case DemoRefundStatus.submitting:
      case DemoRefundStatus.success:
        if (state.cancellationSummary == null) {
          return ErrorView(
            key: const Key('refund_status_error_view'),
            failureType: FailureType.notFound,
            message: l10n.refundStatusNotFoundError,
          );
        }
        return _RefundLoadedBody(
          state: state,
          l10n: l10n,
          onSimulateRefund: () => _onSimulateRefundTapped(state),
          onBackToTicketDetails: _navigateBack,
        );
    }
  }
}

class _RefundLoadedBody extends StatelessWidget {
  const _RefundLoadedBody({
    required this.state,
    required this.l10n,
    required this.onSimulateRefund,
    required this.onBackToTicketDetails,
  });

  final DemoRefundState state;
  final AppLocalizations l10n;
  final VoidCallback onSimulateRefund;
  final VoidCallback onBackToTicketDetails;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final localeCode = Localizations.localeOf(context).languageCode;
    final dateFmt = DateFormat.yMMMd(localeCode).add_jm();

    final summary = state.cancellationSummary!;
    final refundStatus = summary.refundStatus;
    final formattedAmount = BookingL10nMapper.formatBdt(
      summary.refundAmountMinor,
      localeCode,
    );

    final IconData mainIcon;
    final IconData badgeIcon;
    final Color haloColor;
    final Color mainColor;
    final Color badgeColor;
    final String heading;
    final String subtitle;
    final TicketBannerTone bannerTone;
    final String bannerMessage;

    switch (refundStatus) {
      case TicketRefundStatus.refundPendingDemo:
        mainIcon = Icons.schedule_rounded;
        badgeIcon = Icons.hourglass_top_rounded;
        haloColor = isDark
            ? AppColors.warningSurfaceDark
            : AppColors.warningSurfaceLight;
        mainColor = colorScheme.secondary;
        badgeColor = AppColors.warning;
        heading = l10n.refundStatusPendingTitle;
        subtitle = l10n.refundStatusPendingSubtitle;
        bannerTone = TicketBannerTone.warning;
        bannerMessage = l10n.refundStatusDemoPendingBanner;
      case TicketRefundStatus.refundCompletedDemo:
        mainIcon = Icons.schedule_rounded;
        badgeIcon = Icons.check_rounded;
        haloColor = isDark
            ? AppColors.darkIconBgBlue
            : AppColors.lightIconBgBlue;
        mainColor = colorScheme.secondary;
        badgeColor = AppColors.success;
        heading = l10n.refundStatusCompletedTitle;
        subtitle = l10n.refundStatusCompletedSubtitle;
        bannerTone = TicketBannerTone.success;
        bannerMessage = l10n.refundStatusDemoCompletedBanner;
      case TicketRefundStatus.noRefundApplicable:
        mainIcon = Icons.receipt_long_outlined;
        badgeIcon = Icons.remove_rounded;
        haloColor = isDark
            ? AppColors.destructiveSurfaceDark
            : AppColors.destructiveSurfaceLight;
        mainColor = colorScheme.onSurfaceVariant;
        badgeColor = colorScheme.onSurfaceVariant;
        heading = l10n.refundStatusNoRefundTitle;
        subtitle = l10n.refundStatusNoRefundSubtitle;
        bannerTone = TicketBannerTone.info;
        bannerMessage = l10n.refundStatusNoRefundBanner;
    }

    return SingleChildScrollView(
      key: const Key('refund_status_scroll_view'),
      padding: EdgeInsets.all(AppSpacing.lg.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: TicketStatusCircleBadge(
              mainIcon: mainIcon,
              badgeIcon: badgeIcon,
              haloColor: haloColor,
              mainColor: mainColor,
              badgeColor: badgeColor,
            ),
          ),
          AppSpacing.verticalLg,
          Text(
            heading,
            key: const Key('refund_status_heading'),
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          AppSpacing.verticalXs,
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          if (state.status == DemoRefundStatus.failure) ...<Widget>[
            AppSpacing.verticalMd,
            TicketDemoNoticeBanner(
              key: const Key('refund_status_inline_error_banner'),
              tone: TicketBannerTone.error,
              message: TicketCancellationUiHelpers.refundFailureMessage(
                l10n,
                state.failureType,
                state.failureCode,
              ),
            ),
          ],
          AppSpacing.verticalLg,
          AppCard(
            key: const Key('refund_status_summary_card'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            backgroundColor: isDark
                ? AppColors.darkIconBgBlue
                : AppColors.lightIconBgBlue,
            child: Column(
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.schedule_rounded,
                      size: 22.sp,
                      color: colorScheme.secondary,
                    ),
                    AppSpacing.horizontalSm,
                    Text(
                      l10n.refundStatusAmountLabel,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                AppSpacing.verticalXs,
                Text(
                  formattedAmount,
                  key: const Key('refund_status_amount_text'),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.primary,
                  ),
                ),
                AppSpacing.verticalXs,
                Text(
                  l10n.cancelTicketRefundPercentOfFare(summary.refundPercentage),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AppSpacing.verticalMd,
                Divider(height: 1.0, color: colorScheme.outlineVariant),
                AppSpacing.verticalSm,
                TicketDetailsKeyValueRow(
                  label: l10n.refundStatusCancelledDateLabel,
                  value: dateFmt.format(summary.cancelledAt.toLocal()),
                ),
                if (state.ticketNumber != null)
                  TicketDetailsKeyValueRow(
                    label: l10n.ticketNumberLabel,
                    value: state.ticketNumber!,
                  ),
                if (state.bookingNumber != null)
                  TicketDetailsKeyValueRow(
                    label: l10n.refundStatusBookingNumberLabel,
                    value: state.bookingNumber!,
                  ),
                if (state.originalTicketPriceMinor != null)
                  TicketDetailsKeyValueRow(
                    label: l10n.refundStatusOriginalTicketPriceLabel,
                    value: BookingL10nMapper.formatBdt(
                      state.originalTicketPriceMinor!,
                      localeCode,
                    ),
                  ),
                if (state.bookingPaymentStatus != null)
                  TicketDetailsKeyValueRow(
                    label: l10n.refundStatusPaymentStatusLabel,
                    value: TicketDetailsL10nHelper.bookingPaymentStatusLabel(
                      l10n,
                      state.bookingPaymentStatus!,
                    ),
                  ),
                TicketDetailsKeyValueRow(
                  label: l10n.ticketDetailsRefundStatusLabel,
                  value: TicketDetailsL10nHelper.refundStatusLabel(
                    l10n,
                    refundStatus,
                  ),
                  isEmphasized: true,
                ),
                if (summary.reason != null && summary.reason!.isNotEmpty)
                  TicketDetailsKeyValueRow(
                    label: l10n.ticketDetailsCancelReasonLabel,
                    value: summary.reason!,
                  ),
              ],
            ),
          ),
          AppSpacing.verticalMd,
          TicketDemoNoticeBanner(
            key: const Key('refund_status_demo_banner'),
            tone: bannerTone,
            message: bannerMessage,
          ),
          AppSpacing.verticalXl,
          if (state.canSimulateCompletion || state.isSubmitting) ...<Widget>[
            Semantics(
              button: true,
              label: l10n.refundStatusSimulateButton,
              child: AppPrimaryButton(
                key: const Key('refund_status_simulate_button'),
                label: l10n.refundStatusSimulateButton,
                leadingIcon: Icons.check_circle_outline_rounded,
                isLoading: state.isSubmitting,
                onPressed: state.isSubmitting ? null : onSimulateRefund,
              ),
            ),
            AppSpacing.verticalSm,
          ],
          Semantics(
            button: true,
            label: l10n.refundStatusBackToTicketsButton,
            child: AppSecondaryButton(
              key: const Key('refund_status_back_to_details_button'),
              label: l10n.refundStatusBackToTicketsButton,
              onPressed: state.isSubmitting ? null : onBackToTicketDetails,
            ),
          ),
        ],
      ),
    );
  }
}
