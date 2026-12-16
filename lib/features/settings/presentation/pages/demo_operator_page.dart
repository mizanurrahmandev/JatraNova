import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_bloc.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_event.dart';
import 'package:jatra_nova/features/settings/presentation/bloc/demo_operator_flex_state.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

LocaleBloc? _watchOperatorLocaleBloc(BuildContext context) {
  try {
    return BlocProvider.of<LocaleBloc>(context, listen: true);
  } catch (_) {
    return null;
  }
}

/// Simulated Demo Operator review screen for pending Ticket Flex requests
/// (`D6`, `Q-06`; accessible from Settings / Profile).
class DemoOperatorPage extends StatefulWidget {
  const DemoOperatorPage({super.key, this.operatorBloc});

  final DemoOperatorFlexBloc? operatorBloc;

  @override
  State<DemoOperatorPage> createState() => _DemoOperatorPageState();
}

class _DemoOperatorPageState extends State<DemoOperatorPage> {
  late final DemoOperatorFlexBloc _bloc;
  late final bool _ownsBloc;
  String? _lastLocaleCode;

  @override
  void initState() {
    super.initState();
    _ownsBloc = widget.operatorBloc == null;
    _bloc = widget.operatorBloc ?? getIt<DemoOperatorFlexBloc>();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localeCode = Localizations.localeOf(context).languageCode;
    if (_lastLocaleCode == null) {
      _lastLocaleCode = localeCode;
      if (_ownsBloc) {
        _bloc.add(DemoOperatorFlexStarted(languageCode: localeCode));
      }
      return;
    }
    if (_lastLocaleCode != localeCode && _ownsBloc) {
      _lastLocaleCode = localeCode;
      _bloc.add(DemoOperatorFlexRefreshRequested(languageCode: localeCode));
    }
  }

  @override
  void dispose() {
    if (_ownsBloc) {
      _bloc.close();
    }
    super.dispose();
  }

  Future<void> _confirmDecision(
    BuildContext context,
    AppLocalizations l10n,
    DemoOperatorFlexRequestEntity req,
    DemoOperatorFlexDecision decision,
    String localeCode,
  ) async {
    final isApprove = decision == DemoOperatorFlexDecision.approve;
    final confirmed = await ConfirmationDialog.show(
      context,
      title: isApprove
          ? l10n.demoOperatorApproveConfirmTitle
          : l10n.demoOperatorRejectConfirmTitle,
      description: isApprove
          ? l10n.demoOperatorApproveConfirmDescription(
              req.routeSummary,
              req.seatNumber,
            )
          : l10n.demoOperatorRejectConfirmDescription(
              req.routeSummary,
              req.seatNumber,
            ),
      confirmLabel: isApprove
          ? l10n.demoOperatorApproveButton
          : l10n.demoOperatorRejectButton,
      cancelLabel: l10n.cancel,
      isDestructive: !isApprove,
      icon: isApprove ? Icons.verified_outlined : Icons.cancel_outlined,
    );

    if (confirmed == true && mounted) {
      _bloc.add(
        DemoOperatorFlexDecisionSubmitted(
          requestId: req.requestId,
          decision: decision,
          languageCode: localeCode,
        ),
      );
    }
  }

  String _formatMinor(int minorAmount, String languageCode) {
    final isBangla = languageCode.toLowerCase().startsWith('bn');
    final locale = isBangla ? 'bn_BD' : 'en_US';
    final whole = minorAmount ~/ 100;
    final poisha = minorAmount % 100;
    if (poisha == 0) {
      return '৳ ${NumberFormat.decimalPattern(locale).format(whole)}';
    }
    return '৳ ${NumberFormat('#,##0.00', locale).format(minorAmount / 100)}';
  }

  String _formatDateTime(DateTime dt, String languageCode) {
    final locale = languageCode.toLowerCase().startsWith('bn') ? 'bn' : 'en';
    return DateFormat('EEE, MMM d, y • h:mm a', locale).format(dt.toLocal());
  }

  String _errorMessage(AppLocalizations l10n, FailureType? type, String? code) {
    return switch (code) {
      'cutoff_passed' || 'cutoff_expired' => l10n.ticketFlexErrorCutoffPassed,
      'request_not_pending' => l10n.ticketFlexErrorConflict,
      _ => switch (type) {
        FailureType.unauthorized => l10n.demoOperatorSignInSubtitle,
        FailureType.conflict => l10n.ticketFlexErrorConflict,
        FailureType.notEligible => l10n.ticketFlexIneligibleInvalidState,
        FailureType.notFound => l10n.ticketNotFoundSubtitle,
        _ => l10n.errorGeneric,
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final watchedLocale = _watchOperatorLocaleBloc(context);
    final localeCode =
        watchedLocale?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;

    return BlocProvider<DemoOperatorFlexBloc>.value(
      value: _bloc,
      child: MultiBlocListener(
        listeners: <BlocListener<dynamic, dynamic>>[
          if (watchedLocale != null)
            BlocListener<LocaleBloc, LocaleState>(
              listenWhen: (LocaleState prev, LocaleState curr) =>
                  prev.locale.languageCode != curr.locale.languageCode,
              listener: (BuildContext context, LocaleState curr) {
                if (_ownsBloc) {
                  _bloc.add(
                    DemoOperatorFlexRefreshRequested(
                      languageCode: curr.locale.languageCode,
                    ),
                  );
                }
              },
            ),
          BlocListener<DemoOperatorFlexBloc, DemoOperatorFlexState>(
            listenWhen:
                (DemoOperatorFlexState prev, DemoOperatorFlexState curr) =>
                    prev.status != curr.status ||
                    prev.lastDecision != curr.lastDecision,
            listener: (BuildContext context, DemoOperatorFlexState state) {
              if (state.status == DemoOperatorFlexStatus.decisionSucceeded &&
                  state.lastDecision != null) {
                final approved =
                    state.lastDecision!.status == TicketFlexStatus.approved;
                final messenger = ScaffoldMessenger.maybeOf(context);
                messenger?.hideCurrentSnackBar();
                messenger?.showSnackBar(
                  SnackBar(
                    key: const Key('demo_operator_decision_snackbar'),
                    content: Text(
                      approved
                          ? l10n.demoOperatorApprovedNotice
                          : l10n.demoOperatorRejectedNotice,
                    ),
                  ),
                );
              }
            },
          ),
        ],
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              key: const Key('demo_operator_back_button'),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () {
                final router = GoRouter.maybeOf(context);
                if (router != null && router.canPop()) {
                  router.pop();
                } else {
                  router?.go(RoutePath.profile);
                }
              },
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
            ),
            title: Text(l10n.demoOperatorTitle),
            actions: <Widget>[
              IconButton(
                key: const Key('demo_operator_refresh_button'),
                tooltip: l10n.refreshActionLabel,
                onPressed: () => _bloc.add(
                  DemoOperatorFlexRefreshRequested(languageCode: localeCode),
                ),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: SafeArea(
            child: BlocBuilder<DemoOperatorFlexBloc, DemoOperatorFlexState>(
              builder: (BuildContext context, DemoOperatorFlexState state) {
                return _buildBody(
                  context: context,
                  state: state,
                  l10n: l10n,
                  localeCode: localeCode,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required DemoOperatorFlexState state,
    required AppLocalizations l10n,
    required String localeCode,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;

    if (state.status == DemoOperatorFlexStatus.unauthenticated) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppSpacing.lg.w),
          child: EmptyView(
            key: const Key('demo_operator_unauthenticated_view'),
            icon: Icons.lock_outline_rounded,
            title: l10n.loginRequiredBadge,
            subtitle: l10n.demoOperatorSignInSubtitle,
            actionLabel: l10n.login,
            onAction: () => GoRouter.maybeOf(context)?.push(RoutePath.login),
          ),
        ),
      );
    }

    if ((state.status == DemoOperatorFlexStatus.initial ||
            state.status == DemoOperatorFlexStatus.loading) &&
        state.requests.isEmpty) {
      return LoadingView(
        key: const Key('demo_operator_loading_view'),
        message: l10n.loading,
      );
    }

    if (state.status == DemoOperatorFlexStatus.failure &&
        state.requests.isEmpty) {
      return ErrorView(
        key: const Key('demo_operator_error_view'),
        failureType: state.failureType ?? FailureType.unknown,
        message: _errorMessage(l10n, state.failureType, state.failureCode),
        onRetry: () =>
            _bloc.add(DemoOperatorFlexRetryRequested(languageCode: localeCode)),
      );
    }

    if (state.requests.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async {
          _bloc.add(DemoOperatorFlexRefreshRequested(languageCode: localeCode));
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(AppSpacing.lg.w),
          children: <Widget>[
            _OperatorDemoBanner(
              isDark: isDark,
              message: l10n.demoOperatorBannerNotice,
            ),
            AppSpacing.verticalLg,
            EmptyView(
              key: const Key('demo_operator_empty_view'),
              icon: Icons.fact_check_outlined,
              title: l10n.demoOperatorEmptyTitle,
              subtitle: l10n.demoOperatorEmptySubtitle,
            ),
          ],
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680.0),
        child: RefreshIndicator(
          onRefresh: () async {
            _bloc.add(
              DemoOperatorFlexRefreshRequested(languageCode: localeCode),
            );
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(AppSpacing.md.w),
            itemCount:
                state.requests.length +
                1 +
                (state.status == DemoOperatorFlexStatus.failure &&
                        state.failureType != null
                    ? 1
                    : 0),
            separatorBuilder: (_, _) => AppSpacing.verticalMd,
            itemBuilder: (BuildContext context, int index) {
              if (index == 0) {
                return _OperatorDemoBanner(
                  isDark: isDark,
                  message: l10n.demoOperatorBannerNotice,
                );
              }
              final hasInlineError =
                  state.status == DemoOperatorFlexStatus.failure &&
                  state.failureType != null;
              if (hasInlineError && index == 1) {
                return Container(
                  key: const Key('demo_operator_inline_error'),
                  padding: EdgeInsets.all(AppSpacing.md.w),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.destructiveSurfaceDark
                        : AppColors.destructiveSurfaceLight,
                    borderRadius: BorderRadius.circular(12.0),
                    border: Border.all(
                      color: AppColors.error.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    _errorMessage(l10n, state.failureType, state.failureCode),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                );
              }
              final req = state.requests[index - (hasInlineError ? 2 : 1)];
              final isDeciding = state.isDecidingRequest(req.requestId);
              return AppCard(
                key: Key('demo_operator_card_${req.requestId}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          req.routeSummary,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        AppStatusBadge(
                          label: l10n.ticketFlexStatusPending,
                          tone: AppBadgeTone.warning,
                        ),
                      ],
                    ),
                    AppSpacing.verticalXs,
                    Text(
                      '${req.operatorName} • ${req.busName}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    AppSpacing.verticalSm,
                    _OpKeyValue(
                      label: l10n.ticketNumberLabel,
                      value: req.originalTicketNumber,
                    ),
                    _OpKeyValue(label: l10n.seatLabel, value: req.seatNumber),
                    _OpKeyValue(
                      label: l10n.departureLabel,
                      value: _formatDateTime(req.departureAt, localeCode),
                    ),
                    _OpKeyValue(
                      label: l10n.ticketFlexCutoffDeadlineLabel,
                      value: _formatDateTime(req.cutoffDeadlineAt, localeCode),
                    ),
                    _OpKeyValue(
                      label: l10n.ticketFlexSenderLabel,
                      value: req.senderDisplayName,
                    ),
                    _OpKeyValue(
                      label: l10n.ticketFlexReceiverLabel,
                      value:
                          '${req.receiverNameSnapshot} (${req.receiverMobileSnapshot})',
                    ),
                    _OpKeyValue(
                      label: l10n.refundStatusOriginalTicketPriceLabel,
                      value: _formatMinor(
                        req.originalTicketPriceMinor,
                        localeCode,
                      ),
                    ),
                    if (req.optionalMessage != null &&
                        req.optionalMessage!.isNotEmpty)
                      _OpKeyValue(
                        label: l10n.ticketFlexMessageLabel,
                        value: req.optionalMessage!,
                      ),
                    AppSpacing.verticalMd,
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: AppSecondaryButton(
                            key: Key('demo_operator_reject_${req.requestId}'),
                            label: l10n.demoOperatorRejectButton,
                            onPressed: isDeciding
                                ? null
                                : () => _confirmDecision(
                                    context,
                                    l10n,
                                    req,
                                    DemoOperatorFlexDecision.reject,
                                    localeCode,
                                  ),
                          ),
                        ),
                        AppSpacing.horizontalSm,
                        Expanded(
                          child: AppPrimaryButton(
                            key: Key('demo_operator_approve_${req.requestId}'),
                            label: l10n.demoOperatorApproveButton,
                            isLoading: isDeciding,
                            onPressed: isDeciding
                                ? null
                                : () => _confirmDecision(
                                    context,
                                    l10n,
                                    req,
                                    DemoOperatorFlexDecision.approve,
                                    localeCode,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _OperatorDemoBanner extends StatelessWidget {
  const _OperatorDemoBanner({required this.isDark, required this.message});

  final bool isDark;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: EdgeInsets.all(AppSpacing.md.w),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkIconBgBlue : AppColors.lightIconBgBlue,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(
          color: colorScheme.secondary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.admin_panel_settings_outlined,
            size: 20.0,
            color: colorScheme.secondary,
          ),
          AppSpacing.horizontalSm,
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OpKeyValue extends StatelessWidget {
  const _OpKeyValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          AppSpacing.horizontalSm,
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
