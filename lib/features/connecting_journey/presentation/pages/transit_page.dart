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
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/core/widgets/profile_section_header.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/bloc/transit_overview_bloc.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/bloc/transit_overview_event.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/bloc/transit_overview_state.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/widgets/transit_how_it_works_card.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/widgets/transit_preview_card.dart';
import 'package:jatra_nova/features/connecting_journey/presentation/widgets/transit_quick_search_card.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Guest-accessible Transit Overview & Corridor Discovery page reached
/// conditionally from empty direct Search Results (`RoutePath.connectingJourney`).
class TransitPage extends StatelessWidget {
  const TransitPage({super.key, this.initialCriteria});

  final SearchCriteria? initialCriteria;

  @override
  Widget build(BuildContext context) {
    final localeCode = context.read<LocaleBloc>().state.locale.languageCode;
    return BlocProvider<TransitOverviewBloc>(
      create: (_) => getIt<TransitOverviewBloc>()
        ..add(
          TransitOverviewStarted(
            languageCode: localeCode,
            initialCriteria: initialCriteria,
          ),
        ),
      child: const _TransitView(),
    );
  }
}

class _TransitView extends StatelessWidget {
  const _TransitView();

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybeOf(context)?.maybePop();
    }
  }

  void _showSnack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _pickLocation(
    BuildContext context,
    SearchCriteria criteria,
    SelectLocationField field,
  ) async {
    final selected = await context.push<StopEntity>(
      RoutePath.selectLocation,
      extra: SelectLocationArgs(
        field: field,
        selectedStop: field == SelectLocationField.from
            ? criteria.originStop
            : criteria.destinationStop,
        oppositeStop: field == SelectLocationField.from
            ? criteria.destinationStop
            : criteria.originStop,
      ),
    );
    if (selected != null && context.mounted) {
      context.read<TransitOverviewBloc>().add(
        field == SelectLocationField.from
            ? TransitOverviewOriginUpdated(selected)
            : TransitOverviewDestinationUpdated(selected),
      );
    }
  }

  Future<void> _pickDate(BuildContext context, SearchCriteria criteria) async {
    final picked = await context.push<DateTime>(
      RoutePath.selectDate,
      extra: criteria.journeyDate,
    );
    if (picked != null && context.mounted) {
      context.read<TransitOverviewBloc>().add(
        TransitOverviewDateUpdated(picked),
      );
    }
  }

  Future<void> _pickPassengers(
    BuildContext context,
    SearchCriteria criteria,
  ) async {
    final updated = await context.push<PassengerBreakdown>(
      RoutePath.passengers,
      extra: criteria.passengers,
    );
    if (updated != null && context.mounted) {
      context.read<TransitOverviewBloc>().add(
        TransitOverviewPassengersUpdated(updated),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final localeCode = context.watch<LocaleBloc>().state.locale.languageCode;

    return MultiBlocListener(
      listeners: <BlocListener<dynamic, dynamic>>[
        BlocListener<LocaleBloc, LocaleState>(
          listenWhen: (LocaleState prev, LocaleState curr) =>
              prev.locale.languageCode != curr.locale.languageCode,
          listener: (BuildContext context, LocaleState localeState) {
            context.read<TransitOverviewBloc>().add(
              TransitOverviewLocaleChanged(
                languageCode: localeState.locale.languageCode,
              ),
            );
          },
        ),
        BlocListener<TransitOverviewBloc, TransitOverviewState>(
          listenWhen: (TransitOverviewState prev, TransitOverviewState curr) =>
              curr.validationError != null &&
              prev.validationError != curr.validationError,
          listener: (BuildContext context, TransitOverviewState state) {
            final error = state.validationError;
            if (error == null) {
              return;
            }
            final message = switch (error) {
              TransitValidationError.sameOriginDestination =>
                l10n.sameOriginDestinationError,
              TransitValidationError.pastDate => l10n.pastDateError,
              TransitValidationError.invalidPassengers =>
                l10n.invalidPassengersError,
            };
            _showSnack(context, message);
            context.read<TransitOverviewBloc>().add(
              const TransitOverviewValidationCleared(),
            );
          },
        ),
        BlocListener<TransitOverviewBloc, TransitOverviewState>(
          listenWhen: (TransitOverviewState prev, TransitOverviewState curr) =>
              curr.submittedArgs != null &&
              prev.submittedArgs != curr.submittedArgs,
          listener: (BuildContext context, TransitOverviewState state) {
            final args = state.submittedArgs;
            if (args == null) {
              return;
            }
            context.read<TransitOverviewBloc>().add(
              const TransitOverviewNavigationHandled(),
            );
            context.push(RoutePath.searchResults, extra: args);
          },
        ),
      ],
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: Text(l10n.transitOverviewTitle),
          leading: IconButton(
            key: const Key('transit_back_button'),
            icon: const Icon(Icons.arrow_back),
            onPressed: () => _handleBack(context),
          ),
        ),
        body: SafeArea(
          child: BlocBuilder<TransitOverviewBloc, TransitOverviewState>(
            builder: (BuildContext context, TransitOverviewState state) {
              if (state.status == TransitOverviewStatus.initial ||
                  state.status == TransitOverviewStatus.loading) {
                return const LoadingView(key: Key('transit_loading_view'));
              }

              if (state.status == TransitOverviewStatus.failure ||
                  state.criteria == null) {
                return ErrorView(
                  key: const Key('transit_error_view'),
                  failureType: state.failure?.type ?? FailureType.database,
                  onRetry: () => context.read<TransitOverviewBloc>().add(
                    TransitOverviewRetried(languageCode: localeCode),
                  ),
                );
              }

              final criteria = state.criteria!;
              return SingleChildScrollView(
                key: const Key('transit_overview_scroll'),
                padding: EdgeInsets.all(AppSpacing.lg.w),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        TransitHowItWorksCard(l10n: l10n),
                        AppSpacing.verticalLg,
                        TransitQuickSearchCard(
                          criteria: criteria,
                          l10n: l10n,
                          localeCode: localeCode,
                          isLoadingPreview: state.isRefreshingPreview,
                          onPickOrigin: () => _pickLocation(
                            context,
                            criteria,
                            SelectLocationField.from,
                          ),
                          onPickDestination: () => _pickLocation(
                            context,
                            criteria,
                            SelectLocationField.to,
                          ),
                          onSwapStops: () =>
                              context.read<TransitOverviewBloc>().add(
                                const TransitOverviewLocationsSwapped(),
                              ),
                          onPickDate: () => _pickDate(context, criteria),
                          onPickPassengers: () =>
                              _pickPassengers(context, criteria),
                          onSearchTransit: () =>
                              context.read<TransitOverviewBloc>().add(
                                const TransitOverviewSearchRequested(),
                              ),
                        ),
                        AppSpacing.verticalXl,
                        ProfileSectionHeader(
                          title: l10n.transitAvailablePreviewTitle,
                          leadingIcon: Icons.alt_route_rounded,
                        ),
                        AppSpacing.verticalSm,
                        if (state.connectingJourneys.isEmpty)
                          EmptyView(
                            key: const Key('transit_preview_empty_view'),
                            icon: Icons.directions_bus_outlined,
                            title: l10n.transitPreviewEmptyTitle,
                            subtitle: l10n.transitPreviewEmptySubtitle,
                          )
                        else
                          for (
                            var i = 0;
                            i < state.connectingJourneys.length;
                            i++
                          ) ...<Widget>[
                            if (i > 0) AppSpacing.verticalMd,
                            TransitPreviewCard(
                              item: state.connectingJourneys[i],
                              l10n: l10n,
                              localeCode: localeCode,
                              onTap: () {
                                final item = state.connectingJourneys[i];
                                if (item.legs.length >= 2) {
                                  context.push(
                                    RoutePath.connectionDetails,
                                    extra: ConnectionDetailsArgs(
                                      leg1TripId: item.legs[0].tripId,
                                      leg2TripId: item.legs[1].tripId,
                                      criteria: criteria,
                                    ),
                                  );
                                }
                              },
                            ),
                          ],
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
