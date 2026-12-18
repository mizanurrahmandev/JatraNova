import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/widgets/profile_menu_card.dart';
import 'package:jatra_nova/core/widgets/profile_section_header.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Displays core point-to-point schedule, boarding/drop-off points, seat count
/// badge (no ratings), and fare for a single trip leg.
class TripScheduleCard extends StatelessWidget {
  const TripScheduleCard({
    super.key,
    required this.trip,
    required this.localeCode,
    this.legOrder,
  });

  final TripDetailsEntity trip;
  final String localeCode;
  final int? legOrder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final timeFmt = DateFormat.jm(localeCode);
    final dateFmt = DateFormat('EEE, d MMM y', localeCode);

    final busTypeLabel = BookingL10nMapper.resolveBusType(l10n, trip.busType);
    final isSleeper = trip.busType == 'ac_sleeper';
    final isNonAc = trip.busType == 'non_ac';
    final badgeColor = isSleeper
        ? AppColors.connectingAccent
        : (isNonAc
              ? AppColors.secondary
              : (isDark
                    ? AppColors.successSurfaceDark
                    : AppColors.successSurfaceLight));
    final badgeTextColor = isSleeper || isNonAc
        ? AppColors.white
        : (isDark ? AppColors.success : AppColors.lightTextPrimary);
    final badgeBorderColor = isSleeper || isNonAc ? null : AppColors.success;

    return ProfileMenuCard(
      padding: EdgeInsets.all(AppSpacing.lg.w),
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: AppSpacing.sm.w,
              runSpacing: AppSpacing.xs.h,
              children: <Widget>[
                if (legOrder != null)
                  _StatusPill(
                    label: l10n.legLabel(legOrder!),
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.white,
                  ),
                _StatusPill(
                  label: busTypeLabel,
                  backgroundColor: badgeColor,
                  foregroundColor: badgeTextColor,
                  borderColor: badgeBorderColor,
                ),
                _StatusPill(
                  label: l10n.seatsCountBadge(trip.availableSeats),
                  backgroundColor: isDark
                      ? AppColors.successSurfaceDark
                      : AppColors.homeIconBgTeal,
                  foregroundColor: isDark
                      ? AppColors.accent
                      : AppColors.primary,
                ),
              ],
            ),
            AppSpacing.verticalMd,
            Text(
              trip.busName,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurface,
              ),
            ),
            SizedBox(height: 2.h),
            Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    trip.operator.name,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (trip.operator.isVerified) ...<Widget>[
                  AppSpacing.horizontalXs,
                  Icon(
                    Icons.verified_rounded,
                    size: 16.sp,
                    color: AppColors.accent,
                  ),
                ],
              ],
            ),
            AppSpacing.verticalMd,
            Divider(color: colorScheme.outlineVariant, height: 1),
            AppSpacing.verticalMd,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: _StopTimeColumn(
                    cityName: trip.origin.cityName,
                    timeText: timeFmt.format(trip.departureAt),
                    dateText: dateFmt.format(trip.departureAt),
                    pointLabel: l10n.boardingPointLabel,
                    pointValue: trip.origin.terminalPoint,
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm.w,
                    vertical: AppSpacing.sm.h,
                  ),
                  child: Column(
                    children: <Widget>[
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 20.sp,
                        color: AppColors.secondary,
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        BookingL10nMapper.formatDuration(
                          l10n,
                          trip.duration,
                          localeCode,
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _StopTimeColumn(
                    cityName: trip.destination.cityName,
                    timeText: timeFmt.format(trip.arrivalAt),
                    dateText: dateFmt.format(trip.arrivalAt),
                    pointLabel: l10n.dropOffPointLabel,
                    pointValue: trip.destination.terminalPoint,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            AppSpacing.verticalMd,
            Divider(color: colorScheme.outlineVariant, height: 1),
            AppSpacing.verticalSm,
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.farePerSeatWithCapacity(trip.totalSeats),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                AppSpacing.horizontalSm,
                Text(
                  BookingL10nMapper.formatBdt(trip.fareMinor, localeCode),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _StopTimeColumn extends StatelessWidget {
  const _StopTimeColumn({
    required this.cityName,
    required this.timeText,
    required this.dateText,
    required this.pointLabel,
    required this.pointValue,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.textAlign = TextAlign.start,
  });

  final String cityName;
  final String timeText;
  final String dateText;
  final String pointLabel;
  final String pointValue;
  final CrossAxisAlignment crossAxisAlignment;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      children: <Widget>[
        Text(
          timeText,
          textAlign: textAlign,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: colorScheme.onSurface,
          ),
        ),
        Text(
          cityName,
          textAlign: textAlign,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface,
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          dateText,
          textAlign: textAlign,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        AppSpacing.verticalXs,
        Text(
          '$pointLabel: $pointValue',
          textAlign: textAlign,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Dataset-backed bus facilities section (never fabricates facilities).
class TripFacilitiesCard extends StatelessWidget {
  const TripFacilitiesCard({super.key, required this.facilities});

  final List<String> facilities;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ProfileMenuCard(
      padding: EdgeInsets.all(AppSpacing.lg.w),
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ProfileSectionHeader(
              title: l10n.facilitiesTitle,
              leadingIcon: Icons.weekend_outlined,
            ),
            AppSpacing.verticalSm,
            if (facilities.isEmpty)
              Text(
                l10n.noFacilitiesListed,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                spacing: AppSpacing.sm.w,
                runSpacing: AppSpacing.xs.h,
                children: <Widget>[
                  for (final item in facilities)
                    Chip(
                      label: Text(
                        BookingL10nMapper.resolveFacility(l10n, item),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// Operator cancellation & Ticket Exchange policy card driven strictly by
/// `bus_operators` SQLite metadata.
class TripPoliciesCard extends StatefulWidget {
  const TripPoliciesCard({
    super.key,
    required this.operatorEntity,
    required this.isConnecting,
    this.hideTicketFlexInfoBehindCheckbox = false,
  });

  final TripOperatorEntity operatorEntity;
  final bool isConnecting;
  final bool hideTicketFlexInfoBehindCheckbox;

  @override
  State<TripPoliciesCard> createState() => _TripPoliciesCardState();
}

class _TripPoliciesCardState extends State<TripPoliciesCard> {
  bool _showTicketFlexInfo = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final policy = widget.operatorEntity.cancellationPolicy;

    final String exchangeText;
    if (widget.isConnecting) {
      exchangeText = l10n.connectingNonExchangeableNotice;
    } else if (widget.operatorEntity.allowsExchange) {
      exchangeText = l10n.exchangeEligibleNotice(
        widget.operatorEntity.exchangeCutoffMinutes,
      );
    } else {
      exchangeText = l10n.exchangeNotSupportedNotice;
    }

    final showTicketFlexSection =
        !widget.hideTicketFlexInfoBehindCheckbox || _showTicketFlexInfo;

    return ProfileMenuCard(
      padding: EdgeInsets.all(AppSpacing.lg.w),
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ProfileSectionHeader(
              title: l10n.cancellationPolicyTitle,
              leadingIcon: Icons.policy_outlined,
            ),
            AppSpacing.verticalSm,
            _PolicyTierRow(
              windowText: l10n.cancellationTier24h,
              percentText: l10n.refundPercentageLabel(policy.gte24HoursPercent),
            ),
            AppSpacing.verticalXs,
            _PolicyTierRow(
              windowText: l10n.cancellationTier6h,
              percentText: l10n.refundPercentageLabel(policy.gte6HoursPercent),
            ),
            AppSpacing.verticalXs,
            _PolicyTierRow(
              windowText: l10n.cancellationTierUnder6h,
              percentText: l10n.refundPercentageLabel(policy.lt6HoursPercent),
            ),
            AppSpacing.verticalMd,
            Divider(color: colorScheme.outlineVariant, height: 1),
            if (widget.hideTicketFlexInfoBehindCheckbox) ...<Widget>[
              AppSpacing.verticalXs,
              CheckboxListTile(
                key: const Key('bus_details_ticket_flex_checkbox'),
                value: _showTicketFlexInfo,
                onChanged: (bool? value) {
                  setState(() {
                    _showTicketFlexInfo = value ?? false;
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
                visualDensity: VisualDensity.compact,
                activeColor: colorScheme.primary,
                checkColor: colorScheme.onPrimary,
                title: Text(
                  l10n.showTicketFlexInfoLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (showTicketFlexSection) ...<Widget>[
              AppSpacing.verticalSm,
              ProfileSectionHeader(
                title: l10n.ticketExchangePolicyTitle,
                leadingIcon: Icons.swap_horiz_rounded,
              ),
              AppSpacing.verticalXs,
              Text(
                exchangeText,
                key: const Key('bus_details_ticket_flex_info_text'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            AppSpacing.verticalSm,
            Text(
              l10n.demoScheduleDisclaimer,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PolicyTierRow extends StatelessWidget {
  const _PolicyTierRow({required this.windowText, required this.percentText});

  final String windowText;
  final String percentText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            windowText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurface,
            ),
          ),
        ),
        AppSpacing.horizontalSm,
        Text(
          percentText,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: colorScheme.primary,
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999.r),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foregroundColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
