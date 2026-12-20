import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_bloc.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_event.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_state.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Displays interactive demo controls strictly to authenticated ticket owners,
/// or an explicit read-only card with zero mutation controls for guests.
class JourneyTrackingDemoControlsCard extends StatelessWidget {
  const JourneyTrackingDemoControlsCard({
    super.key,
    required this.state,
    required this.l10n,
    required this.localeCode,
  });

  final JourneyTrackingState state;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final tracking = state.tracking;
    if (tracking == null || tracking.isUnavailable) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (tracking.isReadOnly) {
      return AppCard(
        key: const Key('journey_tracking_guest_readonly_card'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.visibility_outlined,
                  size: 20.sp,
                  color: colorScheme.primary,
                ),
                AppSpacing.horizontalSm,
                Expanded(
                  child: AppStatusBadge(
                    label: l10n.trackingReadOnlyBadge,
                    tone: AppBadgeTone.info,
                  ),
                ),
              ],
            ),
            AppSpacing.verticalSm,
            Text(
              l10n.trackingGuestReadOnlyNotice,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    final bloc = context.read<JourneyTrackingBloc>();
    final isMutating = state.isMutating;

    return AppCard(
      key: const Key('journey_tracking_demo_controls_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.tune_rounded,
                size: 20.sp,
                color: colorScheme.primary,
              ),
              AppSpacing.horizontalSm,
              Expanded(
                child: Text(
                  l10n.trackingDemoControlsTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          AppSpacing.verticalXs,
          Text(
            l10n.trackingDemoDisclaimer,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          AppSpacing.verticalMd,
          AppPrimaryButton(
            key: const Key('journey_tracking_advance_button'),
            label: l10n.advanceDemoStageButton,
            leadingIcon: Icons.skip_next_rounded,
            isLoading:
                isMutating &&
                state.activeMutation ==
                    JourneyTrackingMutationType.advanceStage,
            onPressed: isMutating || !state.canAdvanceStage
                ? null
                : () {
                    bloc.add(
                      JourneyTrackingAdvanceStageRequested(
                        ticketNumber: tracking.ticketNumber,
                        expectedStage: tracking.stage,
                        languageCode: localeCode,
                      ),
                    );
                  },
          ),
          AppSpacing.verticalSm,
          AppSecondaryButton(
            key: const Key('journey_tracking_delay_button'),
            label: l10n.simulateDelay15mButton,
            leadingIcon: Icons.more_time_rounded,
            isLoading:
                isMutating &&
                state.activeMutation ==
                    JourneyTrackingMutationType.simulateDelay,
            onPressed: isMutating || !state.canSimulateDelay
                ? null
                : () {
                    bloc.add(
                      JourneyTrackingDelaySimulated(
                        ticketNumber: tracking.ticketNumber,
                        expectedStage: tracking.stage,
                        expectedTotalDelayMinutes:
                            tracking.etaSummary.totalEffectiveDelayMinutes,
                        languageCode: localeCode,
                      ),
                    );
                  },
          ),
          AppSpacing.verticalSm,
          AppSecondaryButton(
            key: const Key('journey_tracking_reset_button'),
            label: l10n.resetDemoTrackingButton,
            leadingIcon: Icons.restart_alt_rounded,
            isLoading:
                isMutating &&
                state.activeMutation ==
                    JourneyTrackingMutationType.resetTracking,
            onPressed: isMutating || !state.canResetTracking
                ? null
                : () => _confirmAndReset(
                    context: context,
                    bloc: bloc,
                    ticketNumber: tracking.ticketNumber,
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmAndReset({
    required BuildContext context,
    required JourneyTrackingBloc bloc,
    required String ticketNumber,
  }) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: l10n.trackingResetConfirmTitle,
      description: l10n.trackingResetConfirmDescription(ticketNumber),
      confirmLabel: l10n.resetDemoTrackingButton,
      cancelLabel: l10n.cancel,
      isDestructive: true,
      icon: Icons.restart_alt_rounded,
    );
    if (confirmed == true && context.mounted) {
      bloc.add(
        JourneyTrackingResetRequested(
          ticketNumber: ticketNumber,
          languageCode: localeCode,
        ),
      );
    }
  }
}
