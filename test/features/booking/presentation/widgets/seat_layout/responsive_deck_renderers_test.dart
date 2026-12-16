import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/data/services/bundled_layout_asset_loader.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';
import 'package:jatra_nova/features/booking/domain/validators/hybrid_deck_geometry.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/deck_responsive_sizing.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late final BusLayout nonAcLayout;
  late final BusLayout acBusinessLayout;
  late final BusLayout acSleeperLayout;

  setUpAll(() async {
    final loader = BundledLayoutAssetLoader(assetBundle: rootBundle);
    nonAcLayout = (await loader.loadForCoachType(
      'non_ac',
    )).getOrElse(() => throw StateError('missing non_ac'));
    acBusinessLayout = (await loader.loadForCoachType(
      'ac_business',
    )).getOrElse(() => throw StateError('missing ac_business'));
    acSleeperLayout = (await loader.loadForCoachType(
      'ac_sleeper',
    )).getOrElse(() => throw StateError('missing ac_sleeper'));
  });

  const sevenViewports = <({String label, Size size})>[
    (label: 'Small Phone (320x640)', size: Size(320, 640)),
    (label: 'Compact Phone (360x800)', size: Size(360, 800)),
    (label: 'Reference Phone (375x812)', size: Size(375, 812)),
    (label: 'Standard Phone (393x873)', size: Size(393, 873)),
    (label: 'Large Phone (432x960)', size: Size(432, 960)),
    (label: 'Tablet (768x1024)', size: Size(768, 1024)),
    (label: 'Large Display (1080x2340)', size: Size(1080, 2340)),
  ];

  TripSeatEntity seatEntity(
    String code, {
    SeatAvailabilityStatus status = SeatAvailabilityStatus.available,
  }) {
    return TripSeatEntity(
      id: 'trip1_seat_$code',
      tripId: 'trip1',
      seatNumber: code,
      seatClass: 'standard',
      status: status,
    );
  }

  Map<String, TripSeatEntity> mapAllSeats(BusLayout layout) {
    final seats = <TripSeatEntity>[
      for (final e in layout.bookableElements)
        if (e.seatCode != null) seatEntity(e.seatCode!),
    ];
    return BusLayoutValidator.mapSeatsToTrip(
      layout: layout,
      tripSeats: seats,
    ).getOrElse(() => throw StateError('seat mapping failed for ${layout.id}'));
  }

  Future<void> pumpRendererWidget(
    WidgetTester tester, {
    required BusLayout layout,
    required Map<String, TripSeatEntity> seatByCode,
    required Size viewportSize,
    Set<String> selectedSeatIds = const <String>{},
    int activeDeckIndex = 0,
    ValueChanged<int>? onDeckChanged,
    ValueChanged<TripSeatEntity>? onSeatTap,
    double horizontalPadding = 0,
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ScreenUtilInit(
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
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
              child: Builder(
                builder: (BuildContext context) =>
                    BusLayoutRendererFactory.forLayout(layout).buildLayout(
                      context,
                      BusLayoutRenderRequest(
                        layout: layout,
                        seatByCode: seatByCode,
                        selectedSeatIds: selectedSeatIds,
                        activeDeckIndex: activeDeckIndex,
                        onDeckChanged: onDeckChanged ?? (_) {},
                        onSeatTap: onSeatTap ?? (_) {},
                      ),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectNoOverlappingSeatRects(
    WidgetTester tester,
    Iterable<String> seatIds, {
    required String reason,
  }) {
    final rects = <Rect>[
      for (final id in seatIds)
        tester.getRect(find.byKey(Key('seat_tile_$id'))),
    ];
    for (var i = 0; i < rects.length; i++) {
      for (var j = i + 1; j < rects.length; j++) {
        final intersection = rects[i].intersect(rects[j]);
        expect(
          intersection.width > 0.01 && intersection.height > 0.01,
          isFalse,
          reason:
              '$reason: seat $i (${rects[i]}) overlaps seat $j (${rects[j]})',
        );
      }
    }
  }

  group('GridDeckRenderer responsive minimum seat dimensions & scroll', () {
    testWidgets(
      '1 & 2. weighted columns raise unit width so narrowest bookable seat reaches >= 48px and enable horizontal scroll on 320x640',
      (WidgetTester tester) async {
        // Columns: [1.0, 0.75, 0.55, 1.0, 1.0] -> sumNormWeights = 4.30, colGaps = 32.0.
        // Narrowest bookable col is index 1 (0.75), requiring unitWidth >= 48 / 0.75 = 64.0
        // and gridWidth = 4.3 * 64 + 32 = 307.2px (> 272px on 320x640 -> scrolls!).
        const weightedLayout = BusLayout(
          id: 'weighted_5col',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(
                rows: 2,
                columns: 5,
                columnWeights: <double>[1.0, 0.75, 0.55, 1.0, 1.0],
                columnGap: 8.0,
                rowGap: 10.0,
              ),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'drv',
                  type: LayoutElementType.driver,
                  row: 0,
                  column: 4,
                ),
                LayoutElement(
                  id: 's_A1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 1,
                  column: 0,
                ),
                LayoutElement(
                  id: 's_B1',
                  type: LayoutElementType.seat,
                  seatCode: 'B1',
                  row: 1,
                  column: 1,
                ),
                LayoutElement(
                  id: 'aisle_1',
                  type: LayoutElementType.aisle,
                  row: 1,
                  column: 2,
                ),
                LayoutElement(
                  id: 's_C1',
                  type: LayoutElementType.seat,
                  seatCode: 'C1',
                  row: 1,
                  column: 3,
                ),
                LayoutElement(
                  id: 's_D1',
                  type: LayoutElementType.seat,
                  seatCode: 'D1',
                  row: 1,
                  column: 4,
                ),
              ],
            ),
          ],
        );

        final seatMap = mapAllSeats(weightedLayout);
        await pumpRendererWidget(
          tester,
          layout: weightedLayout,
          seatByCode: seatMap,
          viewportSize: const Size(320, 640),
          horizontalPadding: 24,
        );
        expect(tester.takeException(), isNull);

        final a1Size = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        final b1Size = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_B1')),
        );
        final c1Size = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_C1')),
        );
        final d1Size = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_D1')),
        );

        // B1 (0.75 weight) is >= 48px and maintains exact 3:4 ratio to A1.
        expect(b1Size.width, greaterThanOrEqualTo(48.0 - 0.01));
        expect(b1Size.height, greaterThanOrEqualTo(48.0 - 0.01));
        expect(b1Size.width / a1Size.width, closeTo(0.75, 0.01));
        expect(a1Size.width, closeTo(c1Size.width, 0.01));
        expect(a1Size.width, closeTo(d1Size.width, 0.01));

        // Horizontal scroll view exists and accommodates full 307.2px grid on 272px available width.
        final hScrollFinder = find.byWidgetPredicate(
          (Widget w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        );
        expect(hScrollFinder, findsOneWidget);
        final d1RectBefore = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_D1')),
        );
        expect(d1RectBefore.right, greaterThan(320.0 - 24.0));

        await tester.drag(hScrollFinder, const Offset(-80, 0));
        await tester.pumpAndSettle();
        final d1RectAfter = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_D1')),
        );
        expect(d1RectAfter.left, lessThan(d1RectBefore.left));

        expectNoOverlappingSeatRects(
          tester,
          seatMap.values.map((TripSeatEntity s) => s.id),
          reason: 'weighted_5col',
        );
      },
    );

    testWidgets(
      '1b. dense 6-column equal grid on 320x640 enforces >= 48px seats via horizontal scrolling instead of shrinking',
      (WidgetTester tester) async {
        const denseGrid = BusLayout(
          id: 'dense_6col',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(
                rows: 1,
                columns: 6,
                columnWeights: <double>[1.0, 1.0, 0.55, 1.0, 1.0, 1.0],
              ),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's_A1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                ),
                LayoutElement(
                  id: 's_B1',
                  type: LayoutElementType.seat,
                  seatCode: 'B1',
                  row: 0,
                  column: 1,
                ),
                LayoutElement(
                  id: 'aisle',
                  type: LayoutElementType.aisle,
                  row: 0,
                  column: 2,
                ),
                LayoutElement(
                  id: 's_C1',
                  type: LayoutElementType.seat,
                  seatCode: 'C1',
                  row: 0,
                  column: 3,
                ),
                LayoutElement(
                  id: 's_D1',
                  type: LayoutElementType.seat,
                  seatCode: 'D1',
                  row: 0,
                  column: 4,
                ),
                LayoutElement(
                  id: 's_E1',
                  type: LayoutElementType.seat,
                  seatCode: 'E1',
                  row: 0,
                  column: 5,
                ),
              ],
            ),
          ],
        );

        final seatMap = mapAllSeats(denseGrid);
        await pumpRendererWidget(
          tester,
          layout: denseGrid,
          seatByCode: seatMap,
          viewportSize: const Size(320, 640),
          horizontalPadding: 24,
        );

        expect(tester.takeException(), isNull);
        for (final seat in seatMap.values) {
          final size = tester.getSize(find.byKey(Key('seat_tile_${seat.id}')));
          expect(size.width, greaterThanOrEqualTo(48.0 - 0.01));
          expect(size.height, greaterThanOrEqualTo(48.0 - 0.01));
        }
        expectNoOverlappingSeatRects(
          tester,
          seatMap.values.map((TripSeatEntity s) => s.id),
          reason: 'dense_6col',
        );
      },
    );
  });

  group('PositionDeckRenderer scaling, 480px tablet cap & centering', () {
    testWidgets(
      '3, 4 & 5. bundled AC Sleeper keeps left berths >= 48x48 on 320x640, caps at 480px on tablets, and centers horizontally',
      (WidgetTester tester) async {
        final sleeperLayout = acSleeperLayout;
        final seatMap = mapAllSeats(sleeperLayout);

        // Narrow 320x640 with multi-deck chrome padding: left sleepers (76x56) stay >= 48px high.
        await pumpRendererWidget(
          tester,
          layout: sleeperLayout,
          seatByCode: seatMap,
          viewportSize: const Size(320, 640),
          horizontalPadding: 24,
        );
        expect(tester.takeException(), isNull);
        final narrowA1 = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        expect(narrowA1.width, greaterThanOrEqualTo(48.0 - 0.01));
        expect(narrowA1.height, greaterThanOrEqualTo(48.0 - 0.01));
        expectNoOverlappingSeatRects(
          tester,
          <String>[
            'A1',
            'A2',
            'B1',
            'B2',
            'C1',
            'D1',
            'C2',
            'D2',
          ].map((String c) => seatMap[c]!.id),
          reason: 'ac_sleeper_320',
        );

        // Tablet 768x1024 and Large Display 1080x2340: canvas caps at 480px and centers.
        for (final tabletSize in const <Size>[
          Size(768, 1024),
          Size(1080, 2340),
        ]) {
          await pumpRendererWidget(
            tester,
            layout: sleeperLayout,
            seatByCode: seatMap,
            viewportSize: tabletSize,
          );
          expect(tester.takeException(), isNull);

          // Left berth A1 at x=16, width=76; Right berth D1 at x=232, width=72.
          // Total span in 320 canvas from A1.left (16) to D1.right (304) = 288 -> 288 * (480/320) = 432.0.
          final a1Rect = tester.getRect(
            find.byKey(const Key('seat_tile_trip1_seat_A1')),
          );
          final d1Rect = tester.getRect(
            find.byKey(const Key('seat_tile_trip1_seat_D1')),
          );
          expect(a1Rect.width, closeTo(76.0 * (480.0 / 320.0), 0.2));
          expect(d1Rect.right - a1Rect.left, closeTo(288.0 * 1.5, 0.2));

          // Equal left and right outer margins around the 480px deck inside container box.
          final deckBox = find
              .descendant(
                of: find.byType(SingleChildScrollView).last,
                matching: find.byType(Stack),
              )
              .first;
          final stackRect = tester.getRect(deckBox);
          expect(
            stackRect.width,
            closeTo(DeckResponsiveSizing.maxDeckContentWidth, 0.5),
          );
          expect(
            stackRect.left,
            closeTo(tabletSize.width - stackRect.right, 1.0),
          );
        }
      },
    );
  });

  group('HybridDeckRenderer shared scale, 480px cap, scroll & centering', () {
    testWidgets(
      '6, 7 & 8. preserves unified grid-to-overlay scale at 480px tablet cap, centers deck, and scrolls on dense grids',
      (WidgetTester tester) async {
        // Dense 6-col hybrid inside canvasWidth = 260 -> logicalUnitWidth = (260-40)/5.55 = 39.64 (< 48).
        // Minimum usable scale requires 48 / 39.64 = 1.2109 -> minRenderWidth = 314.84px -> scrolls on 320x640 with padding!
        const denseHybrid = BusLayout(
          id: 'dense_hybrid',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              canvasSize: LayoutCanvasSize(width: 260, height: 220),
              gridConfig: GridDeckConfig(
                rows: 2,
                columns: 6,
                columnWeights: <double>[1.0, 1.0, 0.55, 1.0, 1.0, 1.0],
                columnGap: 8.0,
                rowGap: 10.0,
              ),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'g_A1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 1,
                  column: 0,
                ),
                LayoutElement(
                  id: 'g_E1',
                  type: LayoutElementType.seat,
                  seatCode: 'E1',
                  row: 1,
                  column: 5,
                ),
                LayoutElement(
                  id: 'ov_wc',
                  type: LayoutElementType.toilet,
                  x: 180,
                  y: 6,
                  width: 64,
                  height: 30,
                ),
              ],
            ),
          ],
        );

        expect(
          BusLayoutValidator.validateLayout(denseHybrid).isRight(),
          isTrue,
        );
        final geometry = HybridDeckGeometry.compute(
          denseHybrid.decks.single,
        ).getOrElse(() => throw StateError('invalid hybrid'));
        final expectedA1 = geometry.rectForElement(
          denseHybrid.decks.single.elements[0],
        );
        final seatMap = mapAllSeats(denseHybrid);

        // Narrow 320x640 -> scrolls horizontally and keeps A1 & E1 >= 48x48
        await pumpRendererWidget(
          tester,
          layout: denseHybrid,
          seatByCode: seatMap,
          viewportSize: const Size(320, 640),
          horizontalPadding: 24,
        );
        expect(tester.takeException(), isNull);
        final a1Narrow = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        final e1Narrow = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_E1')),
        );
        expect(a1Narrow.width, greaterThanOrEqualTo(48.0 - 0.05));
        expect(a1Narrow.height, greaterThanOrEqualTo(48.0 - 0.05));
        expect(e1Narrow.width, greaterThanOrEqualTo(48.0 - 0.05));

        // Verify shared scale invariance and 480px centering on 768x1024 and 1080x2340
        for (final tabletSize in const <Size>[
          Size(768, 1024),
          Size(1080, 2340),
        ]) {
          await pumpRendererWidget(
            tester,
            layout: denseHybrid,
            seatByCode: seatMap,
            viewportSize: tabletSize,
          );
          expect(tester.takeException(), isNull);

          final expectedScale = 480.0 / 260.0;
          final expectedOffset = (tabletSize.width - 480.0) / 2.0;

          final a1Rect = tester.getRect(
            find.byKey(const Key('seat_tile_trip1_seat_A1')),
          );
          final wcRect = tester.getRect(
            find.byWidgetPredicate(
              (Widget w) =>
                  w is BuiltInDecorElementWidget && w.element.id == 'ov_wc',
            ),
          );

          expect(
            a1Rect.left,
            closeTo(expectedOffset + expectedA1.x * expectedScale, 0.2),
          );
          expect(a1Rect.width, closeTo(expectedA1.width * expectedScale, 0.2));
          expect(
            wcRect.left,
            closeTo(expectedOffset + 180.0 * expectedScale, 0.2),
          );
          expect(
            (wcRect.left - a1Rect.left) / expectedScale,
            closeTo(180.0 - expectedA1.x, 0.1),
          );
          expectNoOverlappingSeatRects(
            tester,
            seatMap.values.map((TripSeatEntity s) => s.id),
            reason: 'dense_hybrid_${tabletSize.width}',
          );
        }
      },
    );
  });

  group('7-Viewport Matrix, Multi-Deck, Themes & EN/BN Verification', () {
    testWidgets(
      '9, 10, 12 & 13. bundled Grid, Position & Multi-Deck layouts plus Hybrid pass all 7 viewports without overflow, overlap, or theme/l10n regressions',
      (WidgetTester tester) async {
        final nonAc = nonAcLayout;
        final acBusiness = acBusinessLayout;
        final acSleeper = acSleeperLayout;

        const hybridMatrixLayout = BusLayout(
          id: 'hybrid_7viewport_matrix',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              canvasSize: LayoutCanvasSize(width: 300, height: 260),
              gridConfig: GridDeckConfig(
                rows: 3,
                columns: 4,
                columnWeights: <double>[1.0, 1.0, 0.55, 1.0],
                columnGap: 8.0,
                rowGap: 10.0,
              ),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'hm_A1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 1,
                  column: 0,
                ),
                LayoutElement(
                  id: 'hm_B1',
                  type: LayoutElementType.seat,
                  seatCode: 'B1',
                  row: 1,
                  column: 1,
                ),
                LayoutElement(
                  id: 'hm_C1',
                  type: LayoutElementType.seat,
                  seatCode: 'C1',
                  row: 1,
                  column: 3,
                ),
                LayoutElement(
                  id: 'hm_ov_wc',
                  type: LayoutElementType.toilet,
                  x: 196,
                  y: 8,
                  width: 72,
                  height: 32,
                ),
              ],
            ),
          ],
        );
        expect(
          BusLayoutValidator.validateLayout(hybridMatrixLayout).isRight(),
          isTrue,
        );

        final layouts = <BusLayout>[
          nonAc,
          acBusiness,
          acSleeper,
          hybridMatrixLayout,
        ];

        for (final viewport in sevenViewports) {
          for (final layout in layouts) {
            final seatMap = mapAllSeats(layout);
            final themeMode = viewport.size.width >= 768
                ? ThemeMode.dark
                : ThemeMode.light;
            final locale =
                viewport.size.width == 360 || viewport.size.width == 768
                ? const Locale('bn')
                : const Locale('en');

            await pumpRendererWidget(
              tester,
              layout: layout,
              seatByCode: seatMap,
              viewportSize: viewport.size,
              horizontalPadding: 16,
              selectedSeatIds: <String>{seatMap.values.first.id},
              themeMode: themeMode,
              locale: locale,
            );

            expect(
              tester.takeException(),
              isNull,
              reason: '${layout.id} threw on ${viewport.label}',
            );

            final deck0SeatIds = layout.decks.first.elements
                .where((LayoutElement e) => e.isBookable && e.seatCode != null)
                .map((LayoutElement e) => seatMap[e.seatCode!]!.id)
                .toList();
            for (final seatId in deck0SeatIds) {
              final tileSize = tester.getSize(
                find.byKey(Key('seat_tile_$seatId')),
              );
              expect(
                tileSize.width,
                greaterThanOrEqualTo(48.0 - 0.05),
                reason: '${layout.id} $seatId width on ${viewport.label}',
              );
              expect(
                tileSize.height,
                greaterThanOrEqualTo(48.0 - 0.05),
                reason: '${layout.id} $seatId height on ${viewport.label}',
              );
            }
            expectNoOverlappingSeatRects(
              tester,
              deck0SeatIds,
              reason: '${layout.id} on ${viewport.label}',
            );
          }
        }

        // Verify Multi-Deck container padding does not scale up with .w at 1080x2340 and labels/themes work.
        final sleeperSeats = mapAllSeats(acSleeper);
        var activeDeck = 0;
        await pumpRendererWidget(
          tester,
          layout: acSleeper,
          seatByCode: sleeperSeats,
          viewportSize: const Size(1080, 2340),
          themeMode: ThemeMode.dark,
          locale: const Locale('bn'),
          onDeckChanged: (int i) => activeDeck = i,
        );
        expect(find.text('নিচতলা ডেক'), findsOneWidget);
        expect(find.text('দোতলা ডেক'), findsOneWidget);
        final multiContainer = tester.widget<Container>(
          find.byWidgetPredicate(
            (Widget w) =>
                w is Container &&
                w.padding == const EdgeInsets.all(8.0) &&
                w.decoration is BoxDecoration,
          ),
        );
        expect(multiContainer.padding, const EdgeInsets.all(8.0));
        await tester.tap(
          find.byKey(const Key('seat_layout_deck_tab_deck_upper')),
        );
        await tester.pump();
        expect(activeDeck, 1);

        // Dark selected pill keeps primary highlight.
        final firstSelectedMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: find.byKey(Key('seat_tile_${sleeperSeats['A1']!.id}')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(firstSelectedMaterial.color, isNot(AppColors.white));
      },
    );

    testWidgets(
      '11. rotated Position seat remains accurately hit-testable under 480px tablet cap and centering',
      (WidgetTester tester) async {
        const rotatedTablet = BusLayout(
          id: 'rot_tablet',
          rendererKind: LayoutRendererKind.position,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.position,
              canvasSize: LayoutCanvasSize(width: 320, height: 320),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'r_A1',
                  type: LayoutElementType.sleeper,
                  seatCode: 'A1',
                  x: 80,
                  y: 120,
                  width: 100,
                  height: 60,
                  rotationDeg: 90,
                ),
              ],
            ),
          ],
        );

        final seatMap = mapAllSeats(rotatedTablet);
        final tapped = <String>[];

        await pumpRendererWidget(
          tester,
          layout: rotatedTablet,
          seatByCode: seatMap,
          viewportSize: const Size(768, 1024),
          onSeatTap: (TripSeatEntity s) => tapped.add(s.id),
        );

        // Scale = 480 / 320 = 1.5; offsetX = (768 - 480) / 2 = 144.0.
        // Center of r_A1 = (130, 150) in canvas -> (144 + 195, 225) = (339, 225).
        // Rotated 90deg -> spans x=[100..160]*1.5 + 144 = [294..384], y=[100..200]*1.5 = [150..300].
        // Top tip (339, 165) is outside unrotated y=[180..270] but inside rotated rect;
        // Left unrotated overhang (275, 225) is outside rotated rect [294..384].
        await tester.tapAt(const Offset(275, 225));
        await tester.pump();
        expect(tapped, isEmpty);

        await tester.tapAt(const Offset(339, 165));
        await tester.pump();
        expect(tapped, const <String>['trip1_seat_A1']);
      },
    );

    testWidgets(
      '14. documents honest geometry-cap exceptions when extreme skew or tiny boxes cannot safely scale to 48px',
      (WidgetTester tester) async {
        // Extreme Grid weight skew [1.0, 0.05, 1.0] bounds boost at 480px deck width
        // instead of blowing 1.0-weight seats out to 960px each.
        const extremeSkewGrid = BusLayout(
          id: 'extreme_skew',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(
                rows: 1,
                columns: 3,
                columnWeights: <double>[1.0, 0.05, 1.0],
                columnGap: 8.0,
              ),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's_A1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                ),
                LayoutElement(
                  id: 's_B1',
                  type: LayoutElementType.seat,
                  seatCode: 'B1',
                  row: 0,
                  column: 1,
                ),
                LayoutElement(
                  id: 's_C1',
                  type: LayoutElementType.seat,
                  seatCode: 'C1',
                  row: 0,
                  column: 2,
                ),
              ],
            ),
          ],
        );

        final skewMap = mapAllSeats(extremeSkewGrid);
        await pumpRendererWidget(
          tester,
          layout: extremeSkewGrid,
          seatByCode: skewMap,
          viewportSize: const Size(768, 1024),
        );
        expect(tester.takeException(), isNull);
        final narrowB1 = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_B1')),
        );
        expect(narrowB1.width, lessThan(48.0));
        expect(
          tester
              .getSize(find.byKey(const Key('seat_tile_trip1_seat_A1')))
              .width,
          lessThan(230.0),
        );

        // Ultra-tiny 16x16 canonical box caps scale boost at 2.5x (= 40x40px).
        final tinyMinWidth = DeckResponsiveSizing.computeMinRenderWidthForBoxes(
          canvasWidth: 320,
          bookableBoxes: const <({double width, double height})>[
            (width: 16, height: 16),
          ],
        );
        expect(tinyMinWidth, closeTo(320 * 2.5, 0.01));
      },
    );
  });
}
