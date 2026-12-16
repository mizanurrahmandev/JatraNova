import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_state.dart';
import 'package:jatra_nova/features/handover/presentation/widgets/ticket_flex_ui_helpers.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Outgoing Ticket Flex request list and sender-side cancellation view (`D4`,
/// `D7A`).
///
/// Strictly omits receiver replacement ticket numbers, ticket IDs, and QR data.
class TicketFlexOutgoingView extends StatelessWidget {
  const TicketFlexOutgoingView({
    super.key,
    required this.localeCode,
    this.highlightRequestId,
  });

  final String localeCode;
  final String? highlightRequestId;

  Future<void> _confirmCancel(
    BuildContext context,
    AppLocalizations l10n,
    SenderTicketFlexRequestEntity req,
  ) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: l10n.ticketFlexCancelConfirmTitle,
      description: l10n.ticketFlexCancelConfirmDescription(
        req.originalTicketNumber,
      ),
      confirmLabel: l10n.ticketFlexCancelRequestCta,
      cancelLabel: l10n.cancel,
      isDestructive: true,
      icon: Icons.cancel_outlined,
    );
    if (confirmed == true && context.mounted) {
      context.read<TicketFlexSenderBloc>().add(
        TicketFlexSenderCancelSubmitted(
          requestId: req.requestId,
          languageCode: localeCode,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return BlocConsumer<TicketFlexSenderBloc, TicketFlexSenderState>(
      listenWhen: (TicketFlexSenderState prev, TicketFlexSenderState curr) =>
          prev.status != curr.status,
      listener: (BuildContext context, TicketFlexSenderState state) {
        if (state.status == TicketFlexSenderStatus.cancelSucceeded) {
          final messenger = ScaffoldMessenger.maybeOf(context);
          messenger?.hideCurrentSnackBar();
          messenger?.showSnackBar(
            SnackBar(
              key: const Key('ticket_flex_sender_cancel_snackbar'),
              content: Text(l10n.ticketFlexCancelSuccessNotice),
            ),
          );
        }
      },
      builder: (BuildContext context, TicketFlexSenderState state) {
        if (state.status == TicketFlexSenderStatus.unauthenticated) {
          return Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(AppSpacing.lg.w),
              child: EmptyView(
                key: const Key('ticket_flex_outgoing_unauthenticated_view'),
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

        if ((state.status == TicketFlexSenderStatus.initial ||
                state.status == TicketFlexSenderStatus.loading) &&
            state.requests.isEmpty) {
          return LoadingView(
            key: const Key('ticket_flex_outgoing_loading_view'),
            message: l10n.loading,
          );
        }

        if (state.status == TicketFlexSenderStatus.failure &&
            state.requests.isEmpty) {
          return ErrorView(
            key: const Key('ticket_flex_outgoing_error_view'),
            failureType: state.failureType ?? FailureType.unknown,
            message: TicketFlexUiHelpers.errorMessage(
              l10n,
              state.failureType,
              state.failureCode,
            ),
            onRetry: () => context.read<TicketFlexSenderBloc>().add(
              TicketFlexSenderRefreshRequested(languageCode: localeCode),
            ),
          );
        }

        if (state.requests.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              context.read<TicketFlexSenderBloc>().add(
                TicketFlexSenderRefreshRequested(languageCode: localeCode),
              );
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(AppSpacing.lg.w),
              children: <Widget>[
                EmptyView(
                  key: const Key('ticket_flex_outgoing_empty_view'),
                  icon: Icons.swap_horiz_rounded,
                  title: l10n.ticketFlexOutgoingEmptyTitle,
                  subtitle: l10n.ticketFlexOutgoingEmptySubtitle,
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            context.read<TicketFlexSenderBloc>().add(
              TicketFlexSenderRefreshRequested(languageCode: localeCode),
            );
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(AppSpacing.md.w),
            itemCount:
                state.requests.length +
                (state.status == TicketFlexSenderStatus.failure &&
                        state.failureType != null
                    ? 1
                    : 0),
            separatorBuilder: (_, _) => AppSpacing.verticalMd,
            itemBuilder: (BuildContext context, int index) {
              if (state.status == TicketFlexSenderStatus.failure &&
                  state.failureType != null &&
                  index == 0) {
                return TicketFlexNoticeBanner(
                  key: const Key('ticket_flex_outgoing_inline_error'),
                  tone: TicketFlexBannerTone.error,
                  message: TicketFlexUiHelpers.errorMessage(
                    l10n,
                    state.failureType,
                    state.failureCode,
                  ),
                );
              }
              final adjustedIndex =
                  state.status == TicketFlexSenderStatus.failure &&
                      state.failureType != null
                  ? index - 1
                  : index;
              final req = state.requests[adjustedIndex];
              return _SenderRequestCard(
                request: req,
                l10n: l10n,
                localeCode: localeCode,
                isHighlighted: highlightRequestId == req.requestId,
                isCancelling: state.isCancelling(req.requestId),
                onCancelPressed: () => _confirmCancel(context, l10n, req),
              );
            },
          ),
        );
      },
    );
  }
}

class _SenderRequestCard extends StatelessWidget {
  const _SenderRequestCard({
    required this.request,
    required this.l10n,
    required this.localeCode,
    required this.isHighlighted,
    required this.isCancelling,
    required this.onCancelPressed,
  });

  final SenderTicketFlexRequestEntity request;
  final AppLocalizations l10n;
  final String localeCode;
  final bool isHighlighted;
  final bool isCancelling;
  final VoidCallback onCancelPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AppCard(
      key: Key('ticket_flex_outgoing_card_${request.requestId}'),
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
            label: l10n.ticketFlexRequestIdLabel,
            value: request.requestId,
          ),
          TicketFlexKeyValueRow(
            label: l10n.ticketNumberLabel,
            value: request.originalTicketNumber,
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
            label: l10n.ticketFlexReceiverLabel,
            value:
                '${request.receiverNameSnapshot} (${request.receiverMobileSnapshot})',
          ),
          TicketFlexKeyValueRow(
            label: l10n.ticketFlexRequestedAtLabel,
            value: TicketFlexUiHelpers.formatDateTime(
              request.createdAt,
              localeCode,
            ),
          ),
          if (request.optionalMessage != null &&
              request.optionalMessage!.isNotEmpty)
            TicketFlexKeyValueRow(
              label: l10n.ticketFlexMessageLabel,
              value: request.optionalMessage!,
            ),
          if (request.status == TicketFlexStatus.completed &&
              request.completedSplit != null) ...<Widget>[
            AppSpacing.verticalMd,
            TicketFlexRevenueSplitCard(
              split: request.completedSplit!,
              l10n: l10n,
              languageCode: localeCode,
            ),
            AppSpacing.verticalSm,
            TicketFlexNoticeBanner(
              tone: TicketFlexBannerTone.info,
              message: l10n.ticketFlexSenderCompletedNote,
            ),
          ],
          if (request.canSenderCancel) ...<Widget>[
            AppSpacing.verticalMd,
            AppSecondaryButton(
              key: Key('ticket_flex_cancel_request_${request.requestId}'),
              label: l10n.ticketFlexCancelRequestCta,
              leadingIcon: Icons.cancel_outlined,
              isLoading: isCancelling,
              onPressed: isCancelling ? null : onCancelPressed,
            ),
          ],
        ],
      ),
    );
  }
}
