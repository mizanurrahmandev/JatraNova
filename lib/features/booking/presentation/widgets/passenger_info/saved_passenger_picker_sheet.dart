import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Action returned from [SavedPassengerPickerSheet].
enum SavedPassengerPickerAction { selected, cleared, addNew }

class SavedPassengerPickerResult {
  const SavedPassengerPickerResult._({
    required this.action,
    this.savedPassengerId,
  });

  const SavedPassengerPickerResult.selected(String id)
    : this._(action: SavedPassengerPickerAction.selected, savedPassengerId: id);

  const SavedPassengerPickerResult.cleared()
    : this._(action: SavedPassengerPickerAction.cleared);

  const SavedPassengerPickerResult.addNew()
    : this._(action: SavedPassengerPickerAction.addNew);

  final SavedPassengerPickerAction action;
  final String? savedPassengerId;
}

/// Opens the modal bottom sheet for choosing one of the signed-in user's
/// owned [SavedPassengerEntity] profiles for slots 2..N.
Future<SavedPassengerPickerResult?> showSavedPassengerPickerSheet(
  BuildContext context, {
  required List<SavedPassengerEntity> availableSavedPassengers,
  required Set<String> assignedIdsInOtherSlots,
  String? currentSelectedId,
  required AppLocalizations l10n,
}) {
  return showModalBottomSheet<SavedPassengerPickerResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext sheetContext) {
      return SavedPassengerPickerSheet(
        availableSavedPassengers: availableSavedPassengers,
        assignedIdsInOtherSlots: assignedIdsInOtherSlots,
        currentSelectedId: currentSelectedId,
        l10n: l10n,
      );
    },
  );
}

class SavedPassengerPickerSheet extends StatelessWidget {
  const SavedPassengerPickerSheet({
    super.key,
    required this.availableSavedPassengers,
    required this.assignedIdsInOtherSlots,
    this.currentSelectedId,
    required this.l10n,
  });

  final List<SavedPassengerEntity> availableSavedPassengers;
  final Set<String> assignedIdsInOtherSlots;
  final String? currentSelectedId;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40.0,
                height: 4.0,
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(999.0),
                ),
              ),
            ),
            AppSpacing.verticalMd,
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l10n.selectSavedPassengerLabel,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('saved_passenger_picker_close_button'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            AppSpacing.verticalSm,
            if (availableSavedPassengers.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 56.0,
                      height: 56.0,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.people_outline_rounded,
                        size: 28.0,
                        color: colorScheme.primary,
                      ),
                    ),
                    AppSpacing.verticalMd,
                    Text(
                      l10n.savedPassengersEmptyTitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    AppSpacing.verticalXs,
                    Text(
                      l10n.savedPassengersEmptySubtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: availableSavedPassengers.length,
                  separatorBuilder: (_, _) => AppSpacing.verticalSm,
                  itemBuilder: (BuildContext itemContext, int index) {
                    final passenger = availableSavedPassengers[index];
                    final isCurrent = currentSelectedId == passenger.id;
                    final isUsedElsewhere =
                        !isCurrent &&
                        assignedIdsInOtherSlots.contains(passenger.id);
                    return _SavedPassengerOptionTile(
                      passenger: passenger,
                      isSelected: isCurrent,
                      isDisabled: isUsedElsewhere,
                      l10n: l10n,
                      onTap: isUsedElsewhere
                          ? null
                          : () => Navigator.of(context).pop(
                              SavedPassengerPickerResult.selected(passenger.id),
                            ),
                    );
                  },
                ),
              ),
            AppSpacing.verticalLg,
            if (currentSelectedId != null) ...<Widget>[
              AppSecondaryButton(
                key: const Key('saved_passenger_picker_clear_button'),
                label: l10n.clearSelectionLabel,
                leadingIcon: Icons.clear_rounded,
                onPressed: () => Navigator.of(
                  context,
                ).pop(const SavedPassengerPickerResult.cleared()),
              ),
              AppSpacing.verticalSm,
            ],
            AppPrimaryButton(
              key: const Key('saved_passenger_picker_add_new_button'),
              label: l10n.addPassengerTitle,
              leadingIcon: Icons.person_add_alt_1_outlined,
              onPressed: () => Navigator.of(
                context,
              ).pop(const SavedPassengerPickerResult.addNew()),
            ),
          ],
        ),
      ),
    );
  }
}

class _SavedPassengerOptionTile extends StatelessWidget {
  const _SavedPassengerOptionTile({
    required this.passenger,
    required this.isSelected,
    required this.isDisabled,
    required this.l10n,
    required this.onTap,
  });

  final SavedPassengerEntity passenger;
  final bool isSelected;
  final bool isDisabled;
  final AppLocalizations l10n;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasDistinctDisplayName =
        passenger.displayName.trim().isNotEmpty &&
        passenger.displayName.trim().toLowerCase() !=
            passenger.fullName.trim().toLowerCase();

    final borderColor = isSelected
        ? colorScheme.primary
        : colorScheme.outlineVariant;
    final bgColor = isSelected
        ? colorScheme.primaryContainer.withValues(alpha: 0.35)
        : (isDisabled
              ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.45)
              : colorScheme.surface);

    return Opacity(
      opacity: isDisabled ? 0.6 : 1.0,
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14.0),
          side: BorderSide(
            color: borderColor,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('saved_passenger_option_${passenger.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40.0,
                  height: 40.0,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: colorScheme.primary,
                    size: 20.0,
                  ),
                ),
                AppSpacing.horizontalMd,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        passenger.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      if (hasDistinctDisplayName) ...<Widget>[
                        const SizedBox(height: 2.0),
                        Text(
                          passenger.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 2.0),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: 4.0,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            passenger.mobile,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (passenger.relationshipLabel != null &&
                              passenger.relationshipLabel!.trim().isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.0,
                                vertical: 2.0,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(999.0),
                              ),
                              child: Text(
                                passenger.relationshipLabel!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSecondaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (isDisabled)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.0,
                                vertical: 2.0,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(999.0),
                              ),
                              child: Text(
                                l10n.savedPassengerInUseLabel,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                AppSpacing.horizontalSm,
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: isSelected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                  size: 22.0,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
