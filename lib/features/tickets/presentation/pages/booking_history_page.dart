import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_state.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/booking_history_state.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/booking_history_card.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/booking_history_filter_bar.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/ticket_details_l10n_helper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Authenticated Booking History screen (`Phase 2.5 Step 2.10`) aligned with
/// `Screenshot 2026-12-15 031352.png` and Project Flow Section 21.
class BookingHistoryPage extends StatelessWidget {
  const BookingHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final languageCode =
        _readLocaleBloc(context)?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;
    return BlocProvider<BookingHistoryBloc>(
      create: (_) =>
          getIt<BookingHistoryBloc>()
            ..add(BookingHistoryStarted(languageCode: languageCode)),
      child: const _BookingHistoryView(),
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

SessionBloc? _watchSessionBloc(BuildContext context) {
  try {
    return BlocProvider.of<SessionBloc>(context, listen: true);
  } catch (_) {
    return null;
  }
}

class _BookingHistoryView extends StatelessWidget {
  const _BookingHistoryView();

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    router?.go(RoutePath.myTickets);
  }

  Future<void> _handleViewDetails(
    BuildContext context,
    BookingHistoryEntryEntity entry,
    AppLocalizations l10n,
    String localeCode,
  ) async {
    final ticketNumber = entry.primaryTicketNumber;
    if (ticketNumber != null && ticketNumber.trim().isNotEmpty) {
      final result = await GoRouter.maybeOf(context)?.push<Object?>(
        RoutePath.ticketDetails,
        extra: TicketDetailsArgs(ticketNumber: ticketNumber),
      );
      if (result == true && context.mounted) {
        context.read<BookingHistoryBloc>().add(
          BookingHistoryRefreshRequested(languageCode: localeCode),
        );
      }
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        final bookingStatusText = TicketDetailsL10nHelper.bookingStatusLabel(
          l10n,
          entry.bookingStatus,
        );
        final paymentStatusText =
            TicketDetailsL10nHelper.bookingPaymentStatusLabel(
              l10n,
              entry.bookingPaymentStatus,
            );
        return AlertDialog(
          key: const Key('booking_history_no_ticket_dialog'),
          title: Text(l10n.bookingHistoryNoEligibleTicketTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.bookingHistoryNoEligibleTicketMessage),
              AppSpacing.verticalMd,
              Text(
                '${entry.bookingNumber} • $bookingStatusText • $paymentStatusText',
                style: Theme.of(dialogContext).textTheme.labelMedium,
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('booking_history_no_ticket_dialog_ok'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n.bookingHistoryCloseButton),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final watchedLocaleBloc = _watchLocaleBloc(context);
    final watchedSessionBloc = _watchSessionBloc(context);
    final localeCode =
        watchedLocaleBloc?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;

    return MultiBlocListener(
      listeners: <BlocListener<dynamic, dynamic>>[
        if (watchedLocaleBloc != null)
          BlocListener<LocaleBloc, LocaleState>(
            listenWhen: (LocaleState prev, LocaleState curr) =>
                prev.locale.languageCode != curr.locale.languageCode,
            listener: (BuildContext context, LocaleState curr) {
              context.read<BookingHistoryBloc>().add(
                BookingHistoryLocaleChanged(curr.locale.languageCode),
              );
            },
          ),
        if (watchedSessionBloc != null)
          BlocListener<SessionBloc, SessionState>(
            listenWhen: (SessionState prev, SessionState curr) =>
                !prev.isAuthenticated && curr.isAuthenticated,
            listener: (BuildContext context, SessionState curr) {
              context.read<BookingHistoryBloc>().add(
                BookingHistoryStarted(languageCode: localeCode),
              );
            },
          ),
      ],
      child: BlocBuilder<BookingHistoryBloc, BookingHistoryState>(
        builder: (BuildContext context, BookingHistoryState state) {
          final isUnauthenticated =
              state.status == BookingHistoryStatus.unauthenticated;
          return Scaffold(
            backgroundColor: theme.scaffoldBackgroundColor,
            appBar: AppBar(
              leading: IconButton(
                key: const Key('booking_history_back_button'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => _navigateBack(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
              ),
              title: Text(l10n.bookingHistoryTitle),
              actions: <Widget>[
                if (!isUnauthenticated)
                  IconButton(
                    key: const Key('booking_history_refresh_icon_button'),
                    tooltip: l10n.bookingHistoryRefreshTooltip,
                    onPressed: state.isLoading
                        ? null
                        : () => context.read<BookingHistoryBloc>().add(
                            BookingHistoryRefreshRequested(
                              languageCode: localeCode,
                            ),
                          ),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
              ],
            ),
            body: SafeArea(
              child: isUnauthenticated
                  ? Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480.0),
                          child: EmptyView(
                            key: const Key('booking_history_unauthenticated_view'),
                            icon: Icons.lock_outline_rounded,
                            title: l10n.loginRequiredBadge,
                            subtitle: l10n.bookingHistorySignInSubtitle,
                            actionLabel: l10n.login,
                            onAction: () =>
                                GoRouter.maybeOf(context)?.push(RoutePath.login),
                          ),
                        ),
                      ),
                    )
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            BookingHistoryFilterBar(
                              selectedFilter: state.selectedFilter,
                              l10n: l10n,
                              onFilterSelected: (BookingHistoryFilter filter) {
                                context.read<BookingHistoryBloc>().add(
                                  BookingHistoryFilterChanged(
                                    filter,
                                    languageCode: localeCode,
                                  ),
                                );
                              },
                            ),
                            Expanded(
                              child: _BookingHistoryContentArea(
                                state: state,
                                l10n: l10n,
                                localeCode: localeCode,
                                onViewDetails: (BookingHistoryEntryEntity entry) =>
                                    _handleViewDetails(
                                      context,
                                      entry,
                                      l10n,
                                      localeCode,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _BookingHistoryContentArea extends StatelessWidget {
  const _BookingHistoryContentArea({
    required this.state,
    required this.l10n,
    required this.localeCode,
    required this.onViewDetails,
  });

  final BookingHistoryState state;
  final AppLocalizations l10n;
  final String localeCode;
  final ValueChanged<BookingHistoryEntryEntity> onViewDetails;

  Future<void> _handleRefresh(BuildContext context) async {
    final bloc = context.read<BookingHistoryBloc>();
    bloc.add(BookingHistoryRefreshRequested(languageCode: localeCode));
    await bloc.stream
        .firstWhere((BookingHistoryState next) => !next.isLoading)
        .timeout(
          const Duration(seconds: 5),
          onTimeout: () => bloc.state,
        );
  }

  ({String title, String subtitle}) _resolveEmptyCopy(
    BookingHistoryFilter filter,
  ) {
    return switch (filter) {
      BookingHistoryFilter.all => (
        title: l10n.bookingHistoryEmptyAllTitle,
        subtitle: l10n.bookingHistoryEmptyAllSubtitle,
      ),
      BookingHistoryFilter.upcoming => (
        title: l10n.myTicketsEmptyUpcomingTitle,
        subtitle: l10n.myTicketsEmptyUpcomingSubtitle,
      ),
      BookingHistoryFilter.completed => (
        title: l10n.myTicketsEmptyCompletedTitle,
        subtitle: l10n.myTicketsEmptyCompletedSubtitle,
      ),
      BookingHistoryFilter.cancelled => (
        title: l10n.bookingHistoryEmptyCancelledTitle,
        subtitle: l10n.bookingHistoryEmptyCancelledSubtitle,
      ),
      BookingHistoryFilter.ticketFlex => (
        title: l10n.bookingHistoryEmptyTicketFlexTitle,
        subtitle: l10n.bookingHistoryEmptyTicketFlexSubtitle,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    switch (state.status) {
      case BookingHistoryStatus.unauthenticated:
        return const SizedBox.shrink();
      case BookingHistoryStatus.initial:
      case BookingHistoryStatus.loading:
        return LoadingView(
          key: const Key('booking_history_loading_view'),
          message: l10n.loading,
        );
      case BookingHistoryStatus.failure:
        return RefreshIndicator(
          onRefresh: () => _handleRefresh(context),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: <Widget>[
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  key: const Key('booking_history_error_view'),
                  failureType: state.failureType ?? FailureType.unknown,
                  onRetry: () => context.read<BookingHistoryBloc>().add(
                    BookingHistoryRetryRequested(languageCode: localeCode),
                  ),
                ),
              ),
            ],
          ),
        );
      case BookingHistoryStatus.empty:
        final isNoBookingsAtAll = state.totalBookingCount == 0;
        final emptyCopy = _resolveEmptyCopy(state.selectedFilter);

        return RefreshIndicator(
          onRefresh: () => _handleRefresh(context),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: <Widget>[
              SliverFillRemaining(
                hasScrollBody: false,
                child: isNoBookingsAtAll
                    ? EmptyView(
                        key: const Key('booking_history_empty_all_view'),
                        icon: Icons.confirmation_number_outlined,
                        title: l10n.bookingHistoryEmptyAllTitle,
                        subtitle: l10n.bookingHistoryEmptyAllSubtitle,
                        actionLabel: l10n.searchBuses,
                        onAction: () =>
                            GoRouter.maybeOf(context)?.go(RoutePath.home),
                      )
                    : EmptyView(
                        key: const Key('booking_history_empty_filter_view'),
                        icon: Icons.filter_alt_off_outlined,
                        title: emptyCopy.title,
                        subtitle: emptyCopy.subtitle,
                        actionLabel: l10n.myTicketsRefreshButton,
                        onAction: () => context.read<BookingHistoryBloc>().add(
                          BookingHistoryRefreshRequested(
                            languageCode: localeCode,
                          ),
                        ),
                      ),
              ),
            ],
          ),
        );
      case BookingHistoryStatus.loaded:
        return RefreshIndicator(
          key: const Key('booking_history_refresh_indicator'),
          onRefresh: () => _handleRefresh(context),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            itemCount: state.entries.length + 1,
            separatorBuilder: (_, _) => AppSpacing.verticalMd,
            itemBuilder: (BuildContext context, int index) {
              if (index == state.entries.length) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    l10n.bookingHistoryDemoDataNote,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }
              final entry = state.entries[index];
              return BookingHistoryCard(
                entry: entry,
                localeCode: localeCode,
                l10n: l10n,
                onViewDetails: () => onViewDetails(entry),
              );
            },
          ),
        );
    }
  }
}
