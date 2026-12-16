import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/booking_review_state.dart';
import 'package:jatra_nova/features/booking/presentation/bloc/passenger_info_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Displays verified passenger snapshot rows, Adult/Child breakdown, and
/// separate non-seat infant summary on Booking Review (`BK-01`, `BK-02`).
class BookingReviewPassengersCard extends StatelessWidget {
  const BookingReviewPassengersCard({
    super.key,
    required this.state,
    required this.l10n,
  });

  final BookingReviewState state;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final breakdown = state.passengerBreakdown;

    final breakdownParts = <String>[
      if (breakdown.adults > 0) l10n.adultsCount(breakdown.adults),
      if (breakdown.children > 0) l10n.childrenCount(breakdown.children),
    ];

    return AppCard(
      key: const Key('booking_review_passengers_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderRadius: 16.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.people_outline_rounded,
                size: 20.0,
                color: colorScheme.primary,
              ),
              AppSpacing.horizontalSm,
              Expanded(
                child: Text(
                  l10n.passengerDetailsTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.verticalSm,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (breakdownParts.isNotEmpty)
                Container(
                  key: const Key('booking_review_breakdown_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999.0),
                  ),
                  child: Text(
                    breakdownParts.join(' • '),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (state.infantCount > 0)
                Container(
                  key: const Key('booking_review_infants_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(999.0),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.child_friendly_outlined,
                        size: 14.0,
                        color: colorScheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: 4.0),
                      Flexible(
                        child: Text(
                          l10n.infantsNoSeatBadge(state.infantCount),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.onSecondaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          AppSpacing.verticalMd,
          for (var i = 0; i < state.passengers.length; i++) ...<Widget>[
            _PassengerSummaryRow(
              item: state.passengers[i],
              isConnecting: state.isConnecting,
              isAuthenticated: state.isAuthenticated,
              l10n: l10n,
            ),
            if (i < state.passengers.length - 1) AppSpacing.verticalSm,
          ],
        ],
      ),
    );
  }
}

class _PassengerSummaryRow extends StatelessWidget {
  const _PassengerSummaryRow({
    required this.item,
    required this.isConnecting,
    required this.isAuthenticated,
    required this.l10n,
  });

  final BookingReviewPassengerItem item;
  final bool isConnecting;
  final bool isAuthenticated;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final idx = item.passengerGroupIndex;
    final title = idx == 1 && isAuthenticated
        ? l10n.passengerSlotPrimaryLabel
        : l10n.passengerSlotNumberLabel(idx);
    final typeLabel = item.passengerType == BookingPassengerType.adult
        ? l10n.adultTypeLabel
        : l10n.childTypeLabel;
    final seatLabel = isConnecting && item.leg2SeatNumber != null
        ? l10n.connectingLegSeatsLabel(
            item.leg1SeatNumber,
            item.leg2SeatNumber!,
          )
        : l10n.assignedSeatLabel(item.leg1SeatNumber);

    return Semantics(
      container: true,
      label: '$title, $typeLabel, $seatLabel, ${item.fullName}, ${item.mobile}',
      child: Container(
        key: Key('booking_review_passenger_$idx'),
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
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 2.0,
                  ),
                  decoration: BoxDecoration(
                    color: item.passengerType == BookingPassengerType.adult
                        ? colorScheme.primaryContainer
                        : colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(999.0),
                  ),
                  child: Text(
                    typeLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: item.passengerType == BookingPassengerType.adult
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 2.0,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999.0),
                  ),
                  child: Text(
                    seatLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            AppSpacing.verticalXs,
            Text(
              item.fullName,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 2.0),
            Text(
              item.email != null
                  ? '${item.mobile} • ${item.email}'
                  : item.mobile,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
