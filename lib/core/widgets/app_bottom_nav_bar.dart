import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

/// Shared three-item bottom navigation bar for Home, My Tickets, and Profile.
///
/// Uses root-level [GoRouter.go] navigation so repeated tab switches do not
/// accumulate duplicate routes on the navigation stack.
class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.selectedIndex,
    this.navBarKey = const Key('app_bottom_nav'),
    this.onDestinationSelected,
  }) : assert(
         selectedIndex >= 0 && selectedIndex <= 2,
         'selectedIndex must be 0 (Home), 1 (My Tickets), or 2 (Profile).',
       );

  final int selectedIndex;
  final Key navBarKey;
  final ValueChanged<int>? onDestinationSelected;

  void _handleDestinationSelected(BuildContext context, int index) {
    if (onDestinationSelected != null) {
      onDestinationSelected!(index);
      return;
    }
    if (index == selectedIndex) {
      return;
    }

    final isAuthenticated = context.read<SessionBloc>().state.isAuthenticated;
    switch (index) {
      case 0:
        context.go(isAuthenticated ? RoutePath.home : RoutePath.guestHome);
      case 1:
        context.go(RoutePath.myTickets);
      case 2:
        context.go(RoutePath.profile);
    }
  }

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
          key: navBarKey,
          selectedIndex: selectedIndex,
          height: 64.h,
          backgroundColor: colorScheme.surface,
          elevation: 0,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (int index) =>
              _handleDestinationSelected(context, index),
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
