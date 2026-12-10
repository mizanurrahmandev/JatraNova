import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_primary_button.dart';
import 'package:jatra_nova/core/widgets/app_secondary_button.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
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

    testWidgets(
      'AppCard renders solid surface, 1px outline border, zero elevation, and optional tap in Light and Dark themes',
      (WidgetTester tester) async {
        for (final entry in <(ThemeData, Color, Color)>[
          (AppTheme.light, AppColors.lightSurface, AppColors.lightCardBorder),
          (AppTheme.dark, AppColors.darkSurface, AppColors.darkCardBorder),
        ]) {
          final (theme, expectedSurface, expectedBorder) = entry;
          var taps = 0;

          await tester.pumpWidget(
            buildHarness(
              theme: theme,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const AppCard(
                    key: Key('static_app_card'),
                    child: Text('Static Card'),
                  ),
                  AppCard(
                    key: const Key('interactive_app_card'),
                    onTap: () => taps++,
                    child: const Text('Interactive Card'),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          final staticMaterial = tester.widget<Material>(
            find
                .descendant(
                  of: find.byKey(const Key('static_app_card')),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(staticMaterial.color, expectedSurface);
          expect(staticMaterial.elevation, 0);
          expect(staticMaterial.shadowColor, Colors.transparent);
          expect(staticMaterial.surfaceTintColor, Colors.transparent);
          final shape = staticMaterial.shape! as RoundedRectangleBorder;
          expect(shape.side.color, expectedBorder);
          expect(shape.side.width, 1);

          expect(
            find.descendant(
              of: find.byKey(const Key('static_app_card')),
              matching: find.byType(InkWell),
            ),
            findsNothing,
          );

          await tester.tap(find.byKey(const Key('interactive_app_card')));
          await tester.pump();
          expect(taps, 1);
        }
      },
    );

    testWidgets(
      'ProfileSectionHeader uses circular icon container and ProfileMenuCard uses flat AppCard without shadow',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          buildHarness(
            theme: AppTheme.light,
            child: const ProfileMenuCard(
              header: ProfileSectionHeader(
                title: 'Section',
                leadingIcon: Icons.settings,
              ),
              children: <Widget>[
                ProfileMenuTile(
                  leadingIcon: Icons.language,
                  title: 'Language',
                  badgeText: 'Coming Soon',
                  badgeColor: AppColors.lightTextMuted,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppCard), findsOneWidget);
        expect(find.byType(AppStatusBadge), findsOneWidget);

        final headerContainer = tester.widget<Container>(
          find
              .ancestor(
                of: find.byIcon(Icons.settings),
                matching: find.byType(Container),
              )
              .first,
        );
        final headerDecoration = headerContainer.decoration! as BoxDecoration;
        expect(headerDecoration.shape, BoxShape.circle);
      },
    );

    testWidgets(
      'AppStatusBadge renders high-contrast opaque semantic pills in Light and Dark themes',
      (WidgetTester tester) async {
        for (final theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
          await tester.pumpWidget(
            buildHarness(
              theme: theme,
              child: const Wrap(
                children: <Widget>[
                  AppStatusBadge(label: 'Info', tone: AppBadgeTone.info),
                  AppStatusBadge(label: 'Neutral', tone: AppBadgeTone.neutral),
                  AppStatusBadge(label: 'Success', tone: AppBadgeTone.success),
                  AppStatusBadge(label: 'Warning', tone: AppBadgeTone.warning),
                  AppStatusBadge(label: 'Error', tone: AppBadgeTone.error),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          for (final textWidget in tester.widgetList<Text>(find.byType(Text))) {
            final bgContainer = tester.widget<Container>(
              find
                  .ancestor(
                    of: find.byWidget(textWidget),
                    matching: find.byType(Container),
                  )
                  .first,
            );
            final decoration = bgContainer.decoration! as BoxDecoration;
            expect(decoration.color!.a, 1.0);
          }
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'AppPrimaryButton and AppSecondaryButton align with AppTheme in Light and Dark themes',
      (WidgetTester tester) async {
        for (final theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
          await tester.pumpWidget(
            buildHarness(
              theme: theme,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AppPrimaryButton(
                    key: const Key('themed_primary_btn'),
                    label: 'Primary',
                    onPressed: () {},
                  ),
                  const AppPrimaryButton(
                    key: Key('themed_destructive_btn'),
                    label: 'Delete',
                    isDestructive: true,
                    onPressed: null,
                  ),
                  AppSecondaryButton(
                    key: const Key('themed_secondary_btn'),
                    label: 'Secondary',
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          final primaryWidget = tester.widget<ElevatedButton>(
            find.descendant(
              of: find.byKey(const Key('themed_primary_btn')),
              matching: find.byType(ElevatedButton),
            ),
          );
          expect(primaryWidget.style?.elevation?.resolve(<WidgetState>{}), 0);
          expect(
            primaryWidget.style?.shadowColor?.resolve(<WidgetState>{}),
            Colors.transparent,
          );
          expect(find.byType(OutlinedButton), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
