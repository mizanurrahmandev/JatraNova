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
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/handover/domain/entities/notification_entities.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_entities.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_route_args.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_receiver_ticket_flex_requests_usecase.dart';
import 'package:jatra_nova/features/handover/domain/usecases/i_load_sender_ticket_flex_requests_usecase.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/notifications_state.dart';
import 'package:jatra_nova/features/handover/presentation/widgets/ticket_flex_ui_helpers.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

LocaleBloc? _watchNotificationsLocaleBloc(BuildContext context) {
  try {
    return BlocProvider.of<LocaleBloc>(context, listen: true);
  } catch (_) {
    return null;
  }
}

/// Protected Authenticated Notifications Inbox screen (`D8`).
///
/// Displays unread/read indicators, supports marking one or all notifications
/// read, isolates sessions strictly via [NotificationsBloc], and performs safe
/// role-aware deep-link routing without leaking private IDs.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    this.notificationsBloc,
    this.loadReceiverRequestsUsecase,
    this.loadSenderRequestsUsecase,
  });

  final NotificationsBloc? notificationsBloc;
  final ILoadReceiverTicketFlexRequestsUsecase? loadReceiverRequestsUsecase;
  final ILoadSenderTicketFlexRequestsUsecase? loadSenderRequestsUsecase;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final NotificationsBloc _bloc;
  late final bool _ownsBloc;
  String? _lastLocaleCode;
  bool _isResolvingDeepLink = false;

  @override
  void initState() {
    super.initState();
    _ownsBloc = widget.notificationsBloc == null;
    _bloc = widget.notificationsBloc ?? getIt<NotificationsBloc>();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localeCode = Localizations.localeOf(context).languageCode;
    if (_lastLocaleCode == null) {
      _lastLocaleCode = localeCode;
      if (_ownsBloc) {
        _bloc.add(NotificationsStarted(languageCode: localeCode));
      }
      return;
    }
    if (_lastLocaleCode != localeCode && _ownsBloc) {
      _lastLocaleCode = localeCode;
      _bloc.add(NotificationsRefreshRequested(languageCode: localeCode));
    }
  }

  @override
  void dispose() {
    if (_ownsBloc) {
      _bloc.close();
    }
    super.dispose();
  }

  void _showNotice(ScaffoldMessengerState? messenger, Key key, String message) {
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(key: key, content: Text(message)));
  }

  Future<void> _handleNotificationTap(
    BuildContext context,
    AppLocalizations l10n,
    NotificationEntity item,
    String localeCode,
  ) async {
    if (_isResolvingDeepLink) {
      return;
    }
    _isResolvingDeepLink = true;
    final router = GoRouter.maybeOf(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      if (!item.isRead) {
        _bloc.add(NotificationsMarkReadRequested(notificationId: item.id));
      }

      final recordType = item.relatedRecordType?.trim();
      final recordId = item.relatedRecordId?.trim();

      switch (item.category) {
        case NotificationCategory.exchange:
          if (recordType != 'ticket_exchange_request' ||
              recordId == null ||
              recordId.isEmpty) {
            if (mounted) {
              _showNotice(
                messenger,
                const Key('notifications_missing_target_snackbar'),
                l10n.notificationsDeepLinkMissingNotice,
              );
            }
            return;
          }

          final receiverLoader =
              widget.loadReceiverRequestsUsecase ??
              (getIt.isRegistered<ILoadReceiverTicketFlexRequestsUsecase>()
                  ? getIt<ILoadReceiverTicketFlexRequestsUsecase>()
                  : null);
          final senderLoader =
              widget.loadSenderRequestsUsecase ??
              (getIt.isRegistered<ILoadSenderTicketFlexRequestsUsecase>()
                  ? getIt<ILoadSenderTicketFlexRequestsUsecase>()
                  : null);

          if (receiverLoader != null) {
            final receiverResult = await receiverLoader(
              languageCode: localeCode,
            );
            final isReceiverTarget = receiverResult.fold(
              (_) => false,
              (List<ReceiverTicketFlexRequestEntity> items) => items.any(
                (ReceiverTicketFlexRequestEntity r) => r.requestId == recordId,
              ),
            );
            if (isReceiverTarget && mounted) {
              await router?.push(
                RoutePath.ticketFlexIncoming,
                extra: TicketFlexIncomingArgs(highlightRequestId: recordId),
              );
              return;
            }
          }

          if (senderLoader != null) {
            final senderResult = await senderLoader(languageCode: localeCode);
            final isSenderTarget = senderResult.fold(
              (_) => false,
              (List<SenderTicketFlexRequestEntity> items) => items.any(
                (SenderTicketFlexRequestEntity r) => r.requestId == recordId,
              ),
            );
            if (isSenderTarget && mounted) {
              await router?.push(
                RoutePath.exchange,
                extra: TicketFlexHubArgs(
                  initialTab: TicketFlexHubTab.outgoing,
                  highlightRequestId: recordId,
                ),
              );
              return;
            }
          }

          if (mounted) {
            _showNotice(
              messenger,
              const Key('notifications_missing_target_snackbar'),
              l10n.notificationsDeepLinkMissingNotice,
            );
          }
          return;

        case NotificationCategory.cancellation:
        case NotificationCategory.booking:
        case NotificationCategory.payment:
          if (recordId == null || recordId.isEmpty) {
            if (mounted) {
              _showNotice(
                messenger,
                const Key('notifications_missing_target_snackbar'),
                l10n.notificationsDeepLinkMissingNotice,
              );
            }
            return;
          }
          if (mounted) {
            await router?.push(RoutePath.myBookings);
          }
          return;

        case NotificationCategory.reminder:
        case NotificationCategory.delay:
          if (mounted) {
            router?.go(RoutePath.myTickets);
          }
          return;
      }
    } finally {
      _isResolvingDeepLink = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final watchedLocale = _watchNotificationsLocaleBloc(context);
    final localeCode =
        watchedLocale?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;

    final scaffold = Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('notifications_back_button'),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () {
            final router = GoRouter.maybeOf(context);
            if (router != null && router.canPop()) {
              router.pop();
            } else {
              router?.go(RoutePath.home);
            }
          },
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
        ),
        title: Text(l10n.notificationsTitle),
        actions: <Widget>[
          BlocSelector<NotificationsBloc, NotificationsState, bool>(
            selector: (NotificationsState s) =>
                s.unreadCount > 0 && !s.isMarkingAllRead,
            builder: (BuildContext context, bool canMarkAll) {
              if (!canMarkAll) {
                return const SizedBox.shrink();
              }
              return TextButton(
                key: const Key('notifications_mark_all_read_button'),
                onPressed: () =>
                    _bloc.add(const NotificationsMarkAllReadRequested()),
                child: Text(l10n.notificationsMarkAllReadButton),
              );
            },
          ),
          IconButton(
            key: const Key('notifications_refresh_button'),
            tooltip: l10n.refreshActionLabel,
            onPressed: () =>
                _bloc.add(NotificationsRefreshRequested(languageCode: localeCode)),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: BlocBuilder<NotificationsBloc, NotificationsState>(
          builder: (BuildContext context, NotificationsState state) {
            return _buildBody(
              context: context,
              state: state,
              l10n: l10n,
              localeCode: localeCode,
            );
          },
        ),
      ),
    );

    return BlocProvider<NotificationsBloc>.value(
      value: _bloc,
      child: watchedLocale == null
          ? scaffold
          : BlocListener<LocaleBloc, LocaleState>(
              listenWhen: (LocaleState prev, LocaleState curr) =>
                  prev.locale.languageCode != curr.locale.languageCode,
              listener: (BuildContext context, LocaleState curr) {
                if (_ownsBloc) {
                  _bloc.add(
                    NotificationsRefreshRequested(
                      languageCode: curr.locale.languageCode,
                    ),
                  );
                }
              },
              child: scaffold,
            ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required NotificationsState state,
    required AppLocalizations l10n,
    required String localeCode,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (state.status == NotificationsStatus.unauthenticated) {
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppSpacing.lg.w),
          child: EmptyView(
            key: const Key('notifications_unauthenticated_view'),
            icon: Icons.lock_outline_rounded,
            title: l10n.loginRequiredBadge,
            subtitle: l10n.notificationsSignInSubtitle,
            actionLabel: l10n.login,
            onAction: () => GoRouter.maybeOf(context)?.push(RoutePath.login),
          ),
        ),
      );
    }

    if ((state.status == NotificationsStatus.initial ||
            state.status == NotificationsStatus.loading) &&
        state.notifications.isEmpty) {
      return LoadingView(
        key: const Key('notifications_loading_view'),
        message: l10n.loading,
      );
    }

    if (state.status == NotificationsStatus.failure &&
        state.notifications.isEmpty) {
      return ErrorView(
        key: const Key('notifications_error_view'),
        failureType: state.failureType ?? FailureType.unknown,
        message: TicketFlexUiHelpers.errorMessage(
          l10n,
          state.failureType,
          state.failureCode,
        ),
        onRetry: () =>
            _bloc.add(NotificationsRetryRequested(languageCode: localeCode)),
      );
    }

    if (state.notifications.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async {
          _bloc.add(NotificationsRefreshRequested(languageCode: localeCode));
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(AppSpacing.lg.w),
          children: <Widget>[
            EmptyView(
              key: const Key('notifications_empty_view'),
              icon: Icons.notifications_none_rounded,
              title: l10n.notificationsEmptyTitle,
              subtitle: l10n.notificationsEmptySubtitle,
            ),
          ],
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md.w,
                AppSpacing.sm.h,
                AppSpacing.md.w,
                AppSpacing.xs.h,
              ),
              child: Row(
                children: <Widget>[
                  AppStatusBadge(
                    key: const Key('notifications_unread_count_badge'),
                    label: l10n.notificationsUnreadCountLabel(
                      state.unreadCount,
                    ),
                    tone: state.unreadCount > 0
                        ? AppBadgeTone.info
                        : AppBadgeTone.neutral,
                  ),
                ],
              ),
            ),
            if (state.status == NotificationsStatus.failure &&
                state.failureType != null)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.md.w),
                child: TicketFlexNoticeBanner(
                  key: const Key('notifications_inline_error'),
                  tone: TicketFlexBannerTone.error,
                  message: TicketFlexUiHelpers.errorMessage(
                    l10n,
                    state.failureType,
                    state.failureCode,
                  ),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  _bloc.add(
                    NotificationsRefreshRequested(languageCode: localeCode),
                  );
                },
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.all(AppSpacing.md.w),
                  itemCount: state.notifications.length,
                  separatorBuilder: (_, _) => AppSpacing.verticalSm,
                  itemBuilder: (BuildContext context, int index) {
                    final item = state.notifications[index];
                    final isMarking = state.isMarking(item.id);
                    return AppCard(
                      key: Key('notification_card_${item.id}'),
                      onTap: () => _handleNotificationTap(
                        context,
                        l10n,
                        item,
                        localeCode,
                      ),
                      backgroundColor: item.isRead
                          ? null
                          : colorScheme.primaryContainer.withValues(
                              alpha: 0.14,
                            ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(
                                TicketFlexUiHelpers.notificationCategoryIcon(
                                  item.category,
                                ),
                                size: 22.0,
                                color: item.isRead
                                    ? colorScheme.onSurfaceVariant
                                    : colorScheme.primary,
                              ),
                              AppSpacing.horizontalSm,
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Wrap(
                                      spacing: AppSpacing.xs,
                                      runSpacing: AppSpacing.xs,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: <Widget>[
                                        AppStatusBadge(
                                          label:
                                              TicketFlexUiHelpers.notificationCategoryLabel(
                                                l10n,
                                                item.category,
                                              ),
                                          tone: AppBadgeTone.neutral,
                                        ),
                                        AppStatusBadge(
                                          key: Key(
                                            'notification_read_badge_${item.id}',
                                          ),
                                          label: item.isRead
                                              ? l10n.notificationsReadBadge
                                              : l10n.notificationsUnreadBadge,
                                          tone: item.isRead
                                              ? AppBadgeTone.neutral
                                              : AppBadgeTone.info,
                                        ),
                                      ],
                                    ),
                                    AppSpacing.verticalXs,
                                    Text(
                                      item.title,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: item.isRead
                                                ? FontWeight.w600
                                                : FontWeight.w800,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              if (!item.isRead)
                                IconButton(
                                  key: Key('notification_mark_read_${item.id}'),
                                  tooltip: l10n.notificationsMarkReadTooltip,
                                  onPressed: isMarking || state.isMarkingAllRead
                                      ? null
                                      : () => _bloc.add(
                                          NotificationsMarkReadRequested(
                                            notificationId: item.id,
                                          ),
                                        ),
                                  icon: isMarking
                                      ? const SizedBox(
                                          width: 18.0,
                                          height: 18.0,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.0,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.mark_email_read_outlined,
                                        ),
                                ),
                            ],
                          ),
                          AppSpacing.verticalXs,
                          Text(
                            item.message,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          AppSpacing.verticalXs,
                          Text(
                            TicketFlexUiHelpers.formatDateTime(
                              item.createdAt,
                              localeCode,
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
