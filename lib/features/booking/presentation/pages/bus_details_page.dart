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
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/bus_details_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/bus_details_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/bus_details_state.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/trip_summary_sections.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Direct point-to-point Bus Details screen displaying schedule, facilities,
/// cancellation policy, and Ticket Exchange eligibility before Seat Selection.
class BusDetailsPage extends StatelessWidget {
  const BusDetailsPage({super.key, required this.args});

  final BusDetailsArgs args;

  @override
  Widget build(BuildContext context) {
    final languageCode = context.read<LocaleBloc>().state.locale.languageCode;
    return BlocProvider<BusDetailsBloc>(
      create: (_) => getIt<BusDetailsBloc>()
        ..add(
          BusDetailsStarted(tripId: args.tripId, languageCode: languageCode),
        ),
      child: _BusDetailsView(args: args),
    );
  }
}

class _BusDetailsView extends StatelessWidget {
  const _BusDetailsView({required this.args});

  final BusDetailsArgs args;

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else {
      Navigator.maybeOf(context)?.maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final localeCode = context.watch<LocaleBloc>().state.locale.languageCode;

    return BlocListener<LocaleBloc, LocaleState>(
      listenWhen: (LocaleState prev, LocaleState curr) =>
          prev.locale.languageCode != curr.locale.languageCode,
      listener: (BuildContext context, LocaleState localeState) {
        context.read<BusDetailsBloc>().add(
          BusDetailsStarted(
            tripId: args.tripId,
            languageCode: localeState.locale.languageCode,
          ),
        );
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.busDetailsTitle),
          leading: IconButton(
            key: const Key('bus_details_back_button'),
            icon: const Icon(Icons.arrow_back),
            onPressed: () => _navigateBack(context),
          ),
        ),
        body: BlocBuilder<BusDetailsBloc, BusDetailsState>(
          builder: (BuildContext context, BusDetailsState state) {
            if (state.isLoading) {
              return const LoadingView(key: Key('bus_details_loading_view'));
            }

            if (state.status == BusDetailsStatus.failure ||
                state.trip == null) {
              return ErrorView(
                key: const Key('bus_details_error_view'),
                failureType: state.failure?.type ?? FailureType.notFound,
                message: BookingL10nMapper.resolveFailureMessage(
                  l10n,
                  state.failure,
                ),
                onRetry: () => context.read<BusDetailsBloc>().add(
                  BusDetailsStarted(
                    tripId: args.tripId,
                    languageCode: localeCode,
                  ),
                ),
              );
            }

            final trip = state.trip!;
            final seatCount = args.criteria.requiredSeats;
            final infantCount = args.criteria.passengers.infants;
            final totalFareMinor = trip.fareMinor * seatCount;

            return Column(
              children: <Widget>[
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(AppSpacing.lg.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        TripScheduleCard(trip: trip, localeCode: localeCode),
                        AppSpacing.verticalLg,
                        TripFacilitiesCard(facilities: trip.facilities),
                        AppSpacing.verticalLg,
                        TripPoliciesCard(
                          operatorEntity: trip.operator,
                          isConnecting: false,
                          hideTicketFlexInfoBehindCheckbox: true,
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.lg.w,
                    AppSpacing.md.h,
                    AppSpacing.lg.w,
                    AppSpacing.lg.h,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    border: Border(
                      top: BorderSide(color: colorScheme.outlineVariant),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    infantCount > 0
                                        ? l10n.seatsWithInfantsSummary(
                                            l10n.seatsRequiredSummary(
                                              seatCount,
                                            ),
                                            l10n.infantsCount(infantCount),
                                          )
                                        : l10n.seatsRequiredSummary(seatCount),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: colorScheme.onSurface,
                                    ),
                                  ),
                                  Text(
                                    l10n.totalFareLabel,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              BookingL10nMapper.formatBdt(
                                totalFareMinor,
                                localeCode,
                              ),
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        AppSpacing.verticalMd,
                        AppPrimaryButton(
                          key: const Key('bus_details_select_seats_button'),
                          label: l10n.selectSeatsButton,
                          leadingIcon: Icons.event_seat_rounded,
                          onPressed: () => context.push(
                            RoutePath.seatSelection,
                            extra: SeatSelectionArgs(
                              isConnecting: false,
                              leg1TripId: trip.tripId,
                              requiredSeatCount: seatCount,
                              infantCount: infantCount,
                              passengerBreakdown: args.criteria.passengers,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
