import 'package:flutter/material.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/features/tickets/domain/entities/booking_history_entities.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

class BookingHistoryFilterBar extends StatelessWidget {
  const BookingHistoryFilterBar({
    super.key,
    required this.selectedFilter,
    required this.l10n,
    required this.onFilterSelected,
  });

  final BookingHistoryFilter selectedFilter;
  final AppLocalizations l10n;
  final ValueChanged<BookingHistoryFilter> onFilterSelected;

  String _resolveLabel(BookingHistoryFilter filter) {
    return switch (filter) {
      BookingHistoryFilter.all => l10n.bookingHistoryFilterAll,
      BookingHistoryFilter.upcoming => l10n.myTicketsFilterUpcoming,
      BookingHistoryFilter.completed => l10n.myTicketsFilterCompleted,
      BookingHistoryFilter.cancelled => l10n.ticketStatusCancelled,
      BookingHistoryFilter.ticketFlex => l10n.bookingHistoryFilterTicketFlex,
    };
  }

  Key _resolveKey(BookingHistoryFilter filter) {
    return Key('booking_history_filter_${filter.name}');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      key: const Key('booking_history_filter_bar'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          for (var i = 0; i < BookingHistoryFilter.values.length; i++) ...<Widget>[
            if (i > 0) AppSpacing.horizontalSm,
            Builder(
              builder: (BuildContext context) {
                final filter = BookingHistoryFilter.values[i];
                final isSelected = filter == selectedFilter;
                final label = _resolveLabel(filter);

                return Semantics(
                  button: true,
                  selected: isSelected,
                  label: l10n.bookingHistoryFilterSemantic(label),
                  child: Material(
                    key: _resolveKey(filter),
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999.0),
                      side: isSelected
                          ? BorderSide.none
                          : BorderSide(color: colorScheme.outline),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onFilterSelected(filter),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40.0),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.sm,
                          ),
                          child: Center(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? colorScheme.onPrimary
                                    : colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
