import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/main_shell_page.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/services/i_bus_layout_catalog.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/forgot_password_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/login_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/register_page.dart';
import 'package:jatra_nova/features/authentication/presentation/pages/welcome_page.dart';
import 'package:jatra_nova/features/booking/domain/entities/booking_route_args.dart';
import 'package:jatra_nova/features/booking/presentation/pages/connection_details_page.dart';
import 'package:jatra_nova/features/booking/presentation/pages/seat_selection_page.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/home/presentation/pages/home_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/language_selection_page.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_1.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_2.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/onboarding_page_3.dart';
import 'package:jatra_nova/features/onboarding/presentation/pages/splash_page.dart';
import 'package:jatra_nova/features/search/domain/entities/passenger_breakdown.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_filter_options.dart';
import 'package:jatra_nova/features/search/presentation/bloc/search_bloc.dart';
import 'package:jatra_nova/features/search/presentation/pages/filter_sort_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/passengers_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/search_results_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/select_date_page.dart';
import 'package:jatra_nova/features/search/presentation/pages/select_location_page.dart';
import 'package:jatra_nova/features/settings/presentation/pages/edit_profile_page.dart';
import 'package:jatra_nova/features/tickets/presentation/pages/my_tickets_page.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ViewportSpec {
  const _ViewportSpec(this.name, this.size);

  final String name;
  final Size size;
}

const List<_ViewportSpec> _portraitViewports = <_ViewportSpec>[
  _ViewportSpec('Small Phone (320x640)', Size(320, 640)),
  _ViewportSpec('Compact Phone (360x740)', Size(360, 740)),
  _ViewportSpec('Standard Phone (375x812)', Size(375, 812)),
  _ViewportSpec('Large Phone (393x873)', Size(393, 873)),
  _ViewportSpec('Large Display Phone (430x932)', Size(430, 932)),
];

const List<_ViewportSpec> _landscapeViewports = <_ViewportSpec>[
  _ViewportSpec('Compact Landscape (640x360)', Size(640, 360)),
  _ViewportSpec('Standard Landscape (812x375)', Size(812, 375)),
];

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  setUp(() async {
    await getIt.reset();
    await AppDatabase.configureForTesting(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await configureInjection();
    getIt<LocaleBloc>().add(const LocaleInitialized());
    getIt<ThemeBloc>().add(const ThemeInitialized());
    getIt<SessionBloc>().add(const SessionRestored());
  });

  tearDown(() async {
    await getIt.reset();
    await AppDatabase.resetConfiguration();
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    required Widget child,
    required Size size,
    Locale locale = const Locale('en'),
    ThemeMode themeMode = ThemeMode.light,
    bool withKeyboard = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    if (withKeyboard) {
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
    } else {
      tester.view.resetViewInsets();
    }

    final router = GoRouter(
      initialLocation: '/test',
      routes: <RouteBase>[
        GoRoute(path: '/test', builder: (_, _) => child),
        GoRoute(
          path: RoutePath.onboarding,
          builder: (_, _) => const SizedBox(),
        ),
        GoRoute(path: RoutePath.guestHome, builder: (_, _) => const SizedBox()),
        GoRoute(path: RoutePath.home, builder: (_, _) => const SizedBox()),
        GoRoute(
          path: RoutePath.languageSelection,
          builder: (_, _) => const SizedBox(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<LocaleBloc>.value(value: getIt<LocaleBloc>()),
          BlocProvider<ThemeBloc>.value(value: getIt<ThemeBloc>()),
          BlocProvider<SessionBloc>.value(value: getIt<SessionBloc>()),
          BlocProvider<SearchBloc>.value(value: getIt<SearchBloc>()),
        ],
        child: ScreenUtilInit(
          designSize: const Size(
            AppConstants.designWidth,
            AppConstants.designHeight,
          ),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (_, _) => MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    if (child is SplashPage) {
      await tester.pump(const Duration(milliseconds: 1600));
    }
    await tester.pump();
  }

  final screens = <String, Widget Function()>{
    'SplashPage': () => const SplashPage(),
    'OnboardingPage1': () => const OnboardingPage1(),
    'OnboardingPage2': () => const OnboardingPage2(),
    'OnboardingPage3': () => const OnboardingPage3(),
    'LanguageSelectionPage': () => const LanguageSelectionPage(),
    'WelcomePage': () => const WelcomePage(),
    'LoginPage': () => const LoginPage(),
    'RegisterPage': () => const RegisterPage(),
    'ForgotPasswordPage': () => const ForgotPasswordPage(),
    'HomePage': () => const HomePage(),
  };

  for (final viewport in _portraitViewports) {
    testWidgets(
      '${viewport.name} renders all 10 screens in English and Bangla without overflow',
      (WidgetTester tester) async {
        for (final locale in const <Locale>[Locale('en'), Locale('bn')]) {
          for (final entry in screens.entries) {
            await pumpScreen(
              tester,
              child: entry.value(),
              size: viewport.size,
              locale: locale,
            );
            final exception = tester.takeException();
            expect(
              exception,
              isNull,
              reason:
                  '${entry.key} threw exception on ${viewport.name} (${locale.languageCode}): $exception',
            );
          }
        }
      },
    );
  }

  for (final viewport in _landscapeViewports) {
    testWidgets('${viewport.name} renders all 10 screens without overflow', (
      WidgetTester tester,
    ) async {
      for (final entry in screens.entries) {
        await pumpScreen(tester, child: entry.value(), size: viewport.size);
        final exception = tester.takeException();
        expect(
          exception,
          isNull,
          reason:
              '${entry.key} threw exception on ${viewport.name}: $exception',
        );
      }
    });
  }

  testWidgets(
    'LoginPage, RegisterPage, and ForgotPasswordPage handle open keyboard on Small Phone (320x640) without overflow',
    (WidgetTester tester) async {
      for (final entry in <String, Widget Function()>{
        'LoginPage': () => const LoginPage(),
        'RegisterPage': () => const RegisterPage(),
        'ForgotPasswordPage': () => const ForgotPasswordPage(),
      }.entries) {
        await pumpScreen(
          tester,
          child: entry.value(),
          size: const Size(320, 640),
          withKeyboard: true,
        );
        final exception = tester.takeException();
        expect(
          exception,
          isNull,
          reason:
              '${entry.key} threw exception with keyboard open on 320x640: $exception',
        );
      }
    },
  );

  testWidgets(
    'MainShellPage with Authenticated HomePage renders centralized Bottom Navigation without overflow on Small Phone (320x640) in English and Bangla',
    (WidgetTester tester) async {
      getIt<SessionBloc>().add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      for (final locale in const <Locale>[Locale('en'), Locale('bn')]) {
        await pumpScreen(
          tester,
          child: MainShellPage.preview(
            body: const HomePage(),
            selectedIndex: 0,
            onDestinationSelected: (_) {},
          ),
          size: const Size(320, 640),
          locale: locale,
        );
        expect(find.byKey(const Key('app_bottom_nav')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );

  group('Secondary & Booking Responsive Coverage', () {
    const secondaryPortraitViewports = <_ViewportSpec>[
      _ViewportSpec('Small Phone (320x640)', Size(320, 640)),
      _ViewportSpec('Standard Phone (375x812)', Size(375, 812)),
      _ViewportSpec('Large Display Phone (430x932)', Size(430, 932)),
    ];

    SearchCriteria sampleCriteria({bool isConnecting = false}) {
      return SearchCriteria(
        originStop: const StopEntity(
          id: 'stop_dac',
          cityCode: 'DAC',
          name: 'Dhaka',
          nameEn: 'Dhaka',
          nameBn: 'ঢাকা',
          isPopular: true,
          isTransferHub: false,
        ),
        destinationStop: StopEntity(
          id: isConnecting ? 'stop_bgr' : 'stop_cgp',
          cityCode: isConnecting ? 'BGR' : 'CGP',
          name: isConnecting ? 'Bogura' : 'Chattogram',
          nameEn: isConnecting ? 'Bogura' : 'Chattogram',
          nameBn: isConnecting ? 'বগুড়া' : 'চট্টগ্রাম',
          isPopular: true,
          isTransferHub: false,
        ),
        journeyDate: DateTime.now().add(const Duration(days: 1)),
        passengers: const PassengerBreakdown(adults: 2, infants: 1),
      );
    }

    Map<String, Widget Function()> buildSecondaryScreens() {
      final directCriteria = sampleCriteria();
      final connectingCriteria = sampleCriteria(isConnecting: true);
      return <String, Widget Function()>{
        'MyTicketsPage': () => const MyTicketsPage(),
        'SearchResultsPage': () => SearchResultsPage(criteria: directCriteria),
        'FilterSortPage': () => const FilterSortPage(
          args: SearchFilterArgs(options: SearchFilterOptions()),
        ),
        'SelectLocationPage': () => const SelectLocationPage(
          args: SelectLocationArgs(field: SelectLocationField.from),
        ),
        'PassengersPage': () => const PassengersPage(
          initialBreakdown: PassengerBreakdown(
            adults: 2,
            children: 1,
            infants: 1,
          ),
        ),
        'SelectDatePage': () => SelectDatePage(
          initialDate: DateTime.now().add(const Duration(days: 1)),
        ),
        'EditProfilePage': () => const EditProfilePage(),
        'ConnectionDetailsPage': () => ConnectionDetailsPage(
          args: ConnectionDetailsArgs(
            leg1TripId: 'trip_dac_rnp_d0',
            leg2TripId: 'trip_rnp_bgr_d0',
            criteria: connectingCriteria,
          ),
        ),
        'SeatSelectionPage': () => const SeatSelectionPage(
          args: SeatSelectionArgs(
            isConnecting: false,
            leg1TripId: 'trip_dac_zyl_d0',
            requiredSeatCount: 2,
            infantCount: 1,
          ),
        ),
      };
    }

    Future<void> prepareSessionAndLocale(
      WidgetTester tester,
      Locale locale,
    ) async {
      getIt<LocaleBloc>().add(LocaleChanged(locale.languageCode));
      getIt<SessionBloc>().add(
        const SessionStarted(userId: 'user_rahim', rememberMe: false),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
    }

    for (final viewport in secondaryPortraitViewports) {
      testWidgets(
        '${viewport.name} renders all 9 secondary & booking screens in EN and BN without overflow',
        (WidgetTester tester) async {
          final screens = buildSecondaryScreens();
          for (final locale in const <Locale>[Locale('en'), Locale('bn')]) {
            await prepareSessionAndLocale(tester, locale);
            for (final entry in screens.entries) {
              if (entry.key == 'MyTicketsPage') {
                getIt<SessionBloc>().add(const SessionCleared());
                await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 40)),
                );
              } else {
                getIt<SessionBloc>().add(
                  const SessionStarted(userId: 'user_rahim', rememberMe: false),
                );
                await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 40)),
                );
              }
              await pumpScreen(
                tester,
                child: entry.value(),
                size: viewport.size,
                locale: locale,
              );
              await tester.pump(const Duration(milliseconds: 120));
              final exception = tester.takeException();
              expect(
                exception,
                isNull,
                reason:
                    '${entry.key} threw exception on ${viewport.name} (${locale.languageCode}): $exception',
              );
            }
          }
        },
      );
    }

    for (final viewport in _landscapeViewports) {
      testWidgets(
        '${viewport.name} renders all 9 secondary & booking screens without overflow',
        (WidgetTester tester) async {
          final screens = buildSecondaryScreens();
          for (final entry in screens.entries) {
            if (entry.key == 'MyTicketsPage') {
              getIt<SessionBloc>().add(const SessionCleared());
            } else {
              getIt<SessionBloc>().add(
                const SessionStarted(userId: 'user_rahim', rememberMe: false),
              );
            }
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 60)),
            );
            await pumpScreen(tester, child: entry.value(), size: viewport.size);
            await tester.pump(const Duration(milliseconds: 120));
            final exception = tester.takeException();
            expect(
              exception,
              isNull,
              reason:
                  '${entry.key} threw exception on ${viewport.name}: $exception',
            );
          }
        },
      );
    }

    testWidgets(
      'MainShellPage with Guest MyTicketsPage keeps bottom navigation and primary lookup CTA accessible on Small Phone (320x640) in EN and BN',
      (WidgetTester tester) async {
        for (final locale in const <Locale>[Locale('en'), Locale('bn')]) {
          getIt<LocaleBloc>().add(LocaleChanged(locale.languageCode));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await pumpScreen(
            tester,
            child: MainShellPage.preview(
              body: const MyTicketsPage(),
              selectedIndex: 1,
              onDestinationSelected: (_) {},
            ),
            size: const Size(320, 640),
            locale: locale,
          );
          final navBar = find.byKey(const Key('app_bottom_nav'));
          final lookupButton = find.byKey(
            const Key('my_tickets_lookup_button'),
          );
          expect(navBar, findsOneWidget);
          expect(lookupButton, findsOneWidget);
          expect(
            tester.getRect(lookupButton).bottom,
            lessThanOrEqualTo(tester.getRect(navBar).top + 1),
          );
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group(
    'Layout-1C.6 Step 3 — SeatSelectionPage Full-Screen Responsive Verification',
    () {
      const step3Viewports = <_ViewportSpec>[
        _ViewportSpec('Small Phone (320x640)', Size(320, 640)),
        _ViewportSpec('Compact Phone (360x800)', Size(360, 800)),
        _ViewportSpec('Reference Phone (375x812)', Size(375, 812)),
        _ViewportSpec('Modern Phone (393x873)', Size(393, 873)),
        _ViewportSpec('Large Phone (432x960)', Size(432, 960)),
        _ViewportSpec('Tablet (768x1024)', Size(768, 1024)),
        _ViewportSpec('Large Display (1080x2340)', Size(1080, 2340)),
      ];

      Future<void> settleSeatSelection(WidgetTester tester) async {
        for (var attempt = 0; attempt < 30; attempt++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          if (find
              .byKey(const Key('seat_selection_loading_view'))
              .evaluate()
              .isEmpty) {
            return;
          }
        }
      }

      testWidgets(
        '1, 2, 3, 8 & 9. renders Grid and Multi-Deck Position SeatSelectionPage across all 7 viewports with bounded padding, accessible CTA/summary, Light/Dark & EN/BN',
        (WidgetTester tester) async {
          rootBundle.clear();
          for (var i = 0; i < step3Viewports.length; i++) {
            final viewport = step3Viewports[i];
            final themeMode = i.isEven ? ThemeMode.light : ThemeMode.dark;
            final locale = i % 2 == 1 ? const Locale('bn') : const Locale('en');

            getIt<LocaleBloc>().add(LocaleChanged(locale.languageCode));
            getIt<SessionBloc>().add(
              const SessionStarted(userId: 'user_rahim', rememberMe: false),
            );
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 60)),
            );

            // Direct Grid 2+2 (trip_dac_cgp_d0)
            await pumpScreen(
              tester,
              child: SeatSelectionPage(
                key: ValueKey<String>('grid_${viewport.name}_$i'),
                args: const SeatSelectionArgs(
                  isConnecting: false,
                  leg1TripId: 'trip_dac_cgp_d0',
                  requiredSeatCount: 2,
                  infantCount: 1,
                ),
              ),
              size: viewport.size,
              locale: locale,
              themeMode: themeMode,
            );
            await settleSeatSelection(tester);

            expect(
              tester.takeException(),
              isNull,
              reason: 'Grid failed on ${viewport.name}',
            );

            final scrollView = tester.widget<SingleChildScrollView>(
              find.byKey(const Key('seat_selection_scroll_view')),
            );
            expect(scrollView.scrollDirection, Axis.vertical);
            final scrollPad = scrollView.padding! as EdgeInsets;
            final expectedOuterH = viewport.size.width < 360
                ? 12.0
                : (viewport.size.width >= 600 ? 24.0 : 16.0);
            expect(scrollPad.left, expectedOuterH);
            expect(scrollPad.right, expectedOuterH);

            final deckAppCard = tester.widget<AppCard>(
              find.descendant(
                of: find.byKey(const Key('seat_selection_deck_card')),
                matching: find.byType(AppCard),
              ),
            );
            final expectedCardPad = viewport.size.width < 360
                ? 10.0
                : (viewport.size.width >= 600 ? 16.0 : 12.0);
            expect(deckAppCard.padding, EdgeInsets.all(expectedCardPad));
            expect(deckAppCard.borderRadius, 16.0);

            final summaryRect = tester.getRect(
              find.byKey(const Key('seat_selection_summary_text')),
            );
            final fareRect = tester.getRect(
              find.byKey(const Key('seat_selection_total_fare')),
            );
            final ctaRect = tester.getRect(
              find.byKey(const Key('seat_selection_confirm_hold_button')),
            );
            expect(summaryRect.height, greaterThan(0));
            expect(fareRect.right, lessThanOrEqualTo(viewport.size.width));
            expect(ctaRect.bottom, lessThanOrEqualTo(viewport.size.height + 1));

            // Direct Position Multi-Deck (trip_dac_zyl_d0)
            await pumpScreen(
              tester,
              child: SeatSelectionPage(
                key: ValueKey<String>('sleeper_${viewport.name}_$i'),
                args: const SeatSelectionArgs(
                  isConnecting: false,
                  leg1TripId: 'trip_dac_zyl_d0',
                  requiredSeatCount: 1,
                  infantCount: 0,
                ),
              ),
              size: viewport.size,
              locale: locale,
              themeMode: themeMode,
            );
            await settleSeatSelection(tester);

            expect(
              tester.takeException(),
              isNull,
              reason: 'Multi-Deck Position failed on ${viewport.name}',
            );
            expect(
              find.byKey(const Key('seat_selection_error_view')),
              findsNothing,
              reason: 'Multi-Deck rendered ErrorView on ${viewport.name}',
            );
            final upperTab = find.byKey(
              const Key('seat_layout_deck_tab_deck_upper'),
            );
            expect(
              upperTab,
              findsOneWidget,
              reason:
                  'i=$i (${viewport.name}): loading=${find.byKey(const Key('seat_selection_loading_view')).evaluate().length}, '
                  'chips=${find.byType(ChoiceChip).evaluate().length}, '
                  'texts=${find.byType(Text).evaluate().map((Element e) => (e.widget as Text).data).toList()}',
            );
            await tester.ensureVisible(upperTab);
            await tester.tap(upperTab);
            await tester.pump();
            expect(
              find.byKey(const Key('seat_tile_trip_dac_zyl_d0_seat_A3')),
              findsOneWidget,
            );
          }
        },
      );

      testWidgets(
        '4, 5, 6, 7 & 11. Hybrid catalog integration, seat select/deselect, blocked immunity, fare updates & CTA gate work cleanly on 320x640 and 1080x2340',
        (WidgetTester tester) async {
          final hybridLayout = BusLayout(
            id: 'step3_hybrid',
            rendererKind: LayoutRendererKind.grid,
            coachTypeKey: 'non_ac',
            decks: <DeckLayout>[
              DeckLayout(
                id: 'd0',
                deckOrder: 0,
                renderMode: DeckRenderMode.hybrid,
                canvasSize: const LayoutCanvasSize(width: 320, height: 380),
                gridConfig: const GridDeckConfig(
                  rows: 5,
                  columns: 5,
                  columnWeights: <double>[1.0, 1.0, 0.55, 1.0, 1.0],
                  columnGap: 8.0,
                  rowGap: 10.0,
                ),
                elements: <LayoutElement>[
                  for (var r = 1; r <= 4; r++) ...<LayoutElement>[
                    LayoutElement(
                      id: 's_A$r',
                      type: LayoutElementType.seat,
                      seatCode: 'A$r',
                      row: r,
                      column: 0,
                    ),
                    LayoutElement(
                      id: 's_B$r',
                      type: LayoutElementType.seat,
                      seatCode: 'B$r',
                      row: r,
                      column: 1,
                    ),
                    LayoutElement(
                      id: 's_C$r',
                      type: LayoutElementType.seat,
                      seatCode: 'C$r',
                      row: r,
                      column: 3,
                    ),
                    LayoutElement(
                      id: 's_D$r',
                      type: LayoutElementType.seat,
                      seatCode: 'D$r',
                      row: r,
                      column: 4,
                    ),
                  ],
                  const LayoutElement(
                    id: 'ov_wc',
                    type: LayoutElementType.toilet,
                    x: 224,
                    y: 4,
                    width: 72,
                    height: 30,
                  ),
                ],
              ),
            ],
          );

          await getIt.unregister<IBusLayoutCatalog>();
          getIt.registerSingleton<IBusLayoutCatalog>(
            _FixedHybridLayoutCatalog(hybridLayout),
          );

          getIt<SessionBloc>().add(
            const SessionStarted(userId: 'user_rahim', rememberMe: false),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );

          for (final size in const <Size>[Size(320, 640), Size(1080, 2340)]) {
            await pumpScreen(
              tester,
              child: SeatSelectionPage(
                key: ValueKey<String>('hybrid_${size.width}'),
                args: const SeatSelectionArgs(
                  isConnecting: false,
                  leg1TripId: 'trip_dac_cgp_d0',
                  requiredSeatCount: 2,
                  infantCount: 0,
                ),
              ),
              size: size,
              themeMode: size.width > 700 ? ThemeMode.dark : ThemeMode.light,
            );
            await settleSeatSelection(tester);

            expect(tester.takeException(), isNull);
            expect(
              find.byWidgetPredicate(
                (Widget w) =>
                    w is BuiltInDecorElementWidget && w.element.id == 'ov_wc',
              ),
              findsOneWidget,
            );

            final ctaFinder = find.byKey(
              const Key('seat_selection_confirm_hold_button'),
            );
            ElevatedButton ctaButton() => tester.widget<ElevatedButton>(
              find.descendant(
                of: ctaFinder,
                matching: find.byType(ElevatedButton),
              ),
            );
            String summaryText() => tester
                .widget<Text>(
                  find.byKey(const Key('seat_selection_summary_text')),
                )
                .data!;
            String fareText() => tester
                .widget<Text>(
                  find.byKey(const Key('seat_selection_total_fare')),
                )
                .data!;

            // Empty state: summary prompt + estimated total fare (2 * ৳750 = ৳1,500) + disabled CTA
            expect(ctaButton().onPressed, isNull);
            expect(fareText(), '৳1,500');

            // Blocked A1 stays non-selectable
            final seatA1 = find.byKey(
              const Key('seat_tile_trip_dac_cgp_d0_seat_A1'),
            );
            await tester.ensureVisible(seatA1);
            await tester.tap(seatA1);
            await tester.pump();
            expect(ctaButton().onPressed, isNull);
            expect(fareText(), '৳1,500');

            // Select B1 (1/2)
            final seatB1 = find.byKey(
              const Key('seat_tile_trip_dac_cgp_d0_seat_B1'),
            );
            await tester.ensureVisible(seatB1);
            await tester.tap(seatB1);
            await tester.pump();
            expect(summaryText(), 'B1');
            expect(fareText(), '৳1,500');
            expect(ctaButton().onPressed, isNull);

            // Select C1 (2/2) -> enables CTA while preserving total fare
            final seatC1 = find.byKey(
              const Key('seat_tile_trip_dac_cgp_d0_seat_C1'),
            );
            await tester.ensureVisible(seatC1);
            await tester.tap(seatC1);
            await tester.pump();
            expect(summaryText(), 'B1, C1');
            expect(fareText(), '৳1,500');
            expect(ctaButton().onPressed, isNotNull);

            // Deselect B1 -> drops back to 1/2 & disables CTA
            await tester.ensureVisible(seatB1);
            await tester.tap(seatB1);
            await tester.pump();
            expect(summaryText(), 'C1');
            expect(fareText(), '৳1,500');
            expect(ctaButton().onPressed, isNull);
          }
        },
      );

      testWidgets(
        '10. Connecting journey SeatSelectionPage switches legs, updates two-leg summary/fare, and enables CTA cleanly across 320x640 (BN Dark) and 1080x2340 (EN Light)',
        (WidgetTester tester) async {
          getIt<SessionBloc>().add(
            const SessionStarted(userId: 'user_rahim', rememberMe: false),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );

          for (final entry
              in const <({Size size, Locale locale, ThemeMode mode})>[
                (
                  size: Size(320, 640),
                  locale: Locale('bn'),
                  mode: ThemeMode.dark,
                ),
                (
                  size: Size(1080, 2340),
                  locale: Locale('en'),
                  mode: ThemeMode.light,
                ),
              ]) {
            getIt<LocaleBloc>().add(LocaleChanged(entry.locale.languageCode));
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 40)),
            );

            await pumpScreen(
              tester,
              child: SeatSelectionPage(
                key: ValueKey<String>('connecting_${entry.size.width}'),
                args: const SeatSelectionArgs(
                  isConnecting: true,
                  leg1TripId: 'trip_dac_rnp_d0',
                  leg2TripId: 'trip_rnp_bgr_d0',
                  requiredSeatCount: 1,
                  infantCount: 1,
                ),
              ),
              size: entry.size,
              locale: entry.locale,
              themeMode: entry.mode,
            );
            await settleSeatSelection(tester);

            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const Key('seat_selection_infants_badge')),
              findsOneWidget,
            );

            // Select seat B1 on Leg 1
            final leg1Seat = find.byKey(
              const Key('seat_tile_trip_dac_rnp_d0_seat_B1'),
            );
            await tester.ensureVisible(leg1Seat);
            await tester.tap(leg1Seat);
            await tester.pump();

            final leg2Tab = find.byKey(const Key('seat_selection_leg2_tab'));
            await tester.ensureVisible(leg2Tab);
            await tester.tap(leg2Tab);
            await tester.pump();

            // Select seat C1 on Leg 2 -> completes connecting selection & enables CTA
            final leg2Seat = find.byKey(
              const Key('seat_tile_trip_rnp_bgr_d0_seat_C1'),
            );
            await tester.ensureVisible(leg2Seat);
            await tester.tap(leg2Seat);
            await tester.pump();

            final summary = tester
                .widget<Text>(
                  find.byKey(const Key('seat_selection_summary_text')),
                )
                .data!;
            expect(summary, contains('B1'));
            expect(summary, contains('C1'));

            final cta = tester.widget<ElevatedButton>(
              find.descendant(
                of: find.byKey(const Key('seat_selection_confirm_hold_button')),
                matching: find.byType(ElevatedButton),
              ),
            );
            expect(cta.onPressed, isNotNull);
          }
        },
      );
    },
  );
}

class _FixedHybridLayoutCatalog implements IBusLayoutCatalog {
  const _FixedHybridLayoutCatalog(this._layout);

  final BusLayout _layout;

  @override
  Future<Either<Failure, BusLayout>> resolveLayoutForCoachType(
    String coachType,
  ) async {
    return Right<Failure, BusLayout>(_layout);
  }
}
