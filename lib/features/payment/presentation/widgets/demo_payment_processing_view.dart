import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class DemoPaymentProcessingView extends StatelessWidget {
  const DemoPaymentProcessingView({
    super.key,
    required this.l10n,
  });

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Center(
      key: const Key('demo_payment_processing_view'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  SizedBox(
                    width: 88.0,
                    height: 88.0,
                    child: CircularProgressIndicator(
                      strokeWidth: 4.0,
                      color: colorScheme.primary,
                      backgroundColor: colorScheme.primaryContainer.withValues(
                        alpha: 0.4,
                      ),
                    ),
                  ),
                  Container(
                    width: 64.0,
                    height: 64.0,
                    decoration: BoxDecoration(
                      color: isDark
                          ? colorScheme.primaryContainer.withValues(alpha: 0.45)
                          : AppColors.lightIconBgBlue,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.directions_bus_rounded,
                      size: 32.0,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
              AppSpacing.verticalLg,
              Text(
                l10n.processingYourPaymentTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              AppSpacing.verticalSm,
              Text(
                l10n.processingYourPaymentSubtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              AppSpacing.verticalXl,
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  children: <Widget>[
                    _ProcessingStepRow(
                      label: l10n.processingStepValidatingPayment,
                      isActive: true,
                    ),
                    AppSpacing.verticalMd,
                    _ProcessingStepRow(
                      label: l10n.processingStepCreatingBooking,
                      isActive: true,
                    ),
                    AppSpacing.verticalMd,
                    _ProcessingStepRow(
                      label: l10n.processingStepIssuingTickets,
                      isActive: false,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProcessingStepRow extends StatelessWidget {
  const _ProcessingStepRow({
    required this.label,
    required this.isActive,
  });

  final String label;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      children: <Widget>[
        Icon(
          isActive
              ? Icons.check_circle_rounded
              : Icons.hourglass_top_rounded,
          size: 20.0,
          color: isActive ? AppColors.success : colorScheme.primary,
        ),
        AppSpacing.horizontalMd,
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
