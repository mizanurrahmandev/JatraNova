import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Presentation-only three-item bottom navigation bar for Home, My Tickets,
/// and Profile.
///
/// Owned centrally by [MainShellPage]; the parent supplies both [selectedIndex]
/// and [onDestinationSelected].
class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  }) : assert(
         selectedIndex >= 0 && selectedIndex <= 2,
         'selectedIndex must be 0 (Home), 1 (My Tickets), or 2 (Profile).',
       );

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final selectedColor = isDark
        ? AppColors.darkTextPrimary
        : AppColors.secondary;
    final unselectedColor = colorScheme.onSurfaceVariant;
    final indicatorColor = isDark
        ? AppColors.darkNavSelectedPill
        : AppColors.lightNavSelectedPill;

    return NavigationBarTheme(
      data: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: indicatorColor,
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((
          Set<WidgetState> states,
        ) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? selectedColor : unselectedColor,
            fontSize: 12.sp,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
        ),
        child: NavigationBar(
          key: const Key('app_bottom_nav'),
          selectedIndex: selectedIndex,
          height: 64.h,
          backgroundColor: colorScheme.surface,
          elevation: 0,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: onDestinationSelected,
          destinations: <NavigationDestination>[
            NavigationDestination(
              icon: Icon(Icons.home_outlined, color: unselectedColor),
              selectedIcon: Icon(Icons.home_rounded, color: selectedColor),
              label: l10n.navHome,
            ),
            NavigationDestination(
              icon: Icon(
                Icons.confirmation_number_outlined,
                color: unselectedColor,
              ),
              selectedIcon: Icon(
                Icons.confirmation_number_rounded,
                color: selectedColor,
              ),
              label: l10n.navMyTickets,
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded, color: unselectedColor),
              selectedIcon: Icon(Icons.person_rounded, color: selectedColor),
              label: l10n.navProfile,
            ),
          ],
        ),
      ),
    );
  }
}
