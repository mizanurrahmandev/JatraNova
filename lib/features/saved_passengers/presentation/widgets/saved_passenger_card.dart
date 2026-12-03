import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/widgets/saved_passenger_l10n_mapper.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Card displaying a single Saved Friend/Family passenger profile with Edit
/// and Delete actions.
class SavedPassengerCard extends StatelessWidget {
  const SavedPassengerCard({
    super.key,
    required this.passenger,
    required this.onEdit,
    required this.onDelete,
    this.isBusy = false,
  });

  final SavedPassengerEntity passenger;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool isBusy;

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return '?';
    }
    if (parts.length == 1) {
      return parts.first.characters.take(2).toString().toUpperCase();
    }
    return '${parts.first.characters.first}${parts.last.characters.first}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final relationshipText = SavedPassengerL10nMapper.resolveRelationshipLabel(
      l10n,
      passenger.relationshipLabel,
    );
    final showFullNameSubtitle =
        passenger.displayName.trim().toLowerCase() !=
        passenger.fullName.trim().toLowerCase();
    final email = passenger.email?.trim();
    final hasEmail = email != null && email.isNotEmpty;

    return Container(
      key: Key('saved_passenger_card_${passenger.id}'),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: colorScheme.outlineVariant),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: AppColors.profileCardShadow,
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg.w),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 46.w,
              height: 46.w,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                _initials(passenger.displayName),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.primary,
                ),
              ),
            ),
            AppSpacing.horizontalMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: AppSpacing.sm.w,
                    runSpacing: AppSpacing.xs.h,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        passenger.displayName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      if (relationshipText != null)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm.w,
                            vertical: 2.h,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(999.r),
                          ),
                          child: Text(
                            relationshipText,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (showFullNameSubtitle) ...<Widget>[
                    SizedBox(height: 2.h),
                    Text(
                      passenger.fullName,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  AppSpacing.verticalXs,
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.phone_outlined,
                        size: 15.sp,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      AppSpacing.horizontalXs,
                      Expanded(
                        child: Text(
                          passenger.mobile,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurface,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (hasEmail) ...<Widget>[
                    SizedBox(height: 2.h),
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.email_outlined,
                          size: 15.sp,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        AppSpacing.horizontalXs,
                        Expanded(
                          child: Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconButton(
                  key: Key('saved_passenger_edit_${passenger.id}'),
                  tooltip: l10n.editActionLabel,
                  onPressed: isBusy ? null : onEdit,
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 20.sp,
                    color: colorScheme.primary,
                  ),
                ),
                IconButton(
                  key: Key('saved_passenger_delete_${passenger.id}'),
                  tooltip: l10n.deleteActionLabel,
                  onPressed: isBusy ? null : onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20.sp,
                    color: colorScheme.error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
