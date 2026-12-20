import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_entities.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/journey_tracking_route_args.dart';
import 'package:jatra_nova/features/journey_tracking/domain/entities/tracking_stage.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_bloc.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_event.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/bloc/journey_tracking_state.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/widgets/journey_tracking_demo_controls_card.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/widgets/journey_tracking_eta_card.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/widgets/journey_tracking_l10n_mapper.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/widgets/journey_tracking_schematic_map.dart';
import 'package:jatra_nova/features/journey_tracking/presentation/widgets/journey_tracking_timeline_card.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Displays offline simulated Direct or Transit Journey Tracking powered by
/// [JourneyTrackingBloc].
class JourneyTrackingPage extends StatelessWidget {
  const JourneyTrackingPage({
    super.key,
    required this.args,
  });

  final JourneyTrackingArgs args;

  LocaleBloc? _readLocaleBloc(BuildContext context) {
    try {
      return context.read<LocaleBloc>();
    } catch (_) {
      return null;
    }
  }

  String _resolveLanguageCode(BuildContext context) {
    final blocCode = _readLocaleBloc(context)?.state.locale.languageCode;
    if (blocCode != null && blocCode.isNotEmpty) {
      return blocCode;
    }
    return Localizations.maybeLocaleOf(context)?.languageCode ??
        AppConstants.defaultLanguageCode;
  }

  @override
  Widget build(BuildContext context) {
    final initialLanguageCode = _resolveLanguageCode(context);
    return BlocProvider<JourneyTrackingBloc>(
      create: (_) => getIt<JourneyTrackingBloc>()
        ..add(
          JourneyTrackingStarted(
            ticketNumber: args.ticketNumber,
            guestMobile: args.guestMobile,
            languageCode: initialLanguageCode,
          ),
        ),
      child: _JourneyTrackingView(args: args),
    );
  }
}

class _JourneyTrackingView extends StatelessWidget {
  const _JourneyTrackingView({required this.args});

  final JourneyTrackingArgs args;

  LocaleBloc? _watchLocaleBloc(BuildContext context) {
    try {
      return context.watch<LocaleBloc>();
    } catch (_) {
      return null;
    }
  }

  void _navigateBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    router?.go(RoutePath.myTickets);
  }

  void _showSnackBar(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? colorScheme.error : null,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeBloc = _watchLocaleBloc(context);
    final localeCode =
        localeBloc?.state.locale.languageCode ??
        Localizations.maybeLocaleOf(context)?.languageCode ??
        AppConstants.defaultLanguageCode;

    final scaffold = BlocConsumer<JourneyTrackingBloc, JourneyTrackingState>(
      listenWhen: (previous, current) =>
          previous.status != current.status ||
          previous.failureCode != current.failureCode ||
          previous.failureType != current.failureType,
      listener: (context, state) {
        if (state.status == JourneyTrackingStatus.mutationSuccess) {
          _showSnackBar(
            context,
            JourneyTrackingL10nMapper.mutationSuccessMessage(
              l10n,
              state.activeMutation,
            ),
          );
          return;
        }
        if (state.status == JourneyTrackingStatus.unauthorized &&
            state.hasTracking) {
          _showSnackBar(
            context,
            JourneyTrackingL10nMapper.failureMessage(
              l10n,
              state.failureType ?? FailureType.unauthorized,
              state.failureCode,
            ),
            isError: true,
          );
          return;
        }
        if (state.status == JourneyTrackingStatus.error && state.hasTracking) {
          _showSnackBar(
            context,
            JourneyTrackingL10nMapper.failureMessage(
              l10n,
              state.failureType,
              state.failureCode,
            ),
            isError: true,
          );
        }
      },
      builder: (context, state) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (bool didPop, Object? result) {
            if (didPop) {
              return;
            }
            _navigateBack(context);
          },
          child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              key: const Key('journey_tracking_back_button'),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              constraints: const BoxConstraints(
                minWidth: 48,
                minHeight: 48,
              ),
              onPressed: () => _navigateBack(context),
              icon: const Icon(Icons.arrow_back_ios_new_rounded),
            ),
            title: Text(l10n.journeyTrackingTitle),
            actions: <Widget>[
              IconButton(
                key: const Key('journey_tracking_refresh_button'),
                tooltip: l10n.retry,
                constraints: const BoxConstraints(
                  minWidth: 48,
                  minHeight: 48,
                ),
                onPressed: state.isLoading || state.isMutating
                    ? null
                    : () {
                        context.read<JourneyTrackingBloc>().add(
                          JourneyTrackingRefreshRequested(
                            ticketNumber: args.ticketNumber,
                            guestMobile: args.guestMobile,
                            languageCode: localeCode,
                          ),
                        );
                      },
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: SafeArea(
            child: _buildBody(context, state, l10n, localeCode),
          ),
        ),
        );
      },
    );

    if (localeBloc == null) {
      return scaffold;
    }

    return BlocListener<LocaleBloc, LocaleState>(
      listenWhen: (previous, current) =>
          previous.locale.languageCode != current.locale.languageCode,
      listener: (context, localeState) {
        context.read<JourneyTrackingBloc>().add(
          JourneyTrackingRefreshRequested(
            ticketNumber: args.ticketNumber,
            guestMobile: args.guestMobile,
            languageCode: localeState.locale.languageCode,
          ),
        );
      },
      child: scaffold,
    );
  }

  Widget _buildBody(
    BuildContext context,
    JourneyTrackingState state,
    AppLocalizations l10n,
    String localeCode,
  ) {
    if ((state.status == JourneyTrackingStatus.initial ||
            state.status == JourneyTrackingStatus.loading) &&
        !state.hasTracking) {
      return LoadingView(
        key: const Key('journey_tracking_loading_view'),
        message: l10n.loading,
      );
    }

    if (state.status == JourneyTrackingStatus.unavailable &&
        !state.hasTracking) {
      return EmptyView(
        key: const Key('journey_tracking_unavailable_view'),
        icon: Icons.location_off_rounded,
        title: l10n.trackingUnavailableTitle,
        subtitle: JourneyTrackingL10nMapper.unavailableMessage(
          l10n,
          state.ineligibilityReason,
        ),
        actionLabel: l10n.retry,
        onAction: () {
          context.read<JourneyTrackingBloc>().add(
            JourneyTrackingRefreshRequested(
              ticketNumber: args.ticketNumber,
              guestMobile: args.guestMobile,
              languageCode: localeCode,
            ),
          );
        },
      );
    }

    if (state.status == JourneyTrackingStatus.unauthorized &&
        !state.hasTracking) {
      return EmptyView(
        key: const Key('journey_tracking_unauthorized_view'),
        icon: Icons.lock_outline_rounded,
        title: l10n.trackingUnavailableTitle,
        subtitle: JourneyTrackingL10nMapper.unavailableMessage(
          l10n,
          state.ineligibilityReason ??
              TrackingIneligibilityReason.unauthorizedAccess,
        ),
      );
    }

    if (state.status == JourneyTrackingStatus.error && !state.hasTracking) {
      return ErrorView(
        key: const Key('journey_tracking_error_view'),
        failureType: state.failureType ?? FailureType.database,
        message: JourneyTrackingL10nMapper.failureMessage(
          l10n,
          state.failureType,
          state.failureCode,
        ),
        onRetry: () {
          context.read<JourneyTrackingBloc>().add(
            JourneyTrackingRefreshRequested(
              ticketNumber: args.ticketNumber,
              guestMobile: args.guestMobile,
              languageCode: localeCode,
            ),
          );
        },
      );
    }

    final tracking = state.tracking;
    if (tracking == null || tracking.isUnavailable) {
      return EmptyView(
        key: const Key('journey_tracking_unavailable_view'),
        icon: Icons.location_off_rounded,
        title: l10n.trackingUnavailableTitle,
        subtitle: l10n.trackingUnavailableSubtitle,
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        context.read<JourneyTrackingBloc>().add(
          JourneyTrackingRefreshRequested(
            ticketNumber: args.ticketNumber,
            guestMobile: args.guestMobile,
            languageCode: localeCode,
          ),
        );
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.lg.w,
          vertical: AppSpacing.md.h,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (state.isLoading || state.isMutating) ...<Widget>[
                  const LinearProgressIndicator(
                    key: Key('journey_tracking_inline_progress'),
                  ),
                  AppSpacing.verticalSm,
                ],
                _JourneyTrackingHeroCard(
                  tracking: tracking,
                  l10n: l10n,
                  localeCode: localeCode,
                ),
                AppSpacing.verticalMd,
                JourneyTrackingSchematicMap(
                  tracking: tracking,
                  l10n: l10n,
                ),
                AppSpacing.verticalMd,
                JourneyTrackingEtaCard(
                  tracking: tracking,
                  l10n: l10n,
                  localeCode: localeCode,
                ),
                AppSpacing.verticalMd,
                JourneyTrackingTimelineCard(
                  tracking: tracking,
                  l10n: l10n,
                  localeCode: localeCode,
                ),
                AppSpacing.verticalMd,
                JourneyTrackingDemoControlsCard(
                  state: state,
                  l10n: l10n,
                  localeCode: localeCode,
                ),
                AppSpacing.verticalLg,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _JourneyTrackingHeroCard extends StatelessWidget {
  const _JourneyTrackingHeroCard({
    required this.tracking,
    required this.l10n,
    required this.localeCode,
  });

  final JourneyTrackingEntity tracking;
  final AppLocalizations l10n;
  final String localeCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final firstLeg = tracking.legs.isNotEmpty ? tracking.legs.first : null;
    final lastLeg = tracking.legs.isNotEmpty ? tracking.legs.last : null;
    final origin = firstLeg?.originName ?? '--';
    final destination = lastLeg?.destinationName ?? '--';
    final journeyDate = JourneyTrackingL10nMapper.formatDate(
      firstLeg?.scheduledDepartureAtUtc,
      localeCode,
    );
    final progressPercent = (tracking.locationSnapshot.progressRatio * 100)
        .round()
        .clamp(0, 100);
    final formattedPercent = JourneyTrackingL10nMapper.formatNumber(
      progressPercent,
      localeCode,
    );
    final nextStopText = _resolveNextStopLabel(tracking.locationSnapshot);

    return AppCard(
      key: const Key('journey_tracking_hero_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.xs.w,
            runSpacing: AppSpacing.xs.h,
            children: <Widget>[
              AppStatusBadge(
                label: tracking.isConnecting
                    ? l10n.connectingJourneyBadge
                    : l10n.directJourneyBadge,
                tone: tracking.isConnecting
                    ? AppBadgeTone.info
                    : AppBadgeTone.neutral,
              ),
              AppStatusBadge(
                label: JourneyTrackingL10nMapper.stageLabel(
                  l10n,
                  tracking.stage,
                ),
                tone: JourneyTrackingL10nMapper.stageTone(tracking.stage),
              ),
              if (tracking.isReadOnly)
                AppStatusBadge(
                  label: l10n.trackingReadOnlyBadge,
                  tone: AppBadgeTone.neutral,
                ),
              if (tracking.isConnecting && tracking.activeLegOrder != null)
                AppStatusBadge(
                  label: l10n.journeyLegLabel(tracking.activeLegOrder!),
                  tone: AppBadgeTone.info,
                ),
            ],
          ),
          AppSpacing.verticalMd,
          Text(
            '$origin → $destination',
            style: theme.textTheme.headlineSmall,
          ),
          AppSpacing.verticalXs,
          Wrap(
            spacing: AppSpacing.md.w,
            runSpacing: AppSpacing.xs.h,
            children: <Widget>[
              Text(
                journeyDate,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${l10n.ticketNumberLabel}: ${tracking.ticketNumber}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                '${l10n.bookingNumberLabel}: ${tracking.bookingNumber}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (firstLeg != null) ...<Widget>[
            AppSpacing.verticalXs,
            Text(
              '${l10n.operatorBusLabel}: ${firstLeg.operatorName} • ${firstLeg.busName} (${JourneyTrackingL10nMapper.resolveBusType(l10n, firstLeg.busType)})',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          AppSpacing.verticalMd,
          ClipRRect(
            borderRadius: BorderRadius.circular(8.r),
            child: LinearProgressIndicator(
              value: tracking.locationSnapshot.progressRatio.clamp(0.0, 1.0),
              minHeight: 8.h,
              backgroundColor: colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(
                tracking.isDelayed
                    ? AppColors.warning
                    : (tracking.isCompleted
                          ? AppColors.success
                          : colorScheme.primary),
              ),
            ),
          ),
          AppSpacing.verticalXs,
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  l10n.journeyProgressTitle,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                '$formattedPercent%',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.primary,
                ),
              ),
            ],
          ),
          AppSpacing.verticalMd,
          LayoutBuilder(
            builder: (context, constraints) {
              final currentStopTile = _StopHighlightTile(
                key: const Key('journey_tracking_current_location_tile'),
                icon: Icons.my_location_rounded,
                label: l10n.currentLocationLabel,
                title: tracking.locationSnapshot.currentStopName,
                subtitle: tracking.locationSnapshot.currentPointName,
              );
              final nextStopTile = _StopHighlightTile(
                key: const Key('journey_tracking_next_stop_tile'),
                icon: Icons.place_outlined,
                label: l10n.nextStopLabel,
                title: nextStopText,
                subtitle: tracking.locationSnapshot.nextStopPointName,
                isPrimary: true,
              );

              if (constraints.maxWidth < 320) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    currentStopTile,
                    AppSpacing.verticalSm,
                    nextStopTile,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: currentStopTile),
                  AppSpacing.horizontalSm,
                  Expanded(child: nextStopTile),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  String _resolveNextStopLabel(TrackingLocationSnapshot snapshot) {
    if (snapshot.nextStopName != null && snapshot.nextStopName!.isNotEmpty) {
      return snapshot.nextStopName!;
    }
    if (snapshot.nextStopKind == TrackingNextStopKind.none) {
      return JourneyTrackingL10nMapper.stageLabel(l10n, tracking.stage);
    }
    return '--';
  }
}

class _StopHighlightTile extends StatelessWidget {
  const _StopHighlightTile({
    super.key,
    required this.icon,
    required this.label,
    required this.title,
    this.subtitle,
    this.isPrimary = false,
  });

  final IconData icon;
  final String label;
  final String title;
  final String? subtitle;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: EdgeInsets.all(AppSpacing.sm.w),
      decoration: BoxDecoration(
        color: isPrimary
            ? colorScheme.primary.withValues(alpha: 0.08)
            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: isPrimary
              ? colorScheme.primary.withValues(alpha: 0.3)
              : colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                icon,
                size: 14.sp,
                color: isPrimary
                    ? colorScheme.primary
                    : colorScheme.onSurfaceVariant,
              ),
              AppSpacing.horizontalXs,
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.verticalXs,
          Text(
            title,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          if (subtitle != null &&
              subtitle!.isNotEmpty &&
              subtitle != title) ...<Widget>[
            Text(
              subtitle!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
