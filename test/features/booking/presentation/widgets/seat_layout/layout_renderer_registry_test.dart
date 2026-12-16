import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/booking_l10n_mapper.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/deck_layout_renderer_registry.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/grid_deck_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/hybrid_deck_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/multi_deck_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/position_deck_renderer.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  Widget wrapWithApp({
    required Widget child,
    Locale locale = const Locale('en'),
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return ScreenUtilInit(
      designSize: const Size(
        AppConstants.designWidth,
        AppConstants.designHeight,
      ),
      minTextAdapt: true,
      builder: (_, _) => MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  TripSeatEntity seatEntity(
    String code, {
    SeatAvailabilityStatus status = SeatAvailabilityStatus.available,
  }) {
    return TripSeatEntity(
      id: 'trip1_seat_$code',
      tripId: 'trip1',
      seatNumber: code,
      status: status,
    );
  }

  group('DeckLayoutRendererRegistry & BusLayoutRendererFactory', () {
    test(
      'dispatches grid, position, hybrid, multi-deck, and fails closed on unregistered modes',
      () {
        final registry = DeckLayoutRendererRegistry.standard();

        const gridDeck = DeckLayout(
          id: 'd_grid',
          deckOrder: 0,
          renderMode: DeckRenderMode.grid,
          gridConfig: GridDeckConfig(rows: 1, columns: 1),
          elements: <LayoutElement>[],
        );
        const posDeck = DeckLayout(
          id: 'd_pos',
          deckOrder: 0,
          renderMode: DeckRenderMode.position,
          canvasSize: LayoutCanvasSize(width: 200, height: 200),
          elements: <LayoutElement>[],
        );
        const hybridDeck = DeckLayout(
          id: 'd_hybrid',
          deckOrder: 0,
          renderMode: DeckRenderMode.hybrid,
          gridConfig: GridDeckConfig(rows: 1, columns: 1),
          canvasSize: LayoutCanvasSize(width: 200, height: 200),
          elements: <LayoutElement>[],
        );

        expect(
          registry
              .resolveDeckRenderer(gridDeck)
              .getOrElse(() => throw StateError('fail')),
          isA<GridDeckRenderer>(),
        );
        expect(
          registry
              .resolveDeckRenderer(posDeck)
              .getOrElse(() => throw StateError('fail')),
          isA<PositionDeckRenderer>(),
        );
        expect(
          registry
              .resolveDeckRenderer(hybridDeck)
              .getOrElse(() => throw StateError('fail')),
          isA<HybridDeckRenderer>(),
        );

        // Empty custom registry fails closed on unregistered render modes.
        const emptyRegistry = DeckLayoutRendererRegistry(
          renderers: <DeckRenderMode, DeckLayoutRenderer>{},
        );
        expect(
          emptyRegistry
              .resolveDeckRenderer(gridDeck)
              .fold((f) => f.code, (_) => null),
          'unsupported_deck_render_mode',
        );
        expect(
          emptyRegistry
              .resolveDeckRenderer(hybridDeck)
              .fold((f) => f.code, (_) => null),
          'unsupported_deck_render_mode',
        );

        // Multi-deck layout container still resolves via BusLayoutRendererFactory.
        const multiLayout = BusLayout(
          id: 'multi_1',
          rendererKind: LayoutRendererKind.multiDeck,
          decks: <DeckLayout>[gridDeck, posDeck, hybridDeck],
        );
        expect(
          BusLayoutRendererFactory.forLayout(multiLayout),
          isA<MultiDeckBusLayoutRenderer>(),
        );
      },
    );

    testWidgets(
      'unregistered deck render mode renders fail-closed UnsupportedDeckRenderModeWidget without falling back to grid or position',
      (WidgetTester tester) async {
        const unregisteredLayout = BusLayout(
          id: 'unregistered_layout',
          rendererKind: LayoutRendererKind.position,
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd_unreg',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              gridConfig: GridDeckConfig(rows: 1, columns: 1),
              canvasSize: LayoutCanvasSize(width: 200, height: 200),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                ),
              ],
            ),
          ],
        );

        const subsetRegistry = DeckLayoutRendererRegistry(
          renderers: <DeckRenderMode, DeckLayoutRenderer>{
            DeckRenderMode.grid: GridDeckRenderer(),
          },
        );

        await tester.pumpWidget(
          wrapWithApp(
            child: Builder(
              builder: (BuildContext context) =>
                  BusLayoutRendererFactory.forLayout(
                    unregisteredLayout,
                    deckRegistry: subsetRegistry,
                  ).buildLayout(
                    context,
                    BusLayoutRenderRequest(
                      layout: unregisteredLayout,
                      seatByCode: <String, TripSeatEntity>{
                        'A1': seatEntity('A1'),
                      },
                      selectedSeatIds: const <String>{},
                      activeDeckIndex: 0,
                      onDeckChanged: (_) {},
                      onSeatTap: (_) {},
                    ),
                  ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('seat_layout_unsupported_deck_d_unreg')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('seat_tile_trip1_seat_A1')), findsNothing);
      },
    );
  });

  group('LayoutElementRendererRegistry & Unknown Element Safety', () {
    testWidgets(
      'dispatches built-in seat, sleeper, and decorative types cleanly and preserves keys and callbacks',
      (WidgetTester tester) async {
        final tappedSeats = <String>[];
        const layout = BusLayout(
          id: 'reg_grid',
          rendererKind: LayoutRendererKind.grid,
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(rows: 3, columns: 4),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'el_driver',
                  type: LayoutElementType.driver,
                  row: 0,
                  column: 0,
                ),
                LayoutElement(
                  id: 'el_door',
                  type: LayoutElementType.door,
                  row: 0,
                  column: 1,
                ),
                LayoutElement(
                  id: 'el_stairs',
                  type: LayoutElementType.stairs,
                  row: 0,
                  column: 2,
                ),
                LayoutElement(
                  id: 'el_toilet',
                  type: LayoutElementType.toilet,
                  row: 0,
                  column: 3,
                ),
                LayoutElement(
                  id: 'el_aisle',
                  type: LayoutElementType.aisle,
                  row: 1,
                  column: 0,
                ),
                LayoutElement(
                  id: 'el_empty',
                  type: LayoutElementType.empty,
                  row: 1,
                  column: 1,
                ),
                LayoutElement(
                  id: 'el_seat',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 1,
                  column: 2,
                ),
                LayoutElement(
                  id: 'el_sleeper',
                  type: LayoutElementType.sleeper,
                  seatCode: 'B1',
                  row: 1,
                  column: 3,
                ),
                LayoutElement(
                  id: 'el_exit',
                  elementTypeKey: 'emergency_exit',
                  row: 2,
                  column: 0,
                ),
                LayoutElement(
                  id: 'el_recliner',
                  elementTypeKey: 'vip_recliner',
                  isBookable: true,
                  seatCode: 'R1',
                  row: 2,
                  column: 1,
                ),
              ],
            ),
          ],
        );

        final seatMap = <String, TripSeatEntity>{
          'A1': seatEntity('A1'),
          'B1': seatEntity('B1'),
          'R1': seatEntity('R1'),
        };

        await tester.pumpWidget(
          wrapWithApp(
            child: Builder(
              builder: (BuildContext context) =>
                  BusLayoutRendererFactory.forLayout(layout).buildLayout(
                    context,
                    BusLayoutRenderRequest(
                      layout: layout,
                      seatByCode: seatMap,
                      selectedSeatIds: const <String>{},
                      activeDeckIndex: 0,
                      onDeckChanged: (_) {},
                      onSeatTap: (TripSeatEntity s) => tappedSeats.add(s.id),
                    ),
                  ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Built-in decor rendered
        expect(find.text('Driver'), findsOneWidget);
        expect(find.text('Door'), findsOneWidget);
        expect(find.text('Stairs'), findsOneWidget);
        expect(find.text('WC'), findsOneWidget);

        // Built-in seat & sleeper tiles rendered with stable keys
        expect(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('seat_tile_trip1_seat_B1')),
          findsOneWidget,
        );

        // Unknown decorative rendered as non-interactive GenericDecorElementWidget
        final unknownDecorFinder = find.byKey(
          const Key('seat_layout_decor_el_exit'),
        );
        expect(unknownDecorFinder, findsOneWidget);
        expect(find.text('Emergency Exit'), findsOneWidget);
        expect(
          find.descendant(
            of: unknownDecorFinder,
            matching: find.byType(InkWell),
          ),
          findsNothing,
        );

        // Unknown bookable fails closed as UnsupportedBookableElementWidget (non-clickable, never converts to GenericDecor)
        final unknownBookableFinder = find.byKey(
          const Key('seat_layout_unsupported_bookable_el_recliner'),
        );
        expect(unknownBookableFinder, findsOneWidget);
        expect(find.byKey(const Key('seat_tile_trip1_seat_R1')), findsNothing);
        expect(
          find.byKey(const Key('seat_layout_decor_el_recliner')),
          findsNothing,
        );
        expect(
          find.descendant(
            of: unknownBookableFinder,
            matching: find.byType(InkWell),
          ),
          findsNothing,
        );

        // Tapping decor and unsupported bookable never triggers seat callback.
        await tester.tap(find.text('Driver'));
        await tester.tap(unknownDecorFinder);
        await tester.tap(unknownBookableFinder);
        await tester.pump();
        expect(tappedSeats, isEmpty);

        // Tapping valid seat & sleeper triggers callback.
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_A1')));
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_B1')));
        await tester.pump();
        expect(tappedSeats, <String>['trip1_seat_A1', 'trip1_seat_B1']);

        // Pure registry validation confirms unknown bookable failure code.
        expect(
          LayoutElementRendererRegistry.standard()
              .validateBookableSupport(layout)
              .fold((f) => f.code, (_) => null),
          'unsupported_bookable_element',
        );
      },
    );
  });

  group('Locale-Aware Deck & Element Labels', () {
    testWidgets(
      'resolves EN, BN, language-only fallback, missing translation fallback, and preserves seat code',
      (WidgetTester tester) async {
        const deckWithLabels = DeckLayout(
          id: 'd_custom',
          deckOrder: 0,
          labelKey: 'vip_deck',
          localizedLabels: <String, String>{
            'en': 'Executive Lower',
            'bn': 'এক্সিকিউটিভ নিচতলা',
          },
          renderMode: DeckRenderMode.grid,
          gridConfig: GridDeckConfig(rows: 1, columns: 3),
          elements: <LayoutElement>[
            LayoutElement(
              id: 'exit_l10n',
              elementTypeKey: 'emergency_exit',
              row: 0,
              column: 0,
              localizedLabels: <String, String>{
                'en': 'Side Exit',
                'bn': 'পাশের নির্গমন',
              },
            ),
            LayoutElement(
              id: 'lounge_fallback',
              elementTypeKey: 'coffee_bar',
              row: 0,
              column: 1,
              localizedLabels: <String, String>{'fr': 'Café'},
            ),
            LayoutElement(
              id: 'seat_visible',
              type: LayoutElementType.seat,
              seatCode: 'A1',
              localizedLabels: <String, String>{'en': 'Window', 'bn': 'জানালা'},
              row: 0,
              column: 2,
            ),
          ],
        );

        const layout = BusLayout(
          id: 'l10n_layout',
          rendererKind: LayoutRendererKind.grid,
          decks: <DeckLayout>[deckWithLabels],
        );

        // Verify exact EN rendering
        await tester.pumpWidget(
          wrapWithApp(
            locale: const Locale('en'),
            child: Builder(
              builder: (BuildContext context) {
                final l10n = AppLocalizations.of(context)!;
                expect(
                  BookingL10nMapper.resolveDeckLabelForLocale(
                    l10n,
                    const Locale('en'),
                    deckWithLabels,
                  ),
                  'Executive Lower',
                );
                // Language-only fallback: Locale('bn', 'BD') -> 'bn'
                expect(
                  BookingL10nMapper.resolveDeckLabelForLocale(
                    l10n,
                    const Locale('bn', 'BD'),
                    deckWithLabels,
                  ),
                  'এক্সিকিউটিভ নিচতলা',
                );
                // Missing translation fallback on custom labelKey ('de' missing -> humanized key)
                expect(
                  BookingL10nMapper.resolveDeckLabelForLocale(
                    l10n,
                    const Locale('de'),
                    deckWithLabels,
                  ),
                  'Vip Deck',
                );

                return BusLayoutRendererFactory.forLayout(layout).buildLayout(
                  context,
                  BusLayoutRenderRequest(
                    layout: layout,
                    seatByCode: <String, TripSeatEntity>{
                      'A1': seatEntity('A1'),
                    },
                    selectedSeatIds: const <String>{},
                    activeDeckIndex: 0,
                    onDeckChanged: (_) {},
                    onSeatTap: (_) {},
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Side Exit'), findsOneWidget);
        expect(find.text('Coffee Bar'), findsOneWidget);
        // Seat code remains primary visible identifier on seat tile.
        expect(find.text('A1'), findsOneWidget);
        expect(find.text('Window'), findsNothing);

        // Verify exact BN rendering
        await tester.pumpWidget(
          wrapWithApp(
            locale: const Locale('bn'),
            child: Builder(
              builder: (BuildContext context) =>
                  BusLayoutRendererFactory.forLayout(layout).buildLayout(
                    context,
                    BusLayoutRenderRequest(
                      layout: layout,
                      seatByCode: <String, TripSeatEntity>{
                        'A1': seatEntity('A1'),
                      },
                      selectedSeatIds: const <String>{},
                      activeDeckIndex: 0,
                      onDeckChanged: (_) {},
                      onSeatTap: (_) {},
                    ),
                  ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('পাশের নির্গমন'), findsOneWidget);
        expect(find.text('A1'), findsOneWidget);
        expect(find.text('জানালা'), findsNothing);
      },
    );
  });

  group('MultiDeckBusLayoutRenderer Ordering & State Preservation', () {
    testWidgets(
      'sorts decks ascending with deterministic tie-breaker without mutating layout.decks and preserves selection',
      (WidgetTester tester) async {
        const upper = DeckLayout(
          id: 'd_upper',
          labelKey: 'upper_deck',
          deckOrder: 2,
          renderMode: DeckRenderMode.grid,
          gridConfig: GridDeckConfig(rows: 1, columns: 1),
          elements: <LayoutElement>[
            LayoutElement(
              id: 'u1',
              type: LayoutElementType.seat,
              seatCode: 'U1',
              row: 0,
              column: 0,
            ),
          ],
        );
        const lowerA = DeckLayout(
          id: 'd_lower_a',
          deckOrder: 0,
          localizedLabels: <String, String>{'en': 'Lower Alpha'},
          renderMode: DeckRenderMode.grid,
          gridConfig: GridDeckConfig(rows: 1, columns: 1),
          elements: <LayoutElement>[
            LayoutElement(
              id: 'la1',
              type: LayoutElementType.seat,
              seatCode: 'L1',
              row: 0,
              column: 0,
            ),
          ],
        );
        const lowerB = DeckLayout(
          id: 'd_lower_b',
          deckOrder: 0,
          localizedLabels: <String, String>{'en': 'Lower Beta'},
          renderMode: DeckRenderMode.grid,
          gridConfig: GridDeckConfig(rows: 1, columns: 1),
          elements: <LayoutElement>[
            LayoutElement(
              id: 'lb1',
              type: LayoutElementType.seat,
              seatCode: 'L2',
              row: 0,
              column: 0,
            ),
          ],
        );

        final originalDecks = <DeckLayout>[upper, lowerA, lowerB];
        final layout = BusLayout(
          id: 'multi_sorted',
          rendererKind: LayoutRendererKind.multiDeck,
          decks: originalDecks,
        );

        final ordered = MultiDeckBusLayoutRenderer.orderDecks(layout.decks);
        expect(ordered.map((d) => d.id).toList(), <String>[
          'd_lower_a',
          'd_lower_b',
          'd_upper',
        ]);
        // Original decks list was NOT mutated.
        expect(layout.decks.map((d) => d.id).toList(), <String>[
          'd_upper',
          'd_lower_a',
          'd_lower_b',
        ]);

        var activeDeck = 0;
        await tester.pumpWidget(
          wrapWithApp(
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) =>
                  BusLayoutRendererFactory.forLayout(layout).buildLayout(
                    context,
                    BusLayoutRenderRequest(
                      layout: layout,
                      seatByCode: <String, TripSeatEntity>{
                        'L1': seatEntity('L1'),
                        'L2': seatEntity('L2'),
                        'U1': seatEntity('U1'),
                      },
                      selectedSeatIds: const <String>{'trip1_seat_L1'},
                      activeDeckIndex: activeDeck,
                      onDeckChanged: (int next) =>
                          setState(() => activeDeck = next),
                      onSeatTap: (_) {},
                    ),
                  ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify tabs appear in deckOrder ascending order left-to-right.
        final dxLowerA = tester
            .getTopLeft(find.byKey(const Key('seat_layout_deck_tab_d_lower_a')))
            .dx;
        final dxLowerB = tester
            .getTopLeft(find.byKey(const Key('seat_layout_deck_tab_d_lower_b')))
            .dx;
        final dxUpper = tester
            .getTopLeft(find.byKey(const Key('seat_layout_deck_tab_d_upper')))
            .dx;
        expect(dxLowerA, lessThan(dxLowerB));
        expect(dxLowerB, lessThan(dxUpper));

        // Active deck index 0 shows Lower Alpha and preserves selected L1.
        final l1Tile = tester.widget<Material>(
          find
              .ancestor(
                of: find.byKey(const Key('seat_tile_trip1_seat_L1')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(l1Tile.color, AppColors.primary);

        // Switch to sorted deck index 2 (Upper Deck) and verify U1 renders.
        await tester.tap(find.byKey(const Key('seat_layout_deck_tab_d_upper')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('seat_tile_trip1_seat_U1')),
          findsOneWidget,
        );
      },
    );
  });

  group('GenericDecorElementWidget Theme Contrast', () {
    testWidgets(
      'uses theme-aware solid surface and readable foreground in Light and Dark themes',
      (WidgetTester tester) async {
        const decor = LayoutElement(
          id: 'wifi_zone',
          elementTypeKey: 'wifi_zone',
          localizedLabels: <String, String>{'en': 'WiFi Lounge'},
        );

        Future<void> pumpTheme(ThemeMode mode) async {
          await tester.pumpWidget(
            wrapWithApp(
              themeMode: mode,
              child: const GenericDecorElementWidget(element: decor),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pumpTheme(ThemeMode.light);
        final lightBox = tester.widget<Container>(find.byType(Container).first);
        final lightDec = lightBox.decoration! as BoxDecoration;
        final lightText = tester.widget<Text>(find.text('WiFi Lounge'));
        expect(lightDec.color, AppColors.lightSurfaceSecondary);
        expect(lightText.style?.color, AppColors.lightTextSecondary);

        await pumpTheme(ThemeMode.dark);
        final darkBox = tester.widget<Container>(find.byType(Container).first);
        final darkDec = darkBox.decoration! as BoxDecoration;
        final darkText = tester.widget<Text>(find.text('WiFi Lounge'));
        expect(darkDec.color, AppColors.darkSurfaceSecondary);
        expect(darkText.style?.color, AppColors.darkTextSecondary);
      },
    );
  });
}
