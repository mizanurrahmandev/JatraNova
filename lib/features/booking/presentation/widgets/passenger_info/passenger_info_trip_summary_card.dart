import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Compact journey summary card displayed at the top of Passenger Details,
/// aligned with the soft blue reference card style across Light/Dark themes.
class PassengerInfoTripSummaryCard extends StatelessWidget {
  const PassengerInfoTripSummaryCard({
    super.key,
    required this.state,
    required this.l10n,
    required this.localeCode,
  });

  final PassengerInfoState state;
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
    final isDark = theme.brightness == Brightness.dark;
    final dateFmt = DateFormat('EEE, d MMM y', localeCode);
    final timeFmt = DateFormat.jm(localeCode);

    final leg2 = state.leg2Trip;
    final connection = state.connectionDetails;
    final destinationCity = state.isConnecting && leg2 != null
        ? leg2.destination.cityName
        : leg1.destination.cityName;

    final cardBg = isDark
        ? colorScheme.primaryContainer.withValues(alpha: 0.32)
        : AppColors.lightIconBgBlue;
    final iconBg = isDark
        ? colorScheme.surfaceContainerHigh
        : colorScheme.surface;

    return Container(
      key: const Key('passenger_info_trip_summary_card'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 44.0,
                height: 44.0,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12.0),
                ),
                child: Icon(
                  Icons.directions_bus_rounded,
                  color: colorScheme.primary,
                  size: 24.0,
                ),
              ),
              AppSpacing.horizontalMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${leg1.origin.cityName} → $destinationCity',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    AppSpacing.verticalXs,
                    Text(
                      '${dateFmt.format(leg1.departureAt)} • ${timeFmt.format(leg1.departureAt)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    AppSpacing.verticalXs,
                    Text(
                      '${leg1.operator.name} (${BookingL10nMapper.resolveBusType(l10n, leg1.busType)})',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (state.isConnecting && connection != null) ...<Widget>[
            AppSpacing.verticalMd,
            _ConnectingLegSummary(
              leg1: connection.leg1,
              leg2: connection.leg2,
              hubStopName: connection.hubStopName,
              l10n: l10n,
              timeFmt: timeFmt,
            ),
          ],
          AppSpacing.verticalMd,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              _InfoPill(
                icon: Icons.event_seat_outlined,
                label: l10n.seatsRequiredSummary(state.seatCount),
                bg: colorScheme.surface.withValues(alpha: isDark ? 0.7 : 0.9),
                fg: colorScheme.primary,
              ),
              if (state.infantCount > 0)
                _InfoPill(
                  key: const Key('passenger_info_infants_badge'),
                  icon: Icons.child_friendly_outlined,
                  label: l10n.infantsNoSeatBadge(state.infantCount),
                  bg: colorScheme.secondaryContainer,
                  fg: colorScheme.onSecondaryContainer,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConnectingLegSummary extends StatelessWidget {
  const _ConnectingLegSummary({
    required this.leg1,
    required this.leg2,
    required this.hubStopName,
    required this.l10n,
    required this.timeFmt,
  });

  final TripDetailsEntity leg1;
  final TripDetailsEntity leg2;
  final String hubStopName;
  final AppLocalizations l10n;
  final DateFormat timeFmt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.transferHubLabel(hubStopName),
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.primary,
            ),
          ),
          AppSpacing.verticalXs,
          Text(
            '${l10n.legLabel(1)}: ${leg1.origin.cityName} → ${leg1.destination.cityName} (${timeFmt.format(leg1.departureAt)})',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          AppSpacing.verticalXs,
          Text(
            '${l10n.legLabel(2)}: ${leg2.origin.cityName} → ${leg2.destination.cityName} (${timeFmt.format(leg2.departureAt)})',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    super.key,
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15.0, color: fg),
          const SizedBox(width: 6.0),
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
