import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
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
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_state.dart';
import 'package:jatra_nova/features/handover/presentation/widgets/ticket_flex_ui_helpers.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Authenticated receiver view for incoming Ticket Flex transfers (`D6`,
/// `D7B`; refs `032537.png`, `032600.png`).
///
/// Only shows the newly issued [replacementTicketNumber] to the authenticated
/// receiver after acceptance and never surfaces sender payment details, full
/// booking totals, unrelated passengers, or QR secrets.
class TicketFlexIncomingView extends StatelessWidget {
  const TicketFlexIncomingView({
    super.key,
    required this.localeCode,
    this.highlightRequestId,
  });

  final String localeCode;
  final String? highlightRequestId;

  Future<void> _confirmAccept(
    BuildContext context,
    AppLocalizations l10n,
    ReceiverTicketFlexRequestEntity req,
  ) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: l10n.ticketFlexAcceptConfirmTitle,
      description: l10n.ticketFlexAcceptConfirmDescription(
        req.senderDisplayName,
        req.routeSummary,
      ),
      confirmLabel: l10n.ticketFlexAcceptButton,
      cancelLabel: l10n.cancel,
      icon: Icons.check_circle_outline_rounded,
    );
    if (confirmed == true && context.mounted) {
      context.read<TicketFlexReceiverBloc>().add(
        TicketFlexReceiverAcceptSubmitted(
          requestId: req.requestId,
          languageCode: localeCode,
        ),
      );
    }
  }

  Future<void> _confirmDecline(
    BuildContext context,
    AppLocalizations l10n,
    ReceiverTicketFlexRequestEntity req,
  ) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: l10n.ticketFlexDeclineConfirmTitle,
      description: l10n.ticketFlexDeclineConfirmDescription(
        req.senderDisplayName,
      ),
      confirmLabel: l10n.ticketFlexDeclineButton,
      cancelLabel: l10n.cancel,
      isDestructive: true,
      icon: Icons.cancel_outlined,
    );
    if (confirmed == true && context.mounted) {
      context.read<TicketFlexReceiverBloc>().add(
        TicketFlexReceiverDeclineSubmitted(
          requestId: req.requestId,
          languageCode: localeCode,
        ),
      );
    }
  }

  void _openReplacementTicket(BuildContext context, String ticketNumber) {
    GoRouter.maybeOf(context)?.push(
      RoutePath.ticketDetails,
      extra: TicketDetailsArgs(ticketNumber: ticketNumber),
    );
  }

  void _goToMyTickets(BuildContext context) {
    if (getIt.isRegistered<TicketMutationSignal>()) {
      getIt<TicketMutationSignal>().notifyChanged();
    }
    GoRouter.maybeOf(context)?.go(RoutePath.myTickets);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return BlocConsumer<TicketFlexReceiverBloc, TicketFlexReceiverState>(
      listenWhen:
          (TicketFlexReceiverState prev, TicketFlexReceiverState curr) =>
              prev.status != curr.status,
      listener: (BuildContext context, TicketFlexReceiverState state) {
        if (state.status == TicketFlexReceiverStatus.acceptSucceeded) {
          if (getIt.isRegistered<TicketMutationSignal>()) {
            getIt<TicketMutationSignal>().notifyChanged();
          }
        } else if (state.status == TicketFlexReceiverStatus.declineSucceeded) {
          final messenger = ScaffoldMessenger.maybeOf(context);
          messenger?.hideCurrentSnackBar();
          messenger?.showSnackBar(
            SnackBar(
              key: const Key('ticket_flex_receiver_decline_snackbar'),
              content: Text(l10n.ticketFlexDeclineSuccessNotice),
            ),
          );
        }
      },
      builder: (BuildContext context, TicketFlexReceiverState state) {
        if (state.status == TicketFlexReceiverStatus.unauthenticated) {
          return Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(AppSpacing.lg.w),
              child: EmptyView(
                key: const Key('ticket_flex_incoming_unauthenticated_view'),
                icon: Icons.lock_outline_rounded,
                title: l10n.loginRequiredBadge,
                subtitle: l10n.ticketFlexSignInSubtitle,
                actionLabel: l10n.login,
                onAction: () =>
                    GoRouter.maybeOf(context)?.push(RoutePath.login),
              ),
            ),
          );
        }

        if ((state.status == TicketFlexReceiverStatus.initial ||
                state.status == TicketFlexReceiverStatus.loading) &&
            state.requests.isEmpty &&
            state.acceptResult == null) {
          return LoadingView(
            key: const Key('ticket_flex_incoming_loading_view'),
            message: l10n.loading,
          );
        }

        if (state.status == TicketFlexReceiverStatus.failure &&
            state.requests.isEmpty &&
            state.acceptResult == null) {
          return ErrorView(
            key: const Key('ticket_flex_incoming_error_view'),
            failureType: state.failureType ?? FailureType.unknown,
            message: TicketFlexUiHelpers.errorMessage(
              l10n,
              state.failureType,
              state.failureCode,
            ),
            onRetry: () => context.read<TicketFlexReceiverBloc>().add(
              TicketFlexReceiverRetryRequested(languageCode: localeCode),
            ),
          );
        }

        if (state.requests.isEmpty && state.acceptResult == null) {
          return RefreshIndicator(
            onRefresh: () async {
              context.read<TicketFlexReceiverBloc>().add(
                TicketFlexReceiverRefreshRequested(languageCode: localeCode),
              );
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(AppSpacing.lg.w),
              children: <Widget>[
                EmptyView(
                  key: const Key('ticket_flex_incoming_empty_view'),
                  icon: Icons.move_to_inbox_rounded,
                  title: l10n.ticketFlexIncomingEmptyTitle,
                  subtitle: l10n.ticketFlexIncomingEmptySubtitle,
                ),
              ],
            ),
          );
        }

        final headerWidgets = <Widget>[];
        if (state.status == TicketFlexReceiverStatus.failure &&
            state.failureType != null) {
          headerWidgets.add(
            TicketFlexNoticeBanner(
              key: const Key('ticket_flex_incoming_inline_error'),
              tone: TicketFlexBannerTone.error,
              message: TicketFlexUiHelpers.errorMessage(
                l10n,
                state.failureType,
                state.failureCode,
              ),
            ),
          );
        }
        if (state.acceptResult != null) {
          headerWidgets.add(
            _ReceiverAcceptSuccessCard(
              result: state.acceptResult!,
              l10n: l10n,
              localeCode: localeCode,
              onViewNewTicket: () => _openReplacementTicket(
                context,
                state.acceptResult!.replacementTicketNumber,
              ),
              onGoToMyTickets: () => _goToMyTickets(context),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            context.read<TicketFlexReceiverBloc>().add(
              TicketFlexReceiverRefreshRequested(languageCode: localeCode),
            );
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(AppSpacing.md.w),
            itemCount: headerWidgets.length + state.requests.length,
            separatorBuilder: (_, _) => AppSpacing.verticalMd,
            itemBuilder: (BuildContext context, int index) {
              if (index < headerWidgets.length) {
                return headerWidgets[index];
              }
              final req = state.requests[index - headerWidgets.length];
              return _ReceiverRequestCard(
                request: req,
                l10n: l10n,
                localeCode: localeCode,
                isHighlighted: highlightRequestId == req.requestId,
                isMutating: state.isMutatingRequest(req.requestId),
                onAccept: () => _confirmAccept(context, l10n, req),
                onDecline: () => _confirmDecline(context, l10n, req),
                onViewReplacementTicket: req.replacementTicketNumber == null
                    ? null
                    : () => _openReplacementTicket(
                        context,
                        req.replacementTicketNumber!,
                      ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ReceiverAcceptSuccessCard extends StatelessWidget {
  const _ReceiverAcceptSuccessCard({
    required this.result,
    required this.l10n,
    required this.localeCode,
    required this.onViewNewTicket,
    required this.onGoToMyTickets,
  });

  final ReceiverAcceptTicketFlexResultEntity result;
  final AppLocalizations l10n;
  final String localeCode;
  final VoidCallback onViewNewTicket;
  final VoidCallback onGoToMyTickets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AppCard(
      key: const Key('ticket_flex_accept_success_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Icon(
            Icons.check_circle_rounded,
            size: 52.0,
            color: AppColors.success,
          ),
          AppSpacing.verticalSm,
          Text(
            l10n.ticketFlexAcceptSuccessTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          AppSpacing.verticalXs,
          Text(
            l10n.ticketFlexAcceptSuccessSubtitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          AppSpacing.verticalMd,
          TicketFlexKeyValueRow(
            label: l10n.ticketFlexReplacementTicketLabel,
            value: result.replacementTicketNumber,
            valueColor: colorScheme.primary,
            isEmphasized: true,
          ),
          TicketFlexKeyValueRow(
            label: l10n.ticketFlexRouteLabel,
            value: result.routeSummary,
          ),
          TicketFlexKeyValueRow(
            label: l10n.seatLabel,
            value: result.seatNumber,
          ),
          TicketFlexKeyValueRow(
            label: l10n.departureLabel,
            value: TicketFlexUiHelpers.formatDateTime(
              result.departureAt,
              localeCode,
            ),
          ),
          AppSpacing.verticalSm,
          TicketFlexNoticeBanner(
            tone: TicketFlexBannerTone.info,
            message: l10n.ticketFlexReplacementNonCancellableNote,
          ),
          AppSpacing.verticalMd,
          AppPrimaryButton(
            key: const Key('ticket_flex_view_new_ticket_button'),
            label: l10n.ticketFlexViewNewTicketButton,
            leadingIcon: Icons.qr_code_2_rounded,
            onPressed: onViewNewTicket,
          ),
          AppSpacing.verticalSm,
          AppSecondaryButton(
            key: const Key('ticket_flex_go_to_my_tickets_button'),
            label: l10n.ticketFlexGoToMyTicketsButton,
            onPressed: onGoToMyTickets,
          ),
        ],
      ),
    );
  }
}

class _ReceiverRequestCard extends StatelessWidget {
  const _ReceiverRequestCard({
    required this.request,
    required this.l10n,
    required this.localeCode,
    required this.isHighlighted,
    required this.isMutating,
    required this.onAccept,
    required this.onDecline,
    this.onViewReplacementTicket,
  });

  final ReceiverTicketFlexRequestEntity request;
  final AppLocalizations l10n;
  final String localeCode;
  final bool isHighlighted;
  final bool isMutating;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback? onViewReplacementTicket;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AppCard(
      key: Key('ticket_flex_incoming_card_${request.requestId}'),
      backgroundColor: isHighlighted
          ? colorScheme.primaryContainer.withValues(alpha: 0.16)
          : null,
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
                request.routeSummary,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              AppStatusBadge(
                label: TicketFlexUiHelpers.statusLabel(l10n, request.status),
                tone: TicketFlexUiHelpers.statusTone(request.status),
              ),
            ],
          ),
          AppSpacing.verticalXs,
          Text(
            '${request.operatorName} • ${request.busName}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          AppSpacing.verticalSm,
          TicketFlexKeyValueRow(
            label: l10n.ticketFlexSenderLabel,
            value: request.senderDisplayName,
          ),
          TicketFlexKeyValueRow(
            label: l10n.seatLabel,
            value: request.seatNumber,
          ),
          TicketFlexKeyValueRow(
            label: l10n.departureLabel,
            value: TicketFlexUiHelpers.formatDateTime(
              request.departureAt,
              localeCode,
            ),
          ),
          TicketFlexKeyValueRow(
            label: l10n.refundStatusOriginalTicketPriceLabel,
            value: TicketFlexUiHelpers.formatBdtFromMinor(
              request.originalTicketPriceMinor,
              localeCode,
            ),
          ),
          if (request.optionalMessage != null &&
              request.optionalMessage!.isNotEmpty)
            TicketFlexKeyValueRow(
              label: l10n.ticketFlexMessageLabel,
              value: request.optionalMessage!,
            ),
          if (request.status == TicketFlexStatus.pending) ...<Widget>[
            AppSpacing.verticalSm,
            TicketFlexNoticeBanner(
              tone: TicketFlexBannerTone.warning,
              message: l10n.ticketFlexAwaitingOperatorHint,
            ),
          ],
          if (request.canReceiverRespond) ...<Widget>[
            AppSpacing.verticalMd,
            Row(
              children: <Widget>[
                Expanded(
                  child: AppSecondaryButton(
                    key: Key('ticket_flex_decline_${request.requestId}'),
                    label: l10n.ticketFlexDeclineButton,
                    onPressed: isMutating ? null : onDecline,
                  ),
                ),
                AppSpacing.horizontalSm,
                Expanded(
                  child: AppPrimaryButton(
                    key: Key('ticket_flex_accept_${request.requestId}'),
                    label: l10n.ticketFlexAcceptButton,
                    isLoading: isMutating,
                    onPressed: isMutating ? null : onAccept,
                  ),
                ),
              ],
            ),
          ],
          if (request.status == TicketFlexStatus.completed &&
              request.replacementTicketNumber != null) ...<Widget>[
            AppSpacing.verticalSm,
            TicketFlexKeyValueRow(
              label: l10n.ticketFlexReplacementTicketLabel,
              value: request.replacementTicketNumber!,
              valueColor: colorScheme.primary,
              isEmphasized: true,
            ),
            if (onViewReplacementTicket != null) ...<Widget>[
              AppSpacing.verticalSm,
              AppPrimaryButton(
                key: Key('ticket_flex_view_replacement_${request.requestId}'),
                label: l10n.ticketFlexViewNewTicketButton,
                leadingIcon: Icons.qr_code_2_rounded,
                onPressed: onViewReplacementTicket,
              ),
            ],
          ],
        ],
      ),
    );
  }
}
