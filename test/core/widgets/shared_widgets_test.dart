import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/confirmation_dialog.dart';
import 'package:jatra_nova/core/widgets/empty_view.dart';
import 'package:jatra_nova/core/widgets/error_view.dart';
import 'package:jatra_nova/core/widgets/loading_view.dart';
import 'package:jatra_nova/core/widgets/login_required_dialog.dart';
import 'package:jatra_nova/core/widgets/profile_menu_card.dart';
import 'package:jatra_nova/core/widgets/profile_section_header.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  Widget buildHarness({
    required Widget child,
    ThemeData? theme,
    Locale locale = const Locale('en'),
  }) {
    return ScreenUtilInit(
      designSize: const Size(
        AppConstants.designWidth,
        AppConstants.designHeight,
      ),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (_, _) => MaterialApp(
        theme: theme ?? AppTheme.light,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: child),
      ),
    );
  }

  void setViewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('Shared Core Widgets', () {
    testWidgets(
      'AppPrimaryButton and AppSecondaryButton handle enabled, disabled, and loading states',
      (WidgetTester tester) async {
        var primaryTaps = 0;
        var secondaryTaps = 0;

        await tester.pumpWidget(
          buildHarness(
            child: Column(
              children: <Widget>[
                AppPrimaryButton(
                  key: const Key('primary_enabled'),
                  label: 'Save',
                  leadingIcon: Icons.check,
                  onPressed: () => primaryTaps++,
                ),
                const AppPrimaryButton(
                  key: Key('primary_loading'),
                  label: 'Saving',
                  isLoading: true,
                  onPressed: null,
                ),
                const AppPrimaryButton(
                  key: Key('primary_disabled'),
                  label: 'Disabled',
                  onPressed: null,
                ),
                AppSecondaryButton(
                  key: const Key('secondary_enabled'),
                  label: 'Cancel',
                  trailingIcon: Icons.close,
                  onPressed: () => secondaryTaps++,
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const Key('primary_enabled')));
        await tester.tap(find.byKey(const Key('primary_loading')));
        await tester.tap(find.byKey(const Key('primary_disabled')));
        await tester.tap(find.byKey(const Key('secondary_enabled')));
        await tester.pump();

        expect(primaryTaps, 1);
        expect(secondaryTaps, 1);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      },
    );

    testWidgets(
      'ProfileSectionHeader, ProfileMenuCard, and ProfileMenuTile render optional elements and disabled state',
      (WidgetTester tester) async {
        var tapped = 0;
        var disabledTapped = 0;

        for (final size in const <Size>[Size(320, 640), Size(375, 812)]) {
          for (final theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
            setViewport(tester, size);
            await tester.pumpWidget(
              buildHarness(
                theme: theme,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const ProfileSectionHeader(
                        title: 'App Preferences',
                        subtitle: 'Customize your app experience',
                        leadingIcon: Icons.tune,
                      ),
                      ProfileMenuCard(
                        children: <Widget>[
                          ProfileMenuTile(
                            key: const Key('tile_active'),
                            leadingIcon: Icons.palette_outlined,
                            title: 'Theme',
                            subtitle: 'Appearance mode',
                            trailingValue: 'System',
                            onTap: () => tapped++,
                          ),
                          ProfileMenuTile(
                            key: const Key('tile_disabled'),
                            leadingIcon: Icons.lock_outline,
                            title: 'Saved Passengers',
                            badgeText: 'Login Required',
                            enabled: false,
                            showChevron: false,
                            onTap: () => disabledTapped++,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
        }

        await tester.tap(find.byKey(const Key('tile_active')));
        await tester.tap(find.byKey(const Key('tile_disabled')));
        await tester.pump();

        expect(tapped, 1);
        expect(disabledTapped, 0);
        expect(find.text('System'), findsOneWidget);
        expect(find.text('Login Required'), findsOneWidget);
      },
    );

    testWidgets('ConfirmationDialog handles confirm and cancel callbacks', (
      WidgetTester tester,
    ) async {
      bool? lastResult;

      await tester.pumpWidget(
        buildHarness(
          child: Builder(
            builder: (BuildContext context) => ElevatedButton(
              onPressed: () async {
                lastResult = await ConfirmationDialog.show(
                  context,
                  title: 'Are you sure?',
                  description: 'You will need to log in again.',
                  confirmLabel: 'Logout',
                  cancelLabel: 'Cancel',
                  isDestructive: true,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('confirmation_dialog_title')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('confirmation_dialog_cancel_button')),
      );
      await tester.pumpAndSettle();
      expect(lastResult, isFalse);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('confirmation_dialog_confirm_button')),
      );
      await tester.pumpAndSettle();
      expect(lastResult, isTrue);
    });

    testWidgets(
      'LoginRequiredDialog navigates to Login and Register routes in Light and Dark themes',
      (WidgetTester tester) async {
        for (final size in const <Size>[Size(320, 640), Size(375, 812)]) {
          for (final theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
            setViewport(tester, size);
            final router = GoRouter(
              initialLocation: '/host',
              routes: <RouteBase>[
                GoRoute(
                  path: '/host',
                  builder: (BuildContext context, _) => Scaffold(
                    body: Center(
                      child: ElevatedButton(
                        onPressed: () => LoginRequiredDialog.show(context),
                        child: const Text('Prompt'),
                      ),
                    ),
                  ),
                ),
                GoRoute(
                  path: RoutePath.login,
                  builder: (_, _) => const Scaffold(body: Text('Login Target')),
                ),
                GoRoute(
                  path: RoutePath.register,
                  builder: (_, _) =>
                      const Scaffold(body: Text('Register Target')),
                ),
              ],
            );
            addTearDown(router.dispose);

            await tester.pumpWidget(
              ScreenUtilInit(
                designSize: const Size(
                  AppConstants.designWidth,
                  AppConstants.designHeight,
                ),
                builder: (_, _) => MaterialApp.router(
                  theme: theme,
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  routerConfig: router,
                ),
              ),
            );
            await tester.pumpAndSettle();

            await tester.tap(find.text('Prompt'));
            await tester.pumpAndSettle();
            expect(
              find.byKey(const Key('login_required_dialog_title')),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);

            await tester.tap(
              find.byKey(const Key('login_required_dialog_login_button')),
            );
            await tester.pumpAndSettle();
            expect(find.text('Login Target'), findsOneWidget);

            router.pop();
            await tester.pumpAndSettle();

            await tester.tap(find.text('Prompt'));
            await tester.pumpAndSettle();
            await tester.tap(
              find.byKey(const Key('login_required_dialog_register_button')),
            );
            await tester.pumpAndSettle();
            expect(find.text('Register Target'), findsOneWidget);
          }
        }
      },
    );

    testWidgets(
      'LoadingView, EmptyView, and ErrorView render localized states cleanly',
      (WidgetTester tester) async {
        var retried = false;

        await tester.pumpWidget(
          buildHarness(
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  const LoadingView(),
                  const EmptyView(subtitle: 'No saved items'),
                  ErrorView(
                    failureType: FailureType.conflict,
                    onRetry: () => retried = true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Loading...'), findsOneWidget);
        expect(find.text('Nothing here yet'), findsOneWidget);
        expect(find.text('No saved items'), findsOneWidget);
        expect(
          find.text(
            'This action conflicts with existing data. Please refresh and try again.',
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text('Retry'));
        await tester.tap(find.text('Retry'));
        await tester.pump();
        expect(retried, isTrue);
      },
    );
  });
}
