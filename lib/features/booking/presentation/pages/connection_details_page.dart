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
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/core/widgets/profile_menu_card.dart';
import 'package:jatra_nova/core/widgets/profile_section_header.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/connection_details_bloc.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/connection_details_event.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/connection_details_state.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/trip_summary_sections.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Same-operator two-leg Connecting Journey Details screen displaying Leg 1,
/// Transfer Hub rules/wait duration, Leg 2, and combined fare before Seat
/// Selection.
class ConnectionDetailsPage extends StatelessWidget {
  const ConnectionDetailsPage({super.key, required this.args});

  final ConnectionDetailsArgs args;

  @override
  Widget build(BuildContext context) {
    final languageCode = context.read<LocaleBloc>().state.locale.languageCode;
    return BlocProvider<ConnectionDetailsBloc>(
      create: (_) => getIt<ConnectionDetailsBloc>()
        ..add(
          ConnectionDetailsStarted(
            leg1TripId: args.leg1TripId,
            leg2TripId: args.leg2TripId,
            languageCode: languageCode,
          ),
        ),
      child: _ConnectionDetailsView(args: args),
    );
  }
}

class _ConnectionDetailsView extends StatelessWidget {
  const _ConnectionDetailsView({required this.args});

  final ConnectionDetailsArgs args;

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
    final isDark = theme.brightness == Brightness.dark;
    final localeCode = context.watch<LocaleBloc>().state.locale.languageCode;

    return BlocListener<LocaleBloc, LocaleState>(
      listenWhen: (LocaleState prev, LocaleState curr) =>
          prev.locale.languageCode != curr.locale.languageCode,
      listener: (BuildContext context, LocaleState localeState) {
        context.read<ConnectionDetailsBloc>().add(
          ConnectionDetailsStarted(
            leg1TripId: args.leg1TripId,
            leg2TripId: args.leg2TripId,
            languageCode: localeState.locale.languageCode,
          ),
        );
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.connectionDetailsTitle),
          leading: IconButton(
            key: const Key('connection_details_back_button'),
            icon: const Icon(Icons.arrow_back),
            onPressed: () => _navigateBack(context),
          ),
        ),
        body: BlocBuilder<ConnectionDetailsBloc, ConnectionDetailsState>(
          builder: (BuildContext context, ConnectionDetailsState state) {
            if (state.isLoading) {
              return const LoadingView(
                key: Key('connection_details_loading_view'),
              );
            }

            if (state.status == ConnectionDetailsStatus.failure ||
                state.connection == null) {
              return ErrorView(
                key: const Key('connection_details_error_view'),
                failureType: state.failure?.type ?? FailureType.notEligible,
                message: BookingL10nMapper.resolveFailureMessage(
                  l10n,
                  state.failure,
                ),
                onRetry: () => context.read<ConnectionDetailsBloc>().add(
                  ConnectionDetailsStarted(
                    leg1TripId: args.leg1TripId,
                    leg2TripId: args.leg2TripId,
                    languageCode: localeCode,
                  ),
                ),
              );
            }

            final conn = state.connection!;
            final seatCount = args.criteria.requiredSeats;
            final infantCount = args.criteria.passengers.infants;
            final combinedTotalMinor = conn.totalFareMinor * seatCount;
            final hasEnoughSeats = conn.minAvailableSeats >= seatCount;

            return Column(
              children: <Widget>[
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(AppSpacing.lg.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        ProfileMenuCard(
                          padding: EdgeInsets.all(AppSpacing.lg.w),
                          children: <Widget>[
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm.w,
                                    vertical: 4.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.connectingAccent,
                                    borderRadius: BorderRadius.circular(999.r),
                                  ),
                                  child: Text(
                                    l10n.connectingJourneyBadge,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: AppColors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                AppSpacing.verticalSm,
                                Text(
                                  '${conn.leg1.origin.cityName} → ${conn.leg2.destination.cityName}',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                                AppSpacing.verticalXs,
                                Text(
                                  l10n.sameOperatorNotice(conn.operator.name),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                AppSpacing.verticalSm,
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        l10n.totalDurationLabel(
                                          BookingL10nMapper.formatDuration(
                                            l10n,
                                            conn.totalDuration,
                                            localeCode,
                                          ),
                                        ),
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                    AppSpacing.horizontalSm,
                                    Text(
                                      BookingL10nMapper.formatBdt(
                                        conn.totalFareMinor,
                                        localeCode,
                                      ),
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: colorScheme.primary,
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                        AppSpacing.verticalLg,
                        TripScheduleCard(
                          trip: conn.leg1,
                          localeCode: localeCode,
                          legOrder: 1,
                        ),
                        AppSpacing.verticalLg,
                        Container(
                          padding: EdgeInsets.all(AppSpacing.lg.w),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceSecondary
                                : AppColors.connectingAccent.withValues(
                                    alpha: 0.08,
                                  ),
                            borderRadius: BorderRadius.circular(18.r),
                            border: Border.all(
                              color: AppColors.connectingAccent.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              ProfileSectionHeader(
                                title: l10n.transferPointTitle,
                                leadingIcon: Icons.transfer_within_a_station,
                              ),
                              AppSpacing.verticalSm,
                              Text(
                                l10n.transferHubLabel(conn.hubStopName),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: isDark
                                      ? colorScheme.onSurface
                                      : AppColors.connectingAccent,
                                ),
                              ),
                              AppSpacing.verticalXs,
                              Text(
                                l10n.layoverWaitLabel(
                                  BookingL10nMapper.formatDuration(
                                    l10n,
                                    Duration(minutes: conn.bufferMinutes),
                                    localeCode,
                                  ),
                                  conn.minBufferMinutes,
                                  conn.maxBufferMinutes,
                                ),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              AppSpacing.verticalXs,
                              Text(
                                conn.transferInstructions,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        AppSpacing.verticalLg,
                        TripScheduleCard(
                          trip: conn.leg2,
                          localeCode: localeCode,
                          legOrder: 2,
                        ),
                        AppSpacing.verticalLg,
                        TripPoliciesCard(
                          operatorEntity: conn.operator,
                          isConnecting: true,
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
                                    ),
                                  ),
                                  Text(
                                    l10n.totalCombinedFareLabel,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              BookingL10nMapper.formatBdt(
                                combinedTotalMinor,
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
                          key: const Key(
                            'connection_details_select_seats_button',
                          ),
                          label: l10n.selectSeatsButton,
                          leadingIcon: Icons.event_seat_rounded,
                          onPressed: hasEnoughSeats
                              ? () => context.push(
                                  RoutePath.seatSelection,
                                  extra: SeatSelectionArgs(
                                    isConnecting: true,
                                    leg1TripId: conn.leg1.tripId,
                                    leg2TripId: conn.leg2.tripId,
                                    requiredSeatCount: seatCount,
                                    infantCount: infantCount,
                                    passengerBreakdown:
                                        args.criteria.passengers,
                                  ),
                                )
                              : null,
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
