import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_text_styles.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Quick Transit corridor search card reusing existing Search criteria
/// pickers (Location, Date, Passengers) and launching filtered Search Results.
class TransitQuickSearchCard extends StatelessWidget {
  const TransitQuickSearchCard({
    super.key,
    required this.criteria,
    required this.l10n,
    required this.localeCode,
    required this.isLoadingPreview,
    required this.onPickOrigin,
    required this.onPickDestination,
    required this.onSwapStops,
    required this.onPickDate,
    required this.onPickPassengers,
    required this.onSearchTransit,
  });

  final SearchCriteria criteria;
  final AppLocalizations l10n;
  final String localeCode;
  final bool isLoadingPreview;
  final VoidCallback onPickOrigin;
  final VoidCallback onPickDestination;
  final VoidCallback onSwapStops;
  final VoidCallback onPickDate;
  final VoidCallback onPickPassengers;
  final VoidCallback onSearchTransit;

  String _formatPassengerSummary() {
    final seatCount = criteria.passengers.seatCount;
    final infantCount = criteria.passengers.infants;
    if (infantCount == 0) {
      return seatCount == 1
          ? l10n.passengerSingular(seatCount)
          : l10n.passengerPlural(seatCount);
    }
    return l10n.seatsWithInfantsSummary(
      l10n.seatsRequiredSummary(seatCount),
      l10n.infantsCount(infantCount),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final dateText = DateFormat(
      'EEE, d MMM y',
      localeCode,
    ).format(criteria.journeyDate);

    return AppCard(
      key: const Key('transit_quick_search_card'),
      padding: EdgeInsets.all(AppSpacing.lg.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l10n.transitQuickSearchTitle,
            style: AppTextStyles.cardTitle(context),
          ),
          AppSpacing.verticalXs,
          Text(
            l10n.transitQuickSearchSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          AppSpacing.verticalMd,
          Stack(
            alignment: Alignment.centerRight,
            children: <Widget>[
              Column(
                children: <Widget>[
                  _PickerTile(
                    tileKey: const Key('transit_origin_field'),
                    icon: Icons.trip_origin_rounded,
                    iconColor: AppColors.secondary,
                    label: l10n.fromLabel,
                    value: criteria.originStop.name,
                    isDark: isDark,
                    onTap: onPickOrigin,
                  ),
                  AppSpacing.verticalSm,
                  _PickerTile(
                    tileKey: const Key('transit_destination_field'),
                    icon: Icons.location_on_outlined,
                    iconColor: AppColors.connectingAccent,
                    label: l10n.toLabel,
                    value: criteria.destinationStop.name,
                    isDark: isDark,
                    onTap: onPickDestination,
                  ),
                ],
              ),
              Positioned(
                right: 12.w,
                child: Material(
                  color: isDark
                      ? colorScheme.surfaceContainerHigh
                      : AppColors.white,
                  shape: CircleBorder(
                    side: BorderSide(color: colorScheme.outlineVariant),
                  ),
                  elevation: isDark ? 0 : 2,
                  child: IconButton(
                    key: const Key('transit_swap_locations_button'),
                    onPressed: onSwapStops,
                    icon: Icon(
                      Icons.swap_vert_rounded,
                      color: colorScheme.primary,
                      size: 20.sp,
                    ),
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.verticalSm,
          Row(
            children: <Widget>[
              Expanded(
                child: _PickerTile(
                  tileKey: const Key('transit_date_field'),
                  icon: Icons.calendar_today_outlined,
                  iconColor: colorScheme.primary,
                  label: l10n.dateLabel,
                  value: dateText,
                  isDark: isDark,
                  onTap: onPickDate,
                ),
              ),
              AppSpacing.horizontalSm,
              Expanded(
                child: _PickerTile(
                  tileKey: const Key('transit_passengers_field'),
                  icon: Icons.group_outlined,
                  iconColor: colorScheme.primary,
                  label: l10n.passengersLabel,
                  value: _formatPassengerSummary(),
                  isDark: isDark,
                  onTap: onPickPassengers,
                ),
              ),
            ],
          ),
          AppSpacing.verticalLg,
          AppPrimaryButton(
            key: const Key('transit_search_button'),
            label: l10n.transitFindBusesButton,
            leadingIcon: Icons.search_rounded,
            isLoading: isLoadingPreview,
            onPressed: onSearchTransit,
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.tileKey,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.isDark,
    required this.onTap,
  });

  final Key tileKey;
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tileBg = isDark
        ? AppColors.darkSurfaceSecondary
        : AppColors.lightSurfaceSecondary;

    return Material(
      key: tileKey,
      color: tileBg,
      borderRadius: BorderRadius.circular(12.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 18.sp, color: iconColor),
              AppSpacing.horizontalSm,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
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
