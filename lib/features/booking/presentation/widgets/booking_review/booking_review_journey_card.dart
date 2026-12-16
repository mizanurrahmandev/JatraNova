import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_assets.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_state.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Top journey, coach, route, schedule, and seat-summary card on Booking Review,
/// styled after the primary Booking Review reference across Light/Dark themes.
class BookingReviewJourneyCard extends StatelessWidget {
  const BookingReviewJourneyCard({
    super.key,
    required this.state,
    required this.l10n,
    required this.localeCode,
  });

  final BookingReviewState state;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final leg1 = state.leg1Trip;
    if (leg1 == null) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateFmt = DateFormat('EEE, d MMM y', localeCode);
    final timeFmt = DateFormat.jm(localeCode);
    final leg2 = state.leg2Trip;
    final conn = state.connectionDetails;

    final photoIndex =
        leg1.tripId.codeUnits.fold<int>(0, (int sum, int c) => sum + c) %
        AppAssets.popularBusPhotos.length;
    final heroAsset = AppAssets.popularBusPhotos[photoIndex];
    final isAcCoach = leg1.busType.toLowerCase().contains('ac');
    final coachBadgeBg = isAcCoach ? AppColors.success : colorScheme.primary;
    final coachLabel = BookingL10nMapper.resolveBusType(l10n, leg1.busType);

    return AppCard(
      key: const Key('booking_review_journey_card'),
      padding: EdgeInsets.zero,
      borderRadius: 16.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              0,
            ),
            child: Stack(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12.0),
                  child: SizedBox(
                    height: 148.0,
                    width: double.infinity,
                    child: Image.asset(
                      heroAsset,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: AppColors.lightIconBgBlue,
                        child: Icon(
                          Icons.directions_bus_rounded,
                          size: 48.0,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: AppSpacing.sm,
                  left: AppSpacing.sm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 4.0,
                    ),
                    decoration: BoxDecoration(
                      color: state.isConnecting
                          ? AppColors.connectingAccent
                          : colorScheme.surface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(999.0),
                    ),
                    child: Text(
                      state.isConnecting
                          ? l10n.connectingJourneyBadge
                          : l10n.directJourneyBadge,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: state.isConnecting
                            ? AppColors.white
                            : colorScheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: AppSpacing.sm,
                  right: AppSpacing.sm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 4.0,
                    ),
                    decoration: BoxDecoration(
                      color: coachBadgeBg,
                      borderRadius: BorderRadius.circular(999.0),
                    ),
                    child: Text(
                      coachLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  leg1.operator.name,
                  key: const Key('booking_review_operator_name'),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2.0),
                Text(
                  '${leg1.busName} • $coachLabel',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                AppSpacing.verticalMd,
                if (!state.isConnecting || conn == null || leg2 == null)
                  _DirectJourneyRouteBlock(
                    trip: leg1,
                    l10n: l10n,
                    localeCode: localeCode,
                    dateFmt: dateFmt,
                    timeFmt: timeFmt,
                  )
                else
                  _ConnectingJourneyRouteBlock(
                    connection: conn,
                    l10n: l10n,
                    localeCode: localeCode,
                    dateFmt: dateFmt,
                    timeFmt: timeFmt,
                  ),
                AppSpacing.verticalMd,
                Divider(color: colorScheme.outlineVariant, height: 1.0),
                AppSpacing.verticalMd,
                _SeatsSummaryRow(state: state, l10n: l10n),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectJourneyRouteBlock extends StatelessWidget {
  const _DirectJourneyRouteBlock({
    required this.trip,
    required this.l10n,
    required this.localeCode,
    required this.dateFmt,
    required this.timeFmt,
  });

  final TripDetailsEntity trip;
  final AppLocalizations l10n;
  final String localeCode;
  final DateFormat dateFmt;
  final DateFormat timeFmt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final durationText = BookingL10nMapper.formatDuration(
      l10n,
      trip.duration,
      localeCode,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          dateFmt.format(trip.departureAt),
          style: theme.textTheme.labelMedium?.copyWith(
            color: colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        AppSpacing.verticalSm,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: _RouteEndpointColumn(
                icon: Icons.location_on_outlined,
                iconColor: colorScheme.primary,
                cityName: trip.origin.cityName,
                terminalName: trip.origin.terminalPoint,
                timeText: timeFmt.format(trip.departureAt),
                alignEnd: false,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 6.0,
              ),
              child: Icon(
                Icons.arrow_forward_rounded,
                size: 20.0,
                color: colorScheme.primary,
              ),
            ),
            Expanded(
              child: _RouteEndpointColumn(
                icon: Icons.flag_outlined,
                iconColor: colorScheme.secondary,
                cityName: trip.destination.cityName,
                terminalName: trip.destination.terminalPoint,
                timeText: timeFmt.format(trip.arrivalAt),
                alignEnd: true,
              ),
            ),
          ],
        ),
        AppSpacing.verticalSm,
        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.schedule_rounded,
                size: 15.0,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4.0),
              Text(
                durationText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConnectingJourneyRouteBlock extends StatelessWidget {
  const _ConnectingJourneyRouteBlock({
    required this.connection,
    required this.l10n,
    required this.localeCode,
    required this.dateFmt,
    required this.timeFmt,
  });

  final ConnectionDetailsEntity connection;
  final AppLocalizations l10n;
  final String localeCode;
  final DateFormat dateFmt;
  final DateFormat timeFmt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final waitDuration = Duration(minutes: connection.bufferMinutes);
    final totalDuration = BookingL10nMapper.formatDuration(
      l10n,
      connection.totalDuration,
      localeCode,
    );
    final waitText = BookingL10nMapper.formatDuration(
      l10n,
      waitDuration,
      localeCode,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '${connection.leg1.origin.cityName} → ${connection.leg2.destination.cityName}',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2.0),
        Text(
          '${dateFmt.format(connection.leg1.departureAt)} • ${l10n.totalDurationLabel(totalDuration)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        AppSpacing.verticalSm,
        Text(
          l10n.bookingReviewConnectingNotice,
          key: const Key('booking_review_connecting_notice'),
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        AppSpacing.verticalMd,
        _ConnectingLegBox(
          legOrder: 1,
          trip: connection.leg1,
          l10n: l10n,
          timeFmt: timeFmt,
        ),
        AppSpacing.verticalSm,
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: AppColors.connectingAccent.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10.0),
            border: Border.all(
              color: AppColors.connectingAccent.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.transferHubLabel(connection.hubStopName),
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2.0),
              Text(
                l10n.layoverWaitLabel(
                  waitText,
                  connection.minBufferMinutes,
                  connection.maxBufferMinutes,
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        AppSpacing.verticalSm,
        _ConnectingLegBox(
          legOrder: 2,
          trip: connection.leg2,
          l10n: l10n,
          timeFmt: timeFmt,
        ),
      ],
    );
  }
}

class _ConnectingLegBox extends StatelessWidget {
  const _ConnectingLegBox({
    required this.legOrder,
    required this.trip,
    required this.l10n,
    required this.timeFmt,
  });

  final int legOrder;
  final TripDetailsEntity trip;
  final AppLocalizations l10n;
  final DateFormat timeFmt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      key: Key('booking_review_leg_$legOrder'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceSecondary
            : AppColors.lightSurfaceSecondary,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${l10n.legLabel(legOrder)}: ${trip.origin.cityName} → ${trip.destination.cityName}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2.0),
          Text(
            '${trip.busName} (${BookingL10nMapper.resolveBusType(l10n, trip.busType)})',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          AppSpacing.verticalXs,
          Text(
            '${timeFmt.format(trip.departureAt)} (${trip.origin.terminalPoint}) → ${timeFmt.format(trip.arrivalAt)} (${trip.destination.terminalPoint})',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteEndpointColumn extends StatelessWidget {
  const _RouteEndpointColumn({
    required this.icon,
    required this.iconColor,
    required this.cityName,
    required this.terminalName,
    required this.timeText,
    required this.alignEnd,
  });

  final IconData icon;
  final Color iconColor;
  final String cityName;
  final String terminalName;
  final String timeText;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final alignment = alignEnd
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start;
    final textAlign = alignEnd ? TextAlign.end : TextAlign.start;

    return Column(
      crossAxisAlignment: alignment,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 16.0, color: iconColor),
            const SizedBox(width: 4.0),
            Flexible(
              child: Text(
                cityName,
                textAlign: textAlign,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2.0),
        Text(
          timeText,
          textAlign: textAlign,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 2.0),
        Text(
          terminalName,
          textAlign: textAlign,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SeatsSummaryRow extends StatelessWidget {
  const _SeatsSummaryRow({required this.state, required this.l10n});

  final BookingReviewState state;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final seatsLabel = l10n.seatsRequiredSummary(state.seatCount);

    final String seatDetail = state.isConnecting
        ? l10n.connectingLegSeatsLabel(
            state.leg1SeatNumbers.join(', '),
            state.leg2SeatNumbers.join(', '),
          )
        : l10n.seatsWithListSummary(
            seatsLabel,
            state.leg1SeatNumbers.join(', '),
          );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(
          Icons.event_seat_outlined,
          size: 20.0,
          color: colorScheme.primary,
        ),
        AppSpacing.horizontalMd,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.selectedSeatsLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2.0),
              Text(
                seatDetail,
                key: const Key('booking_review_selected_seats_text'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
