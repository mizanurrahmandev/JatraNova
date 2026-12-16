import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_fare_summary.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Displays authoritative integer-poisha fare breakdown and final payable total
/// without arbitrary fees or discounts (`PD-P05`, `C-04`).
class BookingReviewFareCard extends StatelessWidget {
  const BookingReviewFareCard({
    super.key,
    required this.fareSummary,
    required this.l10n,
    required this.localeCode,
  });

  final BookingFareSummary fareSummary;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final seatsLabel = l10n.seatsRequiredSummary(fareSummary.seatCount);
    final numStyle = const TextStyle(fontFeatures: <FontFeature>[
      FontFeature.tabularFigures(),
    ]);

    return AppCard(
      key: const Key('booking_review_fare_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderRadius: 16.0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.fareBreakdownTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          AppSpacing.verticalMd,
          if (!fareSummary.isConnecting)
            _FareLineRow(
              label:
                  '${l10n.baseFareLabel} (${l10n.seatFareMultiplier(seatsLabel, BookingL10nMapper.formatBdt(fareSummary.leg1PerSeatFareMinor, localeCode))})',
              amountText: BookingL10nMapper.formatBdt(
                fareSummary.baseFareMinor,
                localeCode,
              ),
              amountKey: const Key('booking_review_base_fare_amount'),
              numStyle: numStyle,
            )
          else ...<Widget>[
            _FareLineRow(
              label:
                  '${l10n.legFareLabel(1)} (${l10n.seatFareMultiplier(seatsLabel, BookingL10nMapper.formatBdt(fareSummary.leg1PerSeatFareMinor, localeCode))})',
              amountText: BookingL10nMapper.formatBdt(
                fareSummary.leg1SubtotalMinor,
                localeCode,
              ),
              amountKey: const Key('booking_review_leg1_fare_amount'),
              numStyle: numStyle,
            ),
            if (fareSummary.leg2PerSeatFareMinor != null &&
                fareSummary.leg2SubtotalMinor != null) ...<Widget>[
              AppSpacing.verticalSm,
              _FareLineRow(
                label:
                    '${l10n.legFareLabel(2)} (${l10n.seatFareMultiplier(seatsLabel, BookingL10nMapper.formatBdt(fareSummary.leg2PerSeatFareMinor!, localeCode))})',
                amountText: BookingL10nMapper.formatBdt(
                  fareSummary.leg2SubtotalMinor!,
                  localeCode,
                ),
                amountKey: const Key('booking_review_leg2_fare_amount'),
                numStyle: numStyle,
              ),
            ],
          ],
          AppSpacing.verticalMd,
          Divider(color: colorScheme.outlineVariant, height: 1.0),
          AppSpacing.verticalMd,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                l10n.totalPayableLabel,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
              Text(
                BookingL10nMapper.formatBdt(
                  fareSummary.totalPayableMinor,
                  localeCode,
                ),
                key: const Key('booking_review_total_fare_amount'),
                style: theme.textTheme.titleLarge?.merge(numStyle).copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FareLineRow extends StatelessWidget {
  const _FareLineRow({
    required this.label,
    required this.amountText,
    this.amountKey,
    required this.numStyle,
  });

  final String label;
  final String amountText;
  final Key? amountKey;
  final TextStyle numStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        AppSpacing.horizontalSm,
        Text(
          amountText,
          key: amountKey,
          style: theme.textTheme.bodyMedium?.merge(numStyle).copyWith(
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

/// Authoritative operator cancellation and Ticket Exchange policy notice banner.
class BookingReviewPolicyNotice extends StatelessWidget {
  const BookingReviewPolicyNotice({
    super.key,
    required this.operatorEntity,
    required this.isConnecting,
    required this.l10n,
  });

  final TripOperatorEntity operatorEntity;
  final bool isConnecting;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final policy = operatorEntity.cancellationPolicy;

    final String exchangeNotice;
    if (isConnecting) {
      exchangeNotice = l10n.connectingNonExchangeableNotice;
    } else if (operatorEntity.allowsExchange) {
      exchangeNotice = l10n.exchangeEligibleNotice(
        operatorEntity.exchangeCutoffMinutes,
      );
    } else {
      exchangeNotice = l10n.exchangeNotSupportedNotice;
    }

    final bg = isDark
        ? colorScheme.primaryContainer.withValues(alpha: 0.32)
        : AppColors.lightIconBgBlue;

    return Container(
      key: const Key('booking_review_policy_notice'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: isDark ? 0.35 : 0.18),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.info_outline_rounded,
            size: 20.0,
            color: colorScheme.primary,
          ),
          AppSpacing.horizontalMd,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.cancellationPolicyTitle,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
                AppSpacing.verticalXs,
                Text(
                  '${l10n.cancellationTier24h}: ${l10n.refundPercentageLabel(policy.gte24HoursPercent)} • '
                  '${l10n.cancellationTier6h}: ${l10n.refundPercentageLabel(policy.gte6HoursPercent)} • '
                  '${l10n.cancellationTierUnder6h}: ${l10n.refundPercentageLabel(policy.lt6HoursPercent)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
                AppSpacing.verticalXs,
                Text(
                  exchangeNotice,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                AppSpacing.verticalXs,
                Text(
                  l10n.demoScheduleDisclaimer,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
