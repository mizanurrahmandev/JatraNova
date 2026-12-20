import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_text_styles.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_route_args.dart';
import 'package:jatra_nova/features/tickets/domain/entities/my_ticket_entities.dart';
import 'package:jatra_nova/features/tickets/domain/entities/ticket_details_entities.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_bloc.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_event.dart';
import 'package:jatra_nova/features/tickets/presentation/bloc/my_tickets_state.dart';
import 'package:jatra_nova/features/tickets/presentation/widgets/my_ticket_card.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Authenticated My Tickets view driven by [MyTicketsBloc].
///
/// Renders Upcoming / Completed / History filter pills alongside loading,
/// empty, failure, and ticket card list states aligned with `031236.png`,
/// `031407.png`, `120300.png`, and `120328.png`.
class AuthenticatedMyTicketsBody extends StatelessWidget {
  const AuthenticatedMyTicketsBody({super.key, required this.localeCode});

  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return BlocBuilder<MyTicketsBloc, MyTicketsState>(
      builder: (BuildContext context, MyTicketsState state) {
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.lg.w,
                    AppSpacing.md.h,
                    AppSpacing.lg.w,
                    AppSpacing.sm.h,
                  ),
                  child: _FilterPillBar(
                    selectedFilter: state.selectedFilter,
                    l10n: l10n,
                    onFilterSelected: (MyTicketsFilter filter) {
                      context.read<MyTicketsBloc>().add(
                        MyTicketsFilterChanged(
                          filter,
                          languageCode: localeCode,
                        ),
                      );
                    },
                  ),
                ),
                Expanded(
                  child: _AuthenticatedContentArea(
                    state: state,
                    localeCode: localeCode,
                    l10n: l10n,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FilterPillBar extends StatelessWidget {
  const _FilterPillBar({
    required this.selectedFilter,
    required this.l10n,
    required this.onFilterSelected,
  });

  final MyTicketsFilter selectedFilter;
  final AppLocalizations l10n;
  final ValueChanged<MyTicketsFilter> onFilterSelected;

  String _resolveLabel(MyTicketsFilter filter) {
    return switch (filter) {
      MyTicketsFilter.upcoming => l10n.myTicketsFilterUpcoming,
      MyTicketsFilter.completed => l10n.myTicketsFilterCompleted,
      MyTicketsFilter.history => l10n.myTicketsFilterHistory,
    };
  }

  Key _resolveKey(MyTicketsFilter filter) {
    return switch (filter) {
      MyTicketsFilter.upcoming => const Key('my_tickets_filter_upcoming'),
      MyTicketsFilter.completed => const Key('my_tickets_filter_completed'),
      MyTicketsFilter.history => const Key('my_tickets_filter_history'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: <Widget>[
        for (int i = 0; i < MyTicketsFilter.values.length; i++) ...<Widget>[
          if (i > 0) AppSpacing.horizontalSm,
          Expanded(
            child: Builder(
              builder: (BuildContext context) {
                final filter = MyTicketsFilter.values[i];
                final isSelected = filter == selectedFilter;
                final label = _resolveLabel(filter);

                return Semantics(
                  button: true,
                  selected: isSelected,
                  label: l10n.myTicketsFilterTabSemantic(label),
                  child: Material(
                    key: _resolveKey(filter),
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999.r),
                      side: isSelected
                          ? BorderSide.none
                          : BorderSide(color: colorScheme.outline),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onFilterSelected(filter),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: 40.h),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm.w,
                            vertical: AppSpacing.sm.h,
                          ),
                          child: Center(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodyMedium(context).copyWith(
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? colorScheme.onPrimary
                                    : colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _AuthenticatedContentArea extends StatelessWidget {
  const _AuthenticatedContentArea({
    required this.state,
    required this.localeCode,
    required this.l10n,
  });

  final MyTicketsState state;
  final String localeCode;
  final AppLocalizations l10n;

  Future<void> _handleRefresh(BuildContext context) async {
    final bloc = context.read<MyTicketsBloc>();
    bloc.add(MyTicketsRefreshRequested(languageCode: localeCode));
    await bloc.stream
        .firstWhere((MyTicketsState next) => !next.isLoading)
        .timeout(
          const Duration(seconds: 5),
          onTimeout: () => bloc.state,
        );
  }

  ({String title, String subtitle}) _resolveFilterEmptyCopy(
    MyTicketsFilter filter,
  ) {
    return switch (filter) {
      MyTicketsFilter.upcoming => (
        title: l10n.myTicketsEmptyUpcomingTitle,
        subtitle: l10n.myTicketsEmptyUpcomingSubtitle,
      ),
      MyTicketsFilter.completed => (
        title: l10n.myTicketsEmptyCompletedTitle,
        subtitle: l10n.myTicketsEmptyCompletedSubtitle,
      ),
      MyTicketsFilter.history => (
        title: l10n.myTicketsEmptyHistoryTitle,
        subtitle: l10n.myTicketsEmptyHistorySubtitle,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    switch (state.status) {
      case MyTicketsStatus.unauthenticated:
        return const SizedBox.shrink();
      case MyTicketsStatus.initial:
      case MyTicketsStatus.loading:
        return LoadingView(
          key: const Key('my_tickets_authenticated_loading'),
          message: l10n.loading,
        );
      case MyTicketsStatus.failure:
        return RefreshIndicator(
          onRefresh: () => _handleRefresh(context),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: <Widget>[
              SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  key: const Key('my_tickets_authenticated_error'),
                  failureType: state.failureType ?? FailureType.unknown,
                  onRetry: () => context.read<MyTicketsBloc>().add(
                    MyTicketsRetryRequested(languageCode: localeCode),
                  ),
                ),
              ),
            ],
          ),
        );
      case MyTicketsStatus.empty:
        final isNoTicketsAtAll = state.totalOwnedCount == 0;
        final filterEmptyCopy = _resolveFilterEmptyCopy(state.selectedFilter);

        return RefreshIndicator(
          onRefresh: () => _handleRefresh(context),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: <Widget>[
              SliverFillRemaining(
                hasScrollBody: false,
                child: isNoTicketsAtAll
                    ? EmptyView(
                        key: const Key('my_tickets_empty_all_state'),
                        icon: Icons.confirmation_number_outlined,
                        title: l10n.myTicketsEmptyAllTitle,
                        subtitle: l10n.myTicketsEmptyAllSubtitle,
                        actionLabel: l10n.searchBuses,
                        onAction: () =>
                            GoRouter.maybeOf(context)?.go(RoutePath.home),
                      )
                    : EmptyView(
                        key: const Key('my_tickets_empty_filter_state'),
                        icon: Icons.filter_alt_off_outlined,
                        title: filterEmptyCopy.title,
                        subtitle: filterEmptyCopy.subtitle,
                        actionLabel: l10n.myTicketsRefreshButton,
                        onAction: () => context.read<MyTicketsBloc>().add(
                          MyTicketsRefreshRequested(languageCode: localeCode),
                        ),
                      ),
              ),
            ],
          ),
        );
      case MyTicketsStatus.loaded:
        return RefreshIndicator(
          onRefresh: () => _handleRefresh(context),
          child: ListView.separated(
            key: const Key('my_tickets_authenticated_list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg.w,
              AppSpacing.sm.h,
              AppSpacing.lg.w,
              AppSpacing.xl.h,
            ),
            itemCount: state.tickets.length + 1,
            separatorBuilder: (_, _) => AppSpacing.verticalMd,
            itemBuilder: (BuildContext context, int index) {
              if (index == state.tickets.length) {
                return Padding(
                  padding: EdgeInsets.only(top: AppSpacing.xs.h),
                  child: Text(
                    l10n.myTicketsDemoDataNote,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption(context).copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }
              final ticket = state.tickets[index];
              return MyTicketCard(
                ticket: ticket,
                localeCode: localeCode,
                l10n: l10n,
                canTrackJourney: state.trackableTicketNumbers.contains(
                  ticket.ticketNumber,
                ),
                onTrackJourney: () {
                  GoRouter.maybeOf(context)?.push(
                    RoutePath.journeyTracking,
                    extra: JourneyTrackingArgs(
                      ticketNumber: ticket.ticketNumber,
                    ),
                  );
                },
                onViewTicket: () async {
                  final result = await GoRouter.maybeOf(context)?.push<Object?>(
                    RoutePath.ticketDetails,
                    extra: TicketDetailsArgs(ticketNumber: ticket.ticketNumber),
                  );
                  if (result == true && context.mounted) {
                    context.read<MyTicketsBloc>().add(
                      MyTicketsRefreshRequested(languageCode: localeCode),
                    );
                  }
                },
              );
            },
          ),
        );
    }
  }
}
