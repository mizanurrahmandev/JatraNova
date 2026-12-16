import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/utils/ticket_mutation_signal.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_route_args.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_state.dart';
import 'package:jatra_nova/features/handover/presentation/widgets/ticket_flex_ui_helpers.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

LocaleBloc? _watchOptionalLocaleBloc(BuildContext context) {
  try {
    return BlocProvider.of<LocaleBloc>(context, listen: true);
  } catch (_) {
    return null;
  }
}

/// Protected Ticket Flex request creation screen (`Phase 2.6B Step 6`, refs
/// `032440.png`, `032501.png`, `032520.png`).
class TicketFlexCreatePage extends StatefulWidget {
  const TicketFlexCreatePage({super.key, required this.args, this.senderBloc});

  final TicketFlexCreateArgs args;
  final TicketFlexSenderBloc? senderBloc;

  @override
  State<TicketFlexCreatePage> createState() => _TicketFlexCreatePageState();
}

class _TicketFlexCreatePageState extends State<TicketFlexCreatePage> {
  late final TicketFlexSenderBloc _bloc;
  late final bool _ownsBloc;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();

  String? _nameError;
  String? _mobileError;
  String? _messageError;
  String? _lastLocaleCode;
  bool _didCreateRequest = false;

  @override
  void initState() {
    super.initState();
    _ownsBloc = widget.senderBloc == null;
    _bloc = widget.senderBloc ?? getIt<TicketFlexSenderBloc>();
    _messageController.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.args.isValid) {
      return;
    }
    final localeCode = Localizations.localeOf(context).languageCode;
    if (_lastLocaleCode == null) {
      _lastLocaleCode = localeCode;
      if (_ownsBloc) {
        _bloc.add(
          TicketFlexSenderEligibilityRequested(
            ticketNumber: widget.args.ticketNumber.trim(),
            languageCode: localeCode,
          ),
        );
      }
      return;
    }
    if (_lastLocaleCode != localeCode && _ownsBloc) {
      _lastLocaleCode = localeCode;
      _bloc.add(
        TicketFlexSenderEligibilityRequested(
          ticketNumber: widget.args.ticketNumber.trim(),
          languageCode: localeCode,
        ),
      );
    }
  }

  @override
  void didUpdateWidget(covariant TicketFlexCreatePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.args.ticketNumber != widget.args.ticketNumber) {
      _didCreateRequest = false;
      _nameError = null;
      _mobileError = null;
      _messageError = null;
      if (_ownsBloc && widget.args.isValid) {
        final localeCode = Localizations.localeOf(context).languageCode;
        _bloc.add(
          TicketFlexSenderEligibilityRequested(
            ticketNumber: widget.args.ticketNumber.trim(),
            languageCode: localeCode,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _messageController.dispose();
    if (_ownsBloc) {
      _bloc.close();
    }
    super.dispose();
  }

  void _navigateBack() {
    final result = _didCreateRequest ? true : null;
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop(result);
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
      return;
    }
    router?.go(RoutePath.myTickets);
  }

  Future<void> _submit(
    AppLocalizations l10n,
    String localeCode,
    TicketFlexEligibilityEntity eligibility,
  ) async {
    final trimmedName = _nameController.text.trim();
    final trimmedMobile = _mobileController.text.trim();
    final trimmedMessage = _messageController.text.trim();

    String? nextNameError;
    String? nextMobileError;
    String? nextMessageError;

    if (trimmedName.isEmpty) {
      nextNameError = l10n.ticketFlexReceiverNameRequiredError;
    }
    if (trimmedMobile.isEmpty) {
      nextMobileError = l10n.phoneRequiredError;
    } else if (TicketFlexUiHelpers.normalizeBdMobile(trimmedMobile) == null) {
      nextMobileError = l10n.phoneInvalidError;
    }
    if (trimmedMessage.length > TicketFlexUiHelpers.maxOptionalMessageLength) {
      nextMessageError = l10n.ticketFlexOptionalMessageMaxError;
    }

    setState(() {
      _nameError = nextNameError;
      _mobileError = nextMobileError;
      _messageError = nextMessageError;
    });

    if (nextNameError != null ||
        nextMobileError != null ||
        nextMessageError != null) {
      return;
    }

    final confirmed = await ConfirmationDialog.show(
      context,
      title: l10n.ticketFlexSubmitConfirmTitle,
      description: l10n.ticketFlexSubmitConfirmDescription(
        eligibility.ticketNumber,
        trimmedName,
      ),
      confirmLabel: l10n.ticketFlexSubmitButton,
      cancelLabel: l10n.cancel,
      icon: Icons.swap_horiz_rounded,
    );

    if (confirmed != true || !mounted) {
      return;
    }

    _bloc.add(
      TicketFlexSenderCreateSubmitted(
        ticketNumber: eligibility.ticketNumber,
        receiverFullName: trimmedName,
        receiverMobile: trimmedMobile,
        optionalMessage: trimmedMessage.isEmpty ? null : trimmedMessage,
        languageCode: localeCode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final watchedLocale = _watchOptionalLocaleBloc(context);
    final localeCode =
        watchedLocale?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;

    if (!widget.args.isValid) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.ticketFlexCreateTitle)),
        body: SafeArea(
          child: ErrorView(
            key: const Key('ticket_flex_invalid_args_view'),
            failureType: FailureType.validation,
            message: l10n.ticketFlexInvalidArgsError,
            onRetry: _navigateBack,
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) {
          _navigateBack();
        }
      },
      child: BlocProvider<TicketFlexSenderBloc>.value(
        value: _bloc,
        child: MultiBlocListener(
          listeners: <BlocListener<dynamic, dynamic>>[
            if (watchedLocale != null)
              BlocListener<LocaleBloc, LocaleState>(
                listenWhen: (LocaleState prev, LocaleState curr) =>
                    prev.locale.languageCode != curr.locale.languageCode,
                listener: (BuildContext context, LocaleState next) {
                  if (_ownsBloc && widget.args.isValid) {
                    _bloc.add(
                      TicketFlexSenderEligibilityRequested(
                        ticketNumber: widget.args.ticketNumber.trim(),
                        languageCode: next.locale.languageCode,
                      ),
                    );
                  }
                },
              ),
            BlocListener<TicketFlexSenderBloc, TicketFlexSenderState>(
              listenWhen:
                  (TicketFlexSenderState prev, TicketFlexSenderState curr) =>
                      prev.status != curr.status,
              listener: (BuildContext context, TicketFlexSenderState state) {
                if (state.status == TicketFlexSenderStatus.createSucceeded) {
                  _didCreateRequest = true;
                  if (getIt.isRegistered<TicketMutationSignal>()) {
                    getIt<TicketMutationSignal>().notifyChanged();
                  }
                  final messenger = ScaffoldMessenger.maybeOf(context);
                  messenger?.hideCurrentSnackBar();
                  messenger?.showSnackBar(
                    SnackBar(
                      key: const Key('ticket_flex_create_success_snackbar'),
                      content: Text(l10n.ticketFlexCreateSuccessNotice),
                    ),
                  );
                }
              },
            ),
          ],
          child: Scaffold(
            appBar: AppBar(
              leading: IconButton(
                key: const Key('ticket_flex_create_back_button'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: _navigateBack,
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: Text(l10n.ticketFlexCreateTitle),
            ),
            body: SafeArea(
              child: BlocBuilder<TicketFlexSenderBloc, TicketFlexSenderState>(
                builder: (BuildContext context, TicketFlexSenderState state) {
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
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required TicketFlexSenderState state,
    required AppLocalizations l10n,
    required String localeCode,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (state.status == TicketFlexSenderStatus.unauthenticated) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppSpacing.lg.w),
          child: EmptyView(
            key: const Key('ticket_flex_create_unauthenticated_view'),
            icon: Icons.lock_outline_rounded,
            title: l10n.loginRequiredBadge,
            subtitle: l10n.ticketFlexSignInSubtitle,
            actionLabel: l10n.login,
            onAction: () => GoRouter.maybeOf(context)?.push(RoutePath.login),
          ),
        ),
      );
    }

    if ((state.status == TicketFlexSenderStatus.initial ||
            state.status == TicketFlexSenderStatus.loading) &&
        state.eligibility == null) {
      return LoadingView(
        key: const Key('ticket_flex_create_loading_view'),
        message: l10n.loading,
      );
    }

    final eligibility = state.eligibility;
    if (eligibility == null) {
      return ErrorView(
        key: const Key('ticket_flex_create_error_view'),
        failureType: state.failureType ?? FailureType.unknown,
        message: TicketFlexUiHelpers.errorMessage(
          l10n,
          state.failureType,
          state.failureCode,
        ),
        onRetry: () => _bloc.add(
          TicketFlexSenderEligibilityRequested(
            ticketNumber: widget.args.ticketNumber.trim(),
            languageCode: localeCode,
          ),
        ),
      );
    }

    if (state.status == TicketFlexSenderStatus.createSucceeded &&
        state.lastUpdatedRequest != null) {
      final created = state.lastUpdatedRequest!;
      return SingleChildScrollView(
        padding: EdgeInsets.all(AppSpacing.lg.w),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680.0),
            child: Column(
              key: const Key('ticket_flex_create_sent_summary'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AppCard(
                  child: Column(
                    children: <Widget>[
                      Icon(
                        Icons.hourglass_top_rounded,
                        size: 52.0,
                        color: AppColors.warning,
                      ),
                      AppSpacing.verticalMd,
                      Text(
                        l10n.ticketFlexStatusPending,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      AppSpacing.verticalXs,
                      Text(
                        l10n.ticketFlexReceiverNotice,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      AppSpacing.verticalMd,
                      TicketFlexKeyValueRow(
                        label: l10n.ticketFlexRequestIdLabel,
                        value: created.requestId,
                      ),
                      TicketFlexKeyValueRow(
                        label: l10n.ticketNumberLabel,
                        value: created.originalTicketNumber,
                      ),
                      TicketFlexKeyValueRow(
                        label: l10n.ticketFlexReceiverLabel,
                        value:
                            '${created.receiverNameSnapshot} (${created.receiverMobileSnapshot})',
                      ),
                    ],
                  ),
                ),
                AppSpacing.verticalMd,
                AppPrimaryButton(
                  key: const Key('ticket_flex_go_to_outgoing_button'),
                  label: l10n.ticketDetailsViewFlexStatusButton,
                  onPressed: () {
                    GoRouter.maybeOf(context)?.pushReplacement(
                      RoutePath.exchange,
                      extra: TicketFlexHubArgs(
                        initialTab: TicketFlexHubTab.outgoing,
                        highlightRequestId: created.requestId,
                      ),
                    );
                  },
                ),
                AppSpacing.verticalSm,
                AppSecondaryButton(
                  key: const Key('ticket_flex_back_to_ticket_button'),
                  label: l10n.refundStatusBackToTicketsButton,
                  onPressed: _navigateBack,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.all(AppSpacing.lg.w),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppCard(
                key: const Key('ticket_flex_create_ticket_card'),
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
                          eligibility.routeSummary,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        AppStatusBadge(
                          label: eligibility.isEligible
                              ? l10n.ticketFlexEligibilityEligibleBadge
                              : l10n.ticketFlexEligibilityIneligibleBadge,
                          tone: eligibility.isEligible
                              ? AppBadgeTone.success
                              : AppBadgeTone.warning,
                        ),
                      ],
                    ),
                    AppSpacing.verticalXs,
                    Text(
                      '${eligibility.operatorName} • ${eligibility.busName}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    AppSpacing.verticalSm,
                    TicketFlexKeyValueRow(
                      label: l10n.ticketNumberLabel,
                      value: eligibility.ticketNumber,
                    ),
                    TicketFlexKeyValueRow(
                      label: l10n.seatLabel,
                      value: eligibility.seatNumber,
                    ),
                    TicketFlexKeyValueRow(
                      label: l10n.departureLabel,
                      value: TicketFlexUiHelpers.formatDateTime(
                        eligibility.departureAt,
                        localeCode,
                      ),
                    ),
                    TicketFlexKeyValueRow(
                      label: l10n.refundStatusOriginalTicketPriceLabel,
                      value: TicketFlexUiHelpers.formatBdtFromMinor(
                        eligibility.originalTicketPriceMinor,
                        localeCode,
                      ),
                      isEmphasized: true,
                    ),
                    if (eligibility.cutoffDeadlineAt != null)
                      TicketFlexKeyValueRow(
                        label: l10n.ticketFlexCutoffDeadlineLabel,
                        value: TicketFlexUiHelpers.formatDateTime(
                          eligibility.cutoffDeadlineAt!,
                          localeCode,
                        ),
                      ),
                  ],
                ),
              ),
              AppSpacing.verticalMd,
              if (!eligibility.isEligible) ...<Widget>[
                TicketFlexNoticeBanner(
                  tone: TicketFlexBannerTone.warning,
                  message: TicketFlexUiHelpers.ineligibilityMessage(
                    l10n,
                    eligibility.ineligibilityReason,
                  ),
                ),
                if (eligibility.activeRequestStatus ==
                        TicketFlexStatus.pending ||
                    eligibility.activeRequestStatus ==
                        TicketFlexStatus.approved) ...<Widget>[
                  AppSpacing.verticalMd,
                  AppPrimaryButton(
                    key: const Key('ticket_flex_manage_existing_button'),
                    label: l10n.ticketDetailsViewFlexStatusButton,
                    onPressed: () {
                      GoRouter.maybeOf(context)?.push(
                        RoutePath.exchange,
                        extra: const TicketFlexHubArgs(
                          initialTab: TicketFlexHubTab.outgoing,
                        ),
                      );
                    },
                  ),
                ],
              ] else ...<Widget>[
                if (eligibility.revenueSplitPreview != null) ...<Widget>[
                  TicketFlexRevenueSplitCard(
                    split: eligibility.revenueSplitPreview!,
                    l10n: l10n,
                    languageCode: localeCode,
                  ),
                  AppSpacing.verticalMd,
                ],
                AppCard(
                  key: const Key('ticket_flex_receiver_form_card'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        l10n.ticketFlexReceiverFormTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      AppSpacing.verticalMd,
                      TextField(
                        key: const Key('ticket_flex_receiver_name_field'),
                        controller: _nameController,
                        enabled: !state.isCreating,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: l10n.ticketFlexReceiverNameLabel,
                          hintText: l10n.ticketFlexReceiverNameHint,
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                          errorText: _nameError,
                        ),
                      ),
                      AppSpacing.verticalMd,
                      TextField(
                        key: const Key('ticket_flex_receiver_mobile_field'),
                        controller: _mobileController,
                        enabled: !state.isCreating,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: l10n.ticketFlexReceiverMobileLabel,
                          hintText: l10n.ticketFlexReceiverMobileHint,
                          prefixIcon: const Icon(Icons.phone_outlined),
                          errorText: _mobileError,
                        ),
                      ),
                      AppSpacing.verticalMd,
                      TextField(
                        key: const Key('ticket_flex_optional_message_field'),
                        controller: _messageController,
                        enabled: !state.isCreating,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: l10n.ticketFlexOptionalMessageLabel,
                          hintText: l10n.ticketFlexOptionalMessageHint,
                          errorText: _messageError,
                          counterText: l10n.ticketFlexMessageLengthCount(
                            _messageController.text.trim().length,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.verticalMd,
                TicketFlexNoticeBanner(
                  tone: TicketFlexBannerTone.info,
                  message: l10n.ticketFlexReceiverNotice,
                ),
                if (state.status == TicketFlexSenderStatus.failure &&
                    state.failureType != null) ...<Widget>[
                  AppSpacing.verticalMd,
                  TicketFlexNoticeBanner(
                    key: const Key('ticket_flex_create_inline_error'),
                    tone: TicketFlexBannerTone.error,
                    message: TicketFlexUiHelpers.errorMessage(
                      l10n,
                      state.failureType,
                      state.failureCode,
                    ),
                  ),
                ],
                AppSpacing.verticalLg,
                AppPrimaryButton(
                  key: const Key('ticket_flex_submit_button'),
                  label: l10n.ticketFlexSubmitButton,
                  isLoading: state.isCreating,
                  onPressed: state.isCreating
                      ? null
                      : () => _submit(l10n, localeCode, eligibility),
                ),
                AppSpacing.verticalSm,
                Text(
                  l10n.ticketFlexDemoDisclaimer,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
