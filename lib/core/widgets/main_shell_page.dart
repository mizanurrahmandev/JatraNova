import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/utils/app_exit_handler.dart';
import 'package:jatra_nova/core/widgets/app_bottom_nav_bar.dart';

/// Centralized shell scaffold owning the 3-tab [AppBottomNavBar] and Android
/// system back handling for Home, My Tickets, and Profile.
///
/// Bound to `StatefulShellRoute.indexedStack` in `AppRoute`, where
/// [navigationShell] provides both the active branch content and branch index.
class MainShellPage extends StatelessWidget {
  const MainShellPage({
    super.key,
    required StatefulNavigationShell this.navigationShell,
  }) : _previewBody = null,
       _previewSelectedIndex = null,
       _previewOnDestinationSelected = null;

  /// Preview/testing constructor for isolated shell layout verification.
  @visibleForTesting
  const MainShellPage.preview({
    super.key,
    required Widget body,
    required int selectedIndex,
    required ValueChanged<int> onDestinationSelected,
  }) : assert(
         selectedIndex >= 0 && selectedIndex <= 2,
         'selectedIndex must be 0 (Home), 1 (My Tickets), or 2 (Profile).',
       ),
       navigationShell = null,
       _previewBody = body,
       _previewSelectedIndex = selectedIndex,
       _previewOnDestinationSelected = onDestinationSelected;

  final StatefulNavigationShell? navigationShell;
  final Widget? _previewBody;
  final int? _previewSelectedIndex;
  final ValueChanged<int>? _previewOnDestinationSelected;

  void _handleDestinationSelected(int index) {
    final shell = navigationShell;
    if (shell != null) {
      shell.goBranch(index, initialLocation: index == shell.currentIndex);
      return;
    }
    _previewOnDestinationSelected?.call(index);
  }

  void _handleSystemBack() {
    if (getIt.isRegistered<IAppExitHandler>()) {
      getIt<IAppExitHandler>().exitApp();
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final shell = navigationShell;
    final selectedIndex = shell?.currentIndex ?? _previewSelectedIndex ?? 0;
    final body = shell ?? _previewBody ?? const SizedBox.shrink();
    final rootCanPop =
        Navigator.maybeOf(context, rootNavigator: true)?.canPop() ?? false;

    return PopScope(
      canPop: rootCanPop,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          return;
        }
        final branchNavigator =
            shell?.shellRouteContext.navigatorKey.currentState;
        if (branchNavigator != null && branchNavigator.canPop()) {
          branchNavigator.maybePop();
          return;
        }
        if (shell != null && shell.currentIndex != 0) {
          shell.goBranch(0);
          return;
        }
        _handleSystemBack();
      },
      child: Scaffold(
        body: body,
        bottomNavigationBar: AppBottomNavBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: _handleDestinationSelected,
        ),
      ),
    );
  }
}
