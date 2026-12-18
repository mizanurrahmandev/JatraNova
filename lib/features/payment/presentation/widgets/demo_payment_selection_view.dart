import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/payment/domain/entities/demo_payment_entities.dart';
import 'package:jatra_nova/features/payment/presentation/bloc/demo_payment_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class DemoPaymentSelectionView extends StatelessWidget {
  const DemoPaymentSelectionView({
    super.key,
    required this.state,
    required this.l10n,
    required this.localeCode,
    required this.horizontalPadding,
    required this.verticalPadding,
    required this.bottomBarVerticalPadding,
    required this.onMethodSelected,
    required this.onOutcomeSelected,
    required this.onConfirmPressed,
    required this.onCancelPressed,
  });

  final DemoPaymentState state;
  final AppLocalizations l10n;
  final String localeCode;
  final double horizontalPadding;
  final double verticalPadding;
  final double bottomBarVerticalPadding;
  final ValueChanged<DemoPaymentMethod> onMethodSelected;
  final ValueChanged<DemoPaymentOutcome> onOutcomeSelected;
  final VoidCallback? onConfirmPressed;
  final VoidCallback? onCancelPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final fareSummary = state.fareSummary!;

    return Column(
      children: <Widget>[
        if (state.hasActiveHold)
          DemoPaymentHoldTimerBar(
            remainingSeconds: state.remainingHoldSeconds,
            localeCode: localeCode,
            l10n: l10n,
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _DemoPaymentHeroBanner(l10n: l10n),
                    AppSpacing.verticalLg,
                    _PaymentSummaryCard(
                      state: state,
                      totalAmountText: BookingL10nMapper.formatBdt(
                        fareSummary.totalPayableMinor,
                        localeCode,
                      ),
                      localeCode: localeCode,
                      l10n: l10n,
                    ),
                    AppSpacing.verticalLg,
                    Text(
                      l10n.paymentMethodTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    AppSpacing.verticalSm,
                    _PaymentMethodOptionCard(
                      cardKey: const Key('payment_method_mobile_banking'),
                      icon: Icons.phone_android_rounded,
                      title: l10n.paymentMethodMobileBanking,
                      subtitle: l10n.paymentMethodMobileBankingSubtitle,
                      isSelected:
                          state.selectedMethod ==
                          DemoPaymentMethod.mobileBanking,
                      onTap: () =>
                          onMethodSelected(DemoPaymentMethod.mobileBanking),
                    ),
                    AppSpacing.verticalSm,
                    _PaymentMethodOptionCard(
                      cardKey: const Key('payment_method_card'),
                      icon: Icons.credit_card_rounded,
                      title: l10n.paymentMethodCard,
                      subtitle: l10n.paymentMethodCardSubtitle,
                      isSelected:
                          state.selectedMethod == DemoPaymentMethod.card,
                      onTap: () => onMethodSelected(DemoPaymentMethod.card),
                    ),
                    AppSpacing.verticalSm,
                    _PaymentMethodOptionCard(
                      cardKey: const Key('payment_method_cash_demo'),
                      icon: Icons.payments_outlined,
                      title: l10n.paymentMethodCashDemo,
                      subtitle: l10n.paymentMethodCashDemoSubtitle,
                      isSelected:
                          state.selectedMethod == DemoPaymentMethod.cashDemo,
                      onTap: () =>
                          onMethodSelected(DemoPaymentMethod.cashDemo),
                    ),
                    AppSpacing.verticalLg,
                    _DemoOutcomeSelectorCard(
                      selectedOutcome: state.selectedOutcome,
                      l10n: l10n,
                      onOutcomeSelected: onOutcomeSelected,
                    ),
                    AppSpacing.verticalLg,
                  ],
                ),
              ),
            ),
          ),
        ),
        Container(
          key: const Key('demo_payment_bottom_bar'),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: bottomBarVerticalPadding,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      AppPrimaryButton(
                        key: const Key('demo_payment_confirm_button'),
                        label: l10n.confirmDemoPaymentButton,
                        onPressed: onConfirmPressed,
                      ),
                      AppSpacing.verticalSm,
                      AppSecondaryButton(
                        key: const Key('demo_payment_cancel_button'),
                        label: l10n.cancelPaymentButton,
                        onPressed: onCancelPressed,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class DemoPaymentHoldTimerBar extends StatelessWidget {
  const DemoPaymentHoldTimerBar({
    super.key,
    required this.remainingSeconds,
    required this.localeCode,
    required this.l10n,
  });

  final int remainingSeconds;
  final String localeCode;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isUrgent = remainingSeconds <= 60;

    final bg = isUrgent
        ? (isDark
              ? AppColors.warningSurfaceDark
              : AppColors.warningSurfaceLight)
        : colorScheme.primaryContainer.withValues(alpha: isDark ? 0.45 : 0.7);
    final fg = isUrgent ? AppColors.warning : colorScheme.primary;

    return Semantics(
      liveRegion: true,
      child: Container(
        key: const Key('demo_payment_hold_timer_banner'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            bottom: BorderSide(color: fg.withValues(alpha: 0.25)),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.timer_outlined, size: 18.0, color: fg),
            AppSpacing.horizontalSm,
            Flexible(
              child: Text(
                l10n.holdTimerActiveLabel(
                  BookingL10nMapper.formatCountdown(
                    remainingSeconds,
                    localeCode,
                  ),
                ),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoPaymentHeroBanner extends StatelessWidget {
  const _DemoPaymentHeroBanner({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const Key('demo_payment_notice_banner'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[
            AppColors.heroGradientStart,
            AppColors.ctaNavy,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8.0),
            ),
            child: const Icon(
              Icons.verified_user_outlined,
              color: AppColors.white,
              size: 20.0,
            ),
          ),
          AppSpacing.horizontalMd,
          Expanded(
            child: Text(
              l10n.demoPaymentBannerNotice,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodOptionCard extends StatelessWidget {
  const _PaymentMethodOptionCard({
    required this.cardKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  final Key cardKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      selected: isSelected,
      button: true,
      label: title,
      child: InkWell(
        key: cardKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(12.0),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(12.0),
            border: Border.all(
              color: isSelected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 42.0,
                height: 42.0,
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark
                            ? colorScheme.primaryContainer.withValues(
                                alpha: 0.45,
                              )
                            : AppColors.lightIconBgBlue)
                      : colorScheme.surfaceContainerHighest.withValues(
                          alpha: 0.45,
                        ),
                  borderRadius: BorderRadius.circular(8.0),
                ),
                child: Icon(
                  icon,
                  color: isSelected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
              AppSpacing.horizontalMd,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2.0),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              AppSpacing.horizontalSm,
              Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: isSelected
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoOutcomeSelectorCard extends StatelessWidget {
  const _DemoOutcomeSelectorCard({
    required this.selectedOutcome,
    required this.l10n,
    required this.onOutcomeSelected,
  });

  final DemoPaymentOutcome selectedOutcome;
  final AppLocalizations l10n;
  final ValueChanged<DemoPaymentOutcome> onOutcomeSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.demoOutcomeSelectorTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          AppSpacing.verticalSm,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              _OutcomeChip(
                chipKey: const Key('demo_outcome_success'),
                label: l10n.demoOutcomeSuccess,
                accentColor: AppColors.success,
                isSelected: selectedOutcome == DemoPaymentOutcome.success,
                onTap: () => onOutcomeSelected(DemoPaymentOutcome.success),
              ),
              _OutcomeChip(
                chipKey: const Key('demo_outcome_failed'),
                label: l10n.demoOutcomeFailed,
                accentColor: AppColors.error,
                isSelected: selectedOutcome == DemoPaymentOutcome.failed,
                onTap: () => onOutcomeSelected(DemoPaymentOutcome.failed),
              ),
              _OutcomeChip(
                chipKey: const Key('demo_outcome_cancelled'),
                label: l10n.demoOutcomeCancelled,
                accentColor: AppColors.warning,
                isSelected: selectedOutcome == DemoPaymentOutcome.cancelled,
                onTap: () => onOutcomeSelected(DemoPaymentOutcome.cancelled),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OutcomeChip extends StatelessWidget {
  const _OutcomeChip({
    required this.chipKey,
    required this.label,
    required this.accentColor,
    required this.isSelected,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final Color accentColor;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Semantics(
      selected: isSelected,
      button: true,
      label: label,
      child: InkWell(
        key: chipKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(999.0),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: isSelected
                ? accentColor.withValues(alpha: 0.14)
                : colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(999.0),
            border: Border.all(
              color: isSelected ? accentColor : colorScheme.outlineVariant,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
                size: 16.0,
                color: isSelected ? accentColor : colorScheme.onSurfaceVariant,
              ),
              AppSpacing.horizontalXs,
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: isSelected ? accentColor : colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentSummaryCard extends StatelessWidget {
  const _PaymentSummaryCard({
    required this.state,
    required this.totalAmountText,
    required this.localeCode,
    required this.l10n,
  });

  final DemoPaymentState state;
  final String totalAmountText;
  final String localeCode;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final leg1 = state.leg1Trip;
    final leg2 = state.leg2Trip;
    final conn = state.connectionDetails;
    final isConnecting = state.isConnecting && leg1 != null && leg2 != null;
    final breakdown = state.passengerBreakdown ?? state.args?.passengerBreakdown;
    final seatCount = breakdown?.seatCount ?? state.args?.passengers.length ?? 0;
    final infants = breakdown?.infants ?? 0;
    final passengers = state.args?.passengers ?? const [];

    final dateFmt = DateFormat('EEE, d MMM y', localeCode);
    final timeFmt = DateFormat.jm(localeCode);

    final journeyTypeLabel = state.isConnecting
        ? l10n.connectingJourneyBadge
        : l10n.directJourneyBadge;
    final String? routeText = leg1 == null
        ? null
        : isConnecting
        ? '${leg1.origin.cityName} → ${leg2.destination.cityName}'
        : '${leg1.origin.cityName} → ${leg1.destination.cityName}';
    final String? departureText = leg1 == null
        ? null
        : '${dateFmt.format(leg1.departureAt)} • ${timeFmt.format(leg1.departureAt)}';
    final String? operatorBusText = leg1 == null
        ? null
        : isConnecting
        ? leg1.operator.name
        : '${leg1.operator.name} • ${leg1.busName} (${BookingL10nMapper.resolveBusType(l10n, leg1.busType)})';

    final String seatsText;
    if (state.leg1SeatNumbers.isNotEmpty) {
      if (state.isConnecting && state.leg2SeatNumbers.isNotEmpty) {
        seatsText = l10n.connectingLegSeatsLabel(
          state.leg1SeatNumbers.join(', '),
          state.leg2SeatNumbers.join(', '),
        );
      } else {
        seatsText = state.leg1SeatNumbers.join(', ');
      }
    } else {
      seatsText = l10n.seatsCountBadge(seatCount);
    }

    final String passengerCountSummary = infants > 0
        ? l10n.seatsWithInfantsSummary(
            l10n.seatsCountBadge(seatCount),
            l10n.infantsCount(infants),
          )
        : (seatCount == 1
              ? l10n.passengerSingular(1)
              : l10n.passengerPlural(seatCount));
    final passengerNames = passengers
        .map((p) => p.fullName.trim())
        .where((name) => name.isNotEmpty)
        .join(', ');
    final passengerSummaryText = passengerNames.isEmpty
        ? passengerCountSummary
        : '$passengerCountSummary ($passengerNames)';

    return AppCard(
      key: const Key('demo_payment_summary_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.bookingSummaryTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              AppSpacing.horizontalSm,
              Container(
                key: const Key('demo_payment_journey_type_badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 4.0,
                ),
                decoration: BoxDecoration(
                  color: state.isConnecting
                      ? AppColors.connectingAccent
                      : colorScheme.primary,
                  borderRadius: BorderRadius.circular(12.0),
                ),
                child: Text(
                  journeyTypeLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (routeText != null) ...<Widget>[
            AppSpacing.verticalMd,
            _SummaryRow(
              rowKey: const Key('demo_payment_summary_route'),
              label: l10n.routeLabel,
              value: routeText,
            ),
            if (departureText != null) ...<Widget>[
              AppSpacing.verticalXs,
              _SummaryRow(
                rowKey: const Key('demo_payment_summary_departure'),
                label: l10n.departureLabel,
                value: departureText,
              ),
            ],
            if (operatorBusText != null) ...<Widget>[
              AppSpacing.verticalXs,
              _SummaryRow(
                rowKey: const Key('demo_payment_summary_operator'),
                label: l10n.operatorBusLabel,
                value: operatorBusText,
              ),
            ],
            if (isConnecting) ...<Widget>[
              if (conn != null) ...<Widget>[
                AppSpacing.verticalXs,
                _SummaryRow(
                  rowKey: const Key('demo_payment_summary_transfer_hub'),
                  label: l10n.transferPointLabel,
                  value: conn.hubStopName,
                ),
              ],
              AppSpacing.verticalXs,
              _SummaryRow(
                rowKey: const Key('demo_payment_summary_leg1'),
                label: l10n.journeyLegLabel(1),
                value:
                    '${leg1.origin.cityName} → ${leg1.destination.cityName} • ${leg1.busName} (${BookingL10nMapper.resolveBusType(l10n, leg1.busType)}) • ${timeFmt.format(leg1.departureAt)}',
              ),
              AppSpacing.verticalXs,
              _SummaryRow(
                rowKey: const Key('demo_payment_summary_leg2'),
                label: l10n.journeyLegLabel(2),
                value:
                    '${leg2.origin.cityName} → ${leg2.destination.cityName} • ${leg2.busName} (${BookingL10nMapper.resolveBusType(l10n, leg2.busType)}) • ${dateFmt.format(leg2.departureAt)}, ${timeFmt.format(leg2.departureAt)}',
              ),
            ],
            AppSpacing.verticalXs,
            _SummaryRow(
              rowKey: const Key('demo_payment_summary_seats'),
              label: l10n.selectedSeatsLabel,
              value: seatsText,
            ),
            AppSpacing.verticalXs,
            _SummaryRow(
              rowKey: const Key('demo_payment_summary_passengers'),
              label: l10n.passengersLabel,
              value: passengerSummaryText,
            ),
          ],
          AppSpacing.verticalMd,
          Divider(height: 1.0, color: colorScheme.outlineVariant),
          AppSpacing.verticalMd,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.totalAmountLabel,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AppSpacing.horizontalSm,
              Flexible(
                child: Text(
                  totalAmountText,
                  key: const Key('demo_payment_total_amount'),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    this.rowKey,
    required this.label,
    required this.value,
  });

  final Key? rowKey;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      key: rowKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 112.0,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        AppSpacing.horizontalSm,
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
