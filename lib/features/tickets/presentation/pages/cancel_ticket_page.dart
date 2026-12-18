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
import 'package:jatra_nova/core/utils/ticket_mutation_signal.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/tickets/domain/entities/guest_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_cancellation_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/ticket_cancellation_state.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_cancellation_ui_helpers.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_l10n_helper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Result returned when `CancelTicketPage` completes cancellation and pops
/// back to `TicketDetailsPage` so the caller can refresh & open Refund Status.
const String kCancelTicketOpenRefundResult = 'open_refund_status';

/// Authenticated Ticket Cancellation page (`Phase 2.6A Step 5`, ref `031318.png`).
///
/// Displays BLoC-evaluated preview details (`D1`–`D4`, `D7B`), policy tiers
/// (`24+ hrs: 100%`, `6–24 hrs: 75%`, `< 6 hrs: 0%`), optional reason input,
/// and a destructive [ConfirmationDialog] (`120424.png`) before atomic SQLite
/// cancellation. Zero refund calculations occur inside the widget layer.
class CancelTicketPage extends StatefulWidget {
  const CancelTicketPage({
    super.key,
    required this.args,
    this.cancellationBloc,
  });

  final CancelTicketArgs args;

  /// Optional test-injected BLoC; defaults to [getIt<TicketCancellationBloc>()].
  final TicketCancellationBloc? cancellationBloc;

  @override
  State<CancelTicketPage> createState() => _CancelTicketPageState();
}

class _CancelTicketPageState extends State<CancelTicketPage> {
  late final TicketCancellationBloc _bloc;
  late final bool _ownsBloc;
  final TextEditingController _reasonController = TextEditingController();
  String? _reasonValidationError;
  bool _handledSuccessNavigation = false;

  @override
  void initState() {
    super.initState();
    _ownsBloc = widget.cancellationBloc == null;
    _bloc = widget.cancellationBloc ?? getIt<TicketCancellationBloc>();
    if (_ownsBloc) {
      _bloc.add(
        TicketCancellationStarted(ticketNumber: widget.args.ticketNumber),
      );
    }
  }

  @override
  void didUpdateWidget(covariant CancelTicketPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.args.ticketNumber != widget.args.ticketNumber) {
      _reasonController.clear();
      _reasonValidationError = null;
      _handledSuccessNavigation = false;
      if (_ownsBloc) {
        _bloc.add(
          TicketCancellationStarted(
            ticketNumber: widget.args.ticketNumber,
            forceRefresh: true,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    if (_ownsBloc) {
      _bloc.close();
    }
    super.dispose();
  }

  void _goBack([Object? result]) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(result);
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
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

  Future<void> _onConfirmCancelTapped(
    CancellationPreviewEntity preview,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final trimmedReason = _reasonController.text.trim();
    if (trimmedReason.length > TicketCancellationUiHelpers.maxReasonLength) {
      setState(() {
        _reasonValidationError = l10n.cancelTicketReasonTooLongError(
          TicketCancellationUiHelpers.maxReasonLength,
        );
      });
      return;
    }
    if (_reasonValidationError != null) {
      setState(() => _reasonValidationError = null);
    }

    final localeCode = Localizations.localeOf(context).languageCode;
    final percent = preview.refundPercentage ?? 0;
    final formattedRefund = BookingL10nMapper.formatBdt(
      preview.estimatedRefundAmountMinor ?? 0,
      localeCode,
    );

    final confirmed = await ConfirmationDialog.show(
      context,
      icon: Icons.warning_amber_rounded,
      title: l10n.cancelTicketDialogTitle,
      description:
          '${l10n.cancelTicketDialogMessage}\n\n${l10n.cancelTicketDialogRefundNote(formattedRefund, percent)}',
      cancelLabel: l10n.cancelTicketDialogKeepAction,
      confirmLabel: l10n.cancelTicketDialogConfirmAction,
      isDestructive: true,
    );

    if (confirmed != true || !mounted) {
      return;
    }

    _bloc.add(
      TicketCancellationSubmitted(
        reason: trimmedReason.isEmpty ? null : trimmedReason,
        languageCode: localeCode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return BlocProvider<TicketCancellationBloc>.value(
      value: _bloc,
      child: BlocConsumer<TicketCancellationBloc, TicketCancellationState>(
        listener: (BuildContext context, TicketCancellationState state) {
          if (state.status == TicketCancellationStatus.success &&
              state.result != null &&
              !_handledSuccessNavigation) {
            _handledSuccessNavigation = true;
            if (getIt.isRegistered<TicketMutationSignal>()) {
              getIt<TicketMutationSignal>().notifyChanged();
            }
            _showSnackBar(l10n.cancelTicketSuccessNotice);
            final router = GoRouter.maybeOf(context);
            if (router != null && router.canPop()) {
              router.pop(kCancelTicketOpenRefundResult);
            } else if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop(kCancelTicketOpenRefundResult);
            }
          }
        },
        builder: (BuildContext context, TicketCancellationState state) {
          return Scaffold(
            appBar: AppBar(
              title: Text(l10n.cancelTicketTitle),
              leading: IconButton(
                key: const Key('cancel_ticket_back_button'),
                icon: const Icon(Icons.arrow_back),
                onPressed: state.isSubmitting ? null : () => _goBack(),
              ),
            ),
            body: SafeArea(child: _buildBody(context, l10n, state)),
          );
        },
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    TicketCancellationState state,
  ) {
    switch (state.status) {
      case TicketCancellationStatus.initial:
      case TicketCancellationStatus.loadingPreview:
        return const LoadingView(key: Key('cancel_ticket_loading_view'));
      case TicketCancellationStatus.unauthenticated:
        return EmptyView(
          key: const Key('cancel_ticket_unauthenticated_view'),
          icon: Icons.lock_outline_rounded,
          title: l10n.loginRequiredBadge,
          subtitle: l10n.cancelTicketSignInSubtitle,
          actionLabel: l10n.login,
          onAction: () => GoRouter.maybeOf(context)?.go(RoutePath.login),
        );
      case TicketCancellationStatus.failure:
        return ErrorView(
          key: const Key('cancel_ticket_error_view'),
          failureType: state.failureType ?? FailureType.unknown,
          message: TicketCancellationUiHelpers.cancellationFailureMessage(
            l10n,
            state.failureType,
            state.failureCode,
          ),
          onRetry: state.canRetry
              ? () => _bloc.add(
                  TicketCancellationStarted(
                    ticketNumber: widget.args.ticketNumber,
                    forceRefresh: true,
                  ),
                )
              : null,
        );
      case TicketCancellationStatus.success:
        final result = state.result;
        if (result == null) {
          return const LoadingView(key: Key('cancel_ticket_loading_view'));
        }
        return _CancelSuccessFallbackView(
          result: result,
          l10n: l10n,
          onOpenRefundStatus: () => GoRouter.maybeOf(context)?.push(
            RoutePath.refundStatus,
            extra: RefundStatusArgs(ticketNumber: result.ticketNumber),
          ),
          onGoBack: () => _goBack(kCancelTicketOpenRefundResult),
        );
      case TicketCancellationStatus.previewLoaded:
      case TicketCancellationStatus.submitting:
        final preview = state.preview;
        if (preview == null) {
          return const LoadingView(key: Key('cancel_ticket_loading_view'));
        }
        if (!preview.isEligible) {
          return _IneligiblePreviewView(
            preview: preview,
            l10n: l10n,
            onGoBack: () => _goBack(),
          );
        }
        return _EligiblePreviewBody(
          preview: preview,
          l10n: l10n,
          isSubmitting: state.isSubmitting,
          reasonController: _reasonController,
          reasonValidationError: _reasonValidationError,
          onReasonChanged: (_) {
            if (_reasonValidationError != null &&
                _reasonController.text.trim().length <=
                    TicketCancellationUiHelpers.maxReasonLength) {
              setState(() => _reasonValidationError = null);
            }
          },
          onConfirmCancel: () => _onConfirmCancelTapped(preview),
          onGoBack: () => _goBack(),
        );
    }
  }
}

class _EligiblePreviewBody extends StatelessWidget {
  const _EligiblePreviewBody({
    required this.preview,
    required this.l10n,
    required this.isSubmitting,
    required this.reasonController,
    required this.reasonValidationError,
    required this.onReasonChanged,
    required this.onConfirmCancel,
    required this.onGoBack,
  });

  final CancellationPreviewEntity preview;
  final AppLocalizations l10n;
  final bool isSubmitting;
  final TextEditingController reasonController;
  final String? reasonValidationError;
  final ValueChanged<String> onReasonChanged;
  final VoidCallback onConfirmCancel;
  final VoidCallback onGoBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final localeCode = Localizations.localeOf(context).languageCode;
    final dateFmt = DateFormat.yMMMd(localeCode).add_jm();

    final percent = preview.refundPercentage ?? 0;
    final amountMinor = preview.estimatedRefundAmountMinor ?? 0;
    final formattedAmount = BookingL10nMapper.formatBdt(amountMinor, localeCode);
    final formattedOriginal = BookingL10nMapper.formatBdt(
      preview.originalTicketPriceMinor,
      localeCode,
    );
    final isZeroRefund = percent == 0 || amountMinor == 0;

    return SingleChildScrollView(
      key: const Key('cancel_ticket_scroll_view'),
      padding: EdgeInsets.all(AppSpacing.lg.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: TicketStatusCircleBadge(
              mainIcon: Icons.calendar_today_rounded,
              badgeIcon: Icons.close_rounded,
              haloColor: isDark
                  ? AppColors.destructiveSurfaceDark
                  : AppColors.destructiveSurfaceLight,
              mainColor: colorScheme.primary,
              badgeColor: AppColors.error,
            ),
          ),
          AppSpacing.verticalLg,
          Text(
            l10n.cancelTicketHeading,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          AppSpacing.verticalXs,
          Text(
            l10n.cancelTicketSubtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          AppSpacing.verticalLg,
          AppCard(
            key: const Key('cancel_ticket_refund_preview_card'),
            padding: const EdgeInsets.all(AppSpacing.lg),
            backgroundColor: isDark
                ? AppColors.darkIconBgBlue
                : AppColors.lightIconBgBlue,
            child: Column(
              children: <Widget>[
                Text(
                  l10n.cancelTicketRefundAmountTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AppSpacing.verticalXs,
                Text(
                  formattedAmount,
                  key: const Key('cancel_ticket_estimated_refund_amount'),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isZeroRefund
                        ? colorScheme.onSurface
                        : colorScheme.primary,
                  ),
                ),
                AppSpacing.verticalXs,
                Text(
                  l10n.cancelTicketRefundPercentOfFare(percent),
                  key: const Key('cancel_ticket_refund_percent_text'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                AppSpacing.verticalMd,
                Divider(height: 1.0, color: colorScheme.outlineVariant),
                AppSpacing.verticalSm,
                TicketDetailsKeyValueRow(
                  label: l10n.ticketNumberLabel,
                  value: preview.ticketNumber,
                ),
                TicketDetailsKeyValueRow(
                  label: l10n.cancelTicketOriginalFareLabel,
                  value: formattedOriginal,
                ),
                TicketDetailsKeyValueRow(
                  label: l10n.cancelTicketCutoffLabel,
                  value: dateFmt.format(preview.leg1DepartureAt.toLocal()),
                ),
              ],
            ),
          ),
          if (preview.bookingType == BookingType.connecting) ...<Widget>[
            AppSpacing.verticalMd,
            TicketDemoNoticeBanner(
              key: const Key('cancel_ticket_connecting_notice'),
              tone: TicketBannerTone.info,
              message: l10n.cancelTicketConnectingNotice,
            ),
          ],
          if (isZeroRefund) ...<Widget>[
            AppSpacing.verticalMd,
            TicketDemoNoticeBanner(
              key: const Key('cancel_ticket_zero_refund_banner'),
              tone: TicketBannerTone.warning,
              message:
                  '${l10n.cancelTicketZeroRefundTitle}: ${l10n.cancelTicketZeroRefundNotice}',
            ),
          ],
          AppSpacing.verticalLg,
          _PolicyBreakdownCard(preview: preview, l10n: l10n),
          AppSpacing.verticalLg,
          Text(
            l10n.cancelTicketReasonLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          AppSpacing.verticalSm,
          TextField(
            key: const Key('cancel_ticket_reason_input'),
            controller: reasonController,
            enabled: !isSubmitting,
            maxLength: TicketCancellationUiHelpers.maxReasonLength,
            maxLines: 3,
            minLines: 2,
            onChanged: onReasonChanged,
            decoration: InputDecoration(
              hintText: l10n.cancelTicketReasonHint(
                TicketCancellationUiHelpers.maxReasonLength,
              ),
              errorText: reasonValidationError,
            ),
          ),
          AppSpacing.verticalMd,
          TicketDemoNoticeBanner(
            key: const Key('cancel_ticket_demo_disclaimer'),
            tone: TicketBannerTone.info,
            message: l10n.cancelTicketDemoDisclaimer,
          ),
          AppSpacing.verticalXl,
          Semantics(
            button: true,
            label: l10n.cancelTicketConfirmButton,
            child: AppPrimaryButton(
              key: const Key('cancel_ticket_confirm_button'),
              label: l10n.cancelTicketConfirmButton,
              leadingIcon: Icons.cancel_outlined,
              isDestructive: true,
              isLoading: isSubmitting,
              onPressed: isSubmitting ? null : onConfirmCancel,
            ),
          ),
          AppSpacing.verticalSm,
          Semantics(
            button: true,
            label: l10n.cancelTicketGoBackButton,
            child: AppSecondaryButton(
              key: const Key('cancel_ticket_go_back_button'),
              label: l10n.cancelTicketGoBackButton,
              onPressed: isSubmitting ? null : onGoBack,
            ),
          ),
        ],
      ),
    );
  }
}

class _PolicyBreakdownCard extends StatelessWidget {
  const _PolicyBreakdownCard({required this.preview, required this.l10n});

  final CancellationPreviewEntity preview;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final policy = preview.policyConfig;
    final activePercent = preview.refundPercentage;

    return AppCard(
      key: const Key('cancel_ticket_policy_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.cancellationPolicyTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: colorScheme.onSurface,
            ),
          ),
          AppSpacing.verticalSm,
          _PolicyTierRow(
            label: l10n.cancellationTier24h,
            percentLabel: l10n.refundPercentageLabel(
              policy.fullRefundPercentage,
            ),
            isCurrentTier: activePercent == policy.fullRefundPercentage,
          ),
          AppSpacing.verticalXs,
          _PolicyTierRow(
            label: l10n.cancellationTier6h,
            percentLabel: l10n.refundPercentageLabel(
              policy.partialRefundPercentage,
            ),
            isCurrentTier: activePercent == policy.partialRefundPercentage,
          ),
          AppSpacing.verticalXs,
          _PolicyTierRow(
            label: l10n.cancellationTierUnder6h,
            percentLabel: l10n.refundPercentageLabel(
              policy.lateCancelPercentage,
            ),
            isCurrentTier: activePercent == policy.lateCancelPercentage,
          ),
        ],
      ),
    );
  }
}

class _PolicyTierRow extends StatelessWidget {
  const _PolicyTierRow({
    required this.label,
    required this.percentLabel,
    required this.isCurrentTier,
  });

  final String label;
  final String percentLabel;
  final bool isCurrentTier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(
          Icons.check_circle_rounded,
          size: 18.sp,
          color: isCurrentTier ? AppColors.success : colorScheme.onSurfaceVariant,
        ),
        AppSpacing.horizontalSm,
        Expanded(
          child: Text(
            '$label: $percentLabel',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: isCurrentTier ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _IneligiblePreviewView extends StatelessWidget {
  const _IneligiblePreviewView({
    required this.preview,
    required this.l10n,
    required this.onGoBack,
  });

  final CancellationPreviewEntity preview;
  final AppLocalizations l10n;
  final VoidCallback onGoBack;

  @override
  Widget build(BuildContext context) {
    final message = TicketCancellationUiHelpers.ineligibilityMessage(
      l10n,
      preview.ineligibilityReason,
    );
    return Padding(
      key: const Key('cancel_ticket_ineligible_view'),
      padding: EdgeInsets.all(AppSpacing.lg.w),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          EmptyView(
            icon: Icons.block_rounded,
            title: l10n.cancelTicketIneligibleTitle,
            subtitle: message,
            actionLabel: l10n.cancelTicketGoBackButton,
            onAction: onGoBack,
          ),
        ],
      ),
    );
  }
}

class _CancelSuccessFallbackView extends StatelessWidget {
  const _CancelSuccessFallbackView({
    required this.result,
    required this.l10n,
    required this.onOpenRefundStatus,
    required this.onGoBack,
  });

  final CancelTicketResultEntity result;
  final AppLocalizations l10n;
  final VoidCallback onOpenRefundStatus;
  final VoidCallback onGoBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final localeCode = Localizations.localeOf(context).languageCode;
    final amountFormatted = BookingL10nMapper.formatBdt(
      result.refundAmountMinor,
      localeCode,
    );

    return SingleChildScrollView(
      key: const Key('cancel_ticket_success_card'),
      padding: EdgeInsets.all(AppSpacing.lg.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TicketDemoNoticeBanner(
            tone: TicketBannerTone.success,
            message: l10n.cancelTicketSuccessNotice,
          ),
          AppSpacing.verticalLg,
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  result.ticketNumber,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                AppSpacing.verticalSm,
                TicketDetailsKeyValueRow(
                  label: l10n.ticketDetailsRefundAmountLabel(
                    result.refundPercentage,
                  ),
                  value: amountFormatted,
                  isEmphasized: true,
                ),
                TicketDetailsKeyValueRow(
                  label: l10n.ticketDetailsRefundStatusLabel,
                  value: TicketDetailsL10nHelper.refundStatusLabel(
                    l10n,
                    result.refundStatus,
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.verticalLg,
          AppPrimaryButton(
            key: const Key('cancel_ticket_view_refund_button'),
            label: l10n.ticketDetailsViewRefundStatusButton,
            onPressed: onOpenRefundStatus,
          ),
          AppSpacing.verticalSm,
          AppSecondaryButton(
            label: l10n.cancelTicketGoBackButton,
            onPressed: onGoBack,
          ),
        ],
      ),
    );
  }
}
