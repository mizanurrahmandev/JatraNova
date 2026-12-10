import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/widgets/app_bottom_nav_bar.dart';
import 'package:jatra_nova/core/widgets/main_shell_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  void setViewport(
    WidgetTester tester, {
    Size size = const Size(375, 812),
    double dpr = 1.0,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> pumpShellWidget(
    WidgetTester tester, {
    required Widget child,
    String languageCode = 'en',
    ThemeMode themeMode = ThemeMode.light,
    Size size = const Size(375, 812),
  }) async {
    setViewport(tester, size: size);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(
          AppConstants.designWidth,
          AppConstants.designHeight,
        ),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, _) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          locale: Locale(languageCode),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('AppBottomNavBar', () {
    testWidgets(
      'renders 3 destinations without Search using canonical Key(app_bottom_nav)',
      (WidgetTester tester) async {
        await pumpShellWidget(
          tester,
          child: Scaffold(
            body: const SizedBox.expand(),
            bottomNavigationBar: AppBottomNavBar(
              selectedIndex: 0,
              onDestinationSelected: (_) {},
            ),
          ),
        );

        final navBarFinder = find.byKey(const Key('app_bottom_nav'));
        expect(navBarFinder, findsOneWidget);
        expect(find.byType(AppBottomNavBar), findsOneWidget);
        final navBar = tester.widget<NavigationBar>(navBarFinder);
        expect(navBar.selectedIndex, 0);
        expect(navBar.destinations.length, 3);
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('My Tickets'), findsOneWidget);
        expect(find.text('Profile'), findsOneWidget);
        expect(find.text('Search'), findsNothing);
      },
    );

    testWidgets(
      'reflects parent selectedIndex and forwards tapped indices to callback',
      (WidgetTester tester) async {
        final tappedIndices = <int>[];
        var currentIndex = 1;

        await pumpShellWidget(
          tester,
          child: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return Scaffold(
                body: Center(child: Text('Tab $currentIndex')),
                bottomNavigationBar: AppBottomNavBar(
                  selectedIndex: currentIndex,
                  onDestinationSelected: (int index) {
                    tappedIndices.add(index);
                    setState(() => currentIndex = index);
                  },
                ),
              );
            },
          ),
        );

        expect(
          tester
              .widget<NavigationBar>(find.byKey(const Key('app_bottom_nav')))
              .selectedIndex,
          1,
        );

        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationBar>(find.byKey(const Key('app_bottom_nav')))
              .selectedIndex,
          2,
        );

        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationBar>(find.byKey(const Key('app_bottom_nav')))
              .selectedIndex,
          0,
        );

        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();

        expect(tappedIndices, <int>[2, 0, 0]);
      },
    );

    testWidgets(
      'renders Bangla & English labels cleanly in Light and Dark themes on 320x640 and 375x812',
      (WidgetTester tester) async {
        for (final size in const <Size>[Size(320, 640), Size(375, 812)]) {
          for (final themeMode in const <ThemeMode>[
            ThemeMode.light,
            ThemeMode.dark,
          ]) {
            for (final lang in const <String>['en', 'bn']) {
              await pumpShellWidget(
                tester,
                languageCode: lang,
                themeMode: themeMode,
                size: size,
                child: MainShellPage.preview(
                  body: const Center(child: Text('Body')),
                  selectedIndex: 2,
                  onDestinationSelected: (_) {},
                ),
              );

              final profileLabel = lang == 'bn' ? 'প্রোফাইল' : 'Profile';
              final ticketsLabel = lang == 'bn' ? 'আমার টিকিট' : 'My Tickets';
              final homeLabel = lang == 'bn' ? 'হোম' : 'Home';

              final navFinder = find.byKey(const Key('app_bottom_nav'));
              expect(navFinder, findsOneWidget);
              expect(
                find.descendant(of: navFinder, matching: find.text(homeLabel)),
                findsOneWidget,
              );
              expect(
                find.descendant(
                  of: navFinder,
                  matching: find.text(ticketsLabel),
                ),
                findsOneWidget,
              );
              expect(
                find.descendant(
                  of: navFinder,
                  matching: find.text(profileLabel),
                ),
                findsOneWidget,
              );
              expect(tester.takeException(), isNull);
            }
          }
        }
      },
    );
  });

  group('MainShellPage', () {
    testWidgets(
      'owns a single Scaffold with active body and centralized AppBottomNavBar',
      (WidgetTester tester) async {
        var selectedIndex = 0;
        final tappedIndices = <int>[];

        await pumpShellWidget(
          tester,
          child: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return MainShellPage.preview(
                body: Center(child: Text('Branch $selectedIndex')),
                selectedIndex: selectedIndex,
                onDestinationSelected: (int index) {
                  tappedIndices.add(index);
                  setState(() => selectedIndex = index);
                },
              );
            },
          ),
        );

        expect(find.byType(MainShellPage), findsOneWidget);
        expect(find.byType(AppBottomNavBar), findsOneWidget);
        expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        expect(find.text('Branch 0'), findsOneWidget);

        await tester.tap(find.text('My Tickets'));
        await tester.pumpAndSettle();
        expect(find.text('Branch 1'), findsOneWidget);

        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('Branch 2'), findsOneWidget);

        expect(tappedIndices, <int>[1, 2]);
      },
    );
  });
}
