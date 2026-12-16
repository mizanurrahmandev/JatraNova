import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';
import 'package:jatra_nova/features/booking/domain/validators/hybrid_deck_geometry.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  TripSeatEntity seatEntity(String code) {
    return TripSeatEntity(
      id: 'trip1_seat_$code',
      tripId: 'trip1',
      seatNumber: code,
      status: SeatAvailabilityStatus.available,
    );
  }

  Future<void> pumpHybrid(
    WidgetTester tester, {
    required BusLayout layout,
    required Map<String, TripSeatEntity> seatByCode,
    required Size viewportSize,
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
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (BuildContext context) =>
                    BusLayoutRendererFactory.forLayout(layout).buildLayout(
                      context,
                      BusLayoutRenderRequest(
                        layout: layout,
                        seatByCode: seatByCode,
                        selectedSeatIds: const <String>{},
                        activeDeckIndex: 0,
                        onDeckChanged: (_) {},
                        onSeatTap: (_) {},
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

  group('HybridDeckGeometry (Pure-Dart Unified Logical Geometry)', () {
    test(
      '6 & 7. computes exact weighted column widths, row heights, and spanning element rects including internal gaps',
      () {
        // canvasW = 262.0, cols = 4, weights = [1.0, 1.0, 0.5, 1.0], colGap = 8.0, rowGap = 10.0
        // sumNorm = 3.5, totalColGaps = 24 -> logicalUnitWidth = 238 / 3.5 = 68.0
        // cellAspectRatio = 1.0 -> logicalRowHeight = 68.0
        const deck = DeckLayout(
          id: 'd_geom',
          deckOrder: 0,
          renderMode: DeckRenderMode.hybrid,
          gridConfig: GridDeckConfig(
            rows: 3,
            columns: 4,
            columnWeights: <double>[1.0, 1.0, 0.5, 1.0],
            rowGap: 10.0,
            columnGap: 8.0,
            cellAspectRatio: 1.0,
          ),
          canvasSize: LayoutCanvasSize(width: 262.0, height: 240.0),
          elements: <LayoutElement>[],
        );

        final geom = HybridDeckGeometry.compute(
          deck,
        ).getOrElse(() => throw StateError('expected valid geometry'));

        expect(geom.logicalUnitWidth, closeTo(68.0, 1e-6));
        expect(geom.logicalRowHeight, closeTo(68.0, 1e-6));
        expect(geom.columnWidths[0], closeTo(68.0, 1e-6));
        expect(geom.columnWidths[2], closeTo(34.0, 1e-6));
        expect(geom.columnLefts[0], closeTo(0.0, 1e-6));
        expect(geom.columnLefts[1], closeTo(76.0, 1e-6)); // 68 + 8
        expect(geom.columnLefts[2], closeTo(152.0, 1e-6)); // 76 + 68 + 8
        expect(geom.columnLefts[3], closeTo(194.0, 1e-6)); // 152 + 34 + 8
        expect(geom.gridLogicalWidth, closeTo(262.0, 1e-6));
        expect(geom.gridLogicalHeight, closeTo(224.0, 1e-6)); // 3*68 + 20

        // Spanning 2x2 seat at (row: 1, col: 0, rowSpan: 2, colSpan: 2) includes 1 internal colGap (8) & 1 internal rowGap (10)
        const spanned = LayoutElement(
          id: 'spanned_seat',
          type: LayoutElementType.seat,
          seatCode: 'S1',
          row: 1,
          column: 0,
          rowSpan: 2,
          colSpan: 2,
        );
        final rect = geom.rectForElement(spanned);
        expect(rect.x, closeTo(0.0, 1e-6));
        expect(rect.y, closeTo(78.0, 1e-6)); // 68 + 10
        expect(rect.width, closeTo(144.0, 1e-6)); // 68 + 8 + 68
        expect(rect.height, closeTo(146.0, 1e-6)); // 68 + 10 + 68
      },
    );

    test(
      '8. rejects invalid canvas dimensions and grid geometry exceeding canvas bounds',
      () {
        const gridTooTall = DeckLayout(
          id: 'too_tall',
          deckOrder: 0,
          renderMode: DeckRenderMode.hybrid,
          gridConfig: GridDeckConfig(rows: 4, columns: 2),
          canvasSize: LayoutCanvasSize(width: 200.0, height: 250.0),
          elements: <LayoutElement>[],
        );
        // unitWidth = (200 - 8)/2 = 96, rowHeight = 96*1.02 = 97.92, gridHeight = 4*97.92 + 30 = 421.68 > 250
        expect(
          HybridDeckGeometry.compute(
            gridTooTall,
          ).fold((Failure f) => f.code, (_) => null),
          'grid_exceeds_canvas_bounds',
        );

        const gapsExceedWidth = DeckLayout(
          id: 'gaps_wide',
          deckOrder: 0,
          renderMode: DeckRenderMode.hybrid,
          gridConfig: GridDeckConfig(rows: 1, columns: 3, columnGap: 120.0),
          canvasSize: LayoutCanvasSize(width: 200.0, height: 200.0),
          elements: <LayoutElement>[],
        );
        expect(
          HybridDeckGeometry.compute(
            gapsExceedWidth,
          ).fold((Failure f) => f.code, (_) => null),
          'grid_exceeds_canvas_bounds',
        );

        const badCanvas = DeckLayout(
          id: 'bad_canvas',
          deckOrder: 0,
          renderMode: DeckRenderMode.hybrid,
          gridConfig: GridDeckConfig(rows: 1, columns: 1),
          canvasSize: LayoutCanvasSize(width: 0.0, height: 100.0),
          elements: <LayoutElement>[],
        );
        expect(
          HybridDeckGeometry.compute(
            badCanvas,
          ).fold((Failure f) => f.code, (_) => null),
          'invalid_canvas_dimensions',
        );
      },
    );
  });

  group('BusLayoutValidator Cross-Layer Collision Validation', () {
    BusLayout buildHybrid({
      required List<LayoutElement> elements,
      double canvasWidth = 200.0,
      double canvasHeight = 300.0,
      GridDeckConfig gridConfig = const GridDeckConfig(
        rows: 2,
        columns: 2,
        rowGap: 10.0,
        columnGap: 8.0,
        cellAspectRatio: 1.0,
      ),
    }) {
      // For default 2x2 on canvasWidth=200:
      // colWidths = [96, 96], colLefts = [0, 104], unitRowHeight = 96.
      // Row 0 y=[0..96], Row 1 y=[106..202].
      return BusLayout(
        id: 'hyb_collision_test',
        rendererKind: LayoutRendererKind.grid,
        coachTypeKey: 'non_ac',
        decks: <DeckLayout>[
          DeckLayout(
            id: 'd0',
            deckOrder: 0,
            renderMode: DeckRenderMode.hybrid,
            gridConfig: gridConfig,
            canvasSize: LayoutCanvasSize(
              width: canvasWidth,
              height: canvasHeight,
            ),
            elements: elements,
          ),
        ],
      );
    }

    test(
      '1, 2 & 3. accepts separated overlay, rejects center overlap and rotated OBB overlap with diagnostic IDs',
      () {
        // 1. Separated overlay below row 1 (y=220..260) -> valid
        final separated = buildHybrid(
          elements: const <LayoutElement>[
            LayoutElement(
              id: 's_A1',
              type: LayoutElementType.seat,
              seatCode: 'A1',
              row: 0,
              column: 0,
            ),
            LayoutElement(
              id: 'ov_badge',
              elementTypeKey: 'vip_banner',
              x: 20,
              y: 220,
              width: 120,
              height: 40,
            ),
          ],
        );
        expect(BusLayoutValidator.validateLayout(separated).isRight(), isTrue);

        // 2. Center overlap over seat s_A1 ([0..96]x[0..96])
        final centerOverlap = buildHybrid(
          elements: const <LayoutElement>[
            LayoutElement(
              id: 's_A1',
              type: LayoutElementType.seat,
              seatCode: 'A1',
              row: 0,
              column: 0,
            ),
            LayoutElement(
              id: 'ov_center',
              type: LayoutElementType.toilet,
              x: 30,
              y: 30,
              width: 40,
              height: 40,
            ),
          ],
        );
        final centerFailure = BusLayoutValidator.validateLayout(
          centerOverlap,
        ).fold((Failure f) => f, (_) => null);
        expect(centerFailure?.code, 'overlapping_layout_elements');
        expect(centerFailure?.debugMessage, contains('ov_center'));
        expect(centerFailure?.debugMessage, contains('s_A1'));

        // 3. Unrotated rect (y=210..240, w=30, h=90? Wait: w=20, h=90 at x=120, y=10 -> center (130, 55), unrotated x=[120..140] inside col 1 empty)
        // Seat at (row: 0, col: 0) is x=[0..96], y=[0..96].
        // Place 110x20 overlay centered at (105, 50) -> x=50? Wait: unrotated x=[98..118], y=[10..120]?
        // Better: overlay x=100, y=45, w=20, h=110? Wait: at 0 deg x=[100..120] (misses col 0 [0..96]!).
        // Rotated 90 deg around center (110, 100): becomes w=110, h=20 -> x=[55..165], y=[90..110]!
        // That penetrates col 0 [0..96] x y=[0..96] on y=[90..96] & x=[55..96]!
        // Put NO seat at (0,1), seat only at (0,0)!
        final rotatedOverlap = buildHybrid(
          elements: const <LayoutElement>[
            LayoutElement(
              id: 's_A1',
              type: LayoutElementType.seat,
              seatCode: 'A1',
              row: 0,
              column: 0,
            ),
            LayoutElement(
              id: 'ov_rot',
              type: LayoutElementType.door,
              x: 100,
              y: 45,
              width: 20,
              height: 110,
              rotationDeg: 90,
            ),
          ],
        );
        final rotFailure = BusLayoutValidator.validateLayout(
          rotatedOverlap,
        ).fold((Failure f) => f, (_) => null);
        expect(rotFailure?.code, 'overlapping_layout_elements');
        expect(rotFailure?.debugMessage, contains('ov_rot'));
        expect(rotFailure?.debugMessage, contains('s_A1'));
      },
    );

    test(
      '4, 5, 7 & 11. respects epsilon boundary touching, checks all seats vs all overlays, catches span internal gaps, and allows overlay over grid decor',
      () {
        // 4a. Exact boundary touch: seat s_A1 occupies y=[0..96]. Overlay starts at y=96.0 -> ALLOWED!
        final exactTouch = buildHybrid(
          elements: const <LayoutElement>[
            LayoutElement(
              id: 's_A1',
              type: LayoutElementType.seat,
              seatCode: 'A1',
              row: 0,
              column: 0,
            ),
            LayoutElement(
              id: 'ov_touch',
              type: LayoutElementType.aisle,
              x: 10,
              y: 96.0,
              width: 70,
              height: 10,
            ),
          ],
        );
        expect(BusLayoutValidator.validateLayout(exactTouch).isRight(), isTrue);

        // 4b. Penetrating boundary by 0.01 (> eps 1e-6) -> REJECTED!
        final penetrateBoundary = buildHybrid(
          elements: const <LayoutElement>[
            LayoutElement(
              id: 's_A1',
              type: LayoutElementType.seat,
              seatCode: 'A1',
              row: 0,
              column: 0,
            ),
            LayoutElement(
              id: 'ov_pen',
              type: LayoutElementType.aisle,
              x: 10,
              y: 95.99,
              width: 70,
              height: 10,
            ),
          ],
        );
        expect(
          BusLayoutValidator.validateLayout(
            penetrateBoundary,
          ).fold((Failure f) => f.code, (_) => null),
          'overlapping_layout_elements',
        );

        // 5. Multiple seats + multiple overlays: 2nd overlay collides with 3rd seat
        final multiCheck = buildHybrid(
          elements: const <LayoutElement>[
            LayoutElement(
              id: 's_1',
              type: LayoutElementType.seat,
              seatCode: 'A1',
              row: 0,
              column: 0,
            ),
            LayoutElement(
              id: 's_2',
              type: LayoutElementType.seat,
              seatCode: 'B1',
              row: 0,
              column: 1,
            ),
            LayoutElement(
              id: 's_3',
              type: LayoutElementType.seat,
              seatCode: 'A2',
              row: 1,
              column: 0,
            ),
            LayoutElement(
              id: 'ov_safe',
              type: LayoutElementType.door,
              x: 10,
              y: 220,
              width: 60,
              height: 30,
            ),
            LayoutElement(
              id: 'ov_bad',
              type: LayoutElementType.toilet,
              x: 20,
              y: 120,
              width: 50,
              height: 30,
            ),
          ],
        );
        final multiFailure = BusLayoutValidator.validateLayout(
          multiCheck,
        ).fold((Failure f) => f, (_) => null);
        expect(multiFailure?.code, 'overlapping_layout_elements');
        expect(multiFailure?.debugMessage, contains('ov_bad'));
        expect(multiFailure?.debugMessage, contains('s_3'));

        // 7. Col-spanned seat (row: 0, col: 0, colSpan: 2) occupies x=[0..200] including gap x=[96..104].
        // Overlay placed solely inside that internal gap x=[98..102] MUST collide!
        final spanGapOverlap = buildHybrid(
          elements: const <LayoutElement>[
            LayoutElement(
              id: 's_bench',
              type: LayoutElementType.seat,
              seatCode: 'A1',
              row: 0,
              column: 0,
              colSpan: 2,
            ),
            LayoutElement(
              id: 'ov_gap',
              type: LayoutElementType.aisle,
              x: 98,
              y: 20,
              width: 4,
              height: 40,
            ),
          ],
        );
        expect(
          BusLayoutValidator.validateLayout(
            spanGapOverlap,
          ).fold((Failure f) => f.code, (_) => null),
          'overlapping_layout_elements',
        );

        // 11. Freeform decorative overlay over a GRID DECORATIVE element (e.g. driver at (0,0)) without touching seats is allowed!
        final overGridDecor = buildHybrid(
          elements: const <LayoutElement>[
            LayoutElement(
              id: 'g_driver',
              type: LayoutElementType.driver,
              row: 0,
              column: 0,
            ),
            LayoutElement(
              id: 's_A1',
              type: LayoutElementType.seat,
              seatCode: 'A1',
              row: 1,
              column: 0,
            ),
            LayoutElement(
              id: 'ov_banner',
              elementTypeKey: 'front_badge',
              x: 10,
              y: 10,
              width: 70,
              height: 30,
            ),
          ],
        );
        expect(
          BusLayoutValidator.validateLayout(overGridDecor).isRight(),
          isTrue,
        );
      },
    );
  });

  group('HybridDeckRenderer Viewport Invariance & Geometry Consistency', () {
    testWidgets(
      '9 & 10. renderer matches HybridDeckGeometry exactly and preserves identical relative grid-to-overlay geometry across 320x640, 375x812, and 1080x2340',
      (WidgetTester tester) async {
        const layout = BusLayout(
          id: 'hyb_invariance',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'ac_business',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd_inv',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              gridConfig: GridDeckConfig(
                rows: 3,
                columns: 4,
                columnWeights: <double>[1.0, 1.0, 0.5, 1.0],
                rowGap: 10.0,
                columnGap: 8.0,
                cellAspectRatio: 1.0,
              ),
              canvasSize: LayoutCanvasSize(width: 262.0, height: 300.0),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's_A1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 1,
                  column: 0,
                ),
                LayoutElement(
                  id: 's_C1',
                  type: LayoutElementType.seat,
                  seatCode: 'C1',
                  row: 1,
                  column: 3,
                ),
                LayoutElement(
                  id: 'ov_wc',
                  type: LayoutElementType.toilet,
                  x: 170.0,
                  y: 230.0,
                  width: 72.0,
                  height: 36.0,
                ),
              ],
            ),
          ],
        );

        expect(BusLayoutValidator.validateLayout(layout).isRight(), isTrue);
        final logicalGeom = HybridDeckGeometry.compute(
          layout.decks.single,
        ).getOrElse(() => throw StateError('fail'));
        final expectedA1 = logicalGeom.rectForElement(
          layout.decks.single.elements[0],
        );

        final seatMap = <String, TripSeatEntity>{
          'A1': seatEntity('A1'),
          'C1': seatEntity('C1'),
        };

        for (final size in const <Size>[
          Size(320, 640),
          Size(375, 812),
          Size(1080, 2340),
        ]) {
          await pumpHybrid(
            tester,
            layout: layout,
            seatByCode: seatMap,
            viewportSize: size,
          );
          expect(tester.takeException(), isNull, reason: 'size=$size');

          final a1Rect = tester.getRect(
            find.byKey(const Key('seat_tile_trip1_seat_A1')),
          );
          final wcRect = tester.getRect(
            find.byWidgetPredicate(
              (Widget w) =>
                  w is BuiltInDecorElementWidget && w.element.id == 'ov_wc',
            ),
          );

          final expectedRenderWidth = size.width > 480.0 ? 480.0 : size.width;
          final expectedOffsetX = (size.width - expectedRenderWidth) / 2.0;
          final scale = expectedRenderWidth / 262.0;

          // Exact scale & horizontal centering match against pure-Dart HybridDeckGeometry
          expect(
            a1Rect.left,
            closeTo(expectedOffsetX + expectedA1.x * scale, 0.05),
          );
          expect(a1Rect.top, closeTo(expectedA1.y * scale, 0.05));
          expect(a1Rect.width, closeTo(expectedA1.width * scale, 0.05));
          expect(a1Rect.height, closeTo(expectedA1.height * scale, 0.05));

          // Relative ratios invariant across 320, 375, and 1080 viewports
          expect(
            wcRect.width / a1Rect.width,
            closeTo(72.0 / expectedA1.width, 1e-3),
          );
          expect(
            (wcRect.top - a1Rect.top) / a1Rect.width,
            closeTo((230.0 - expectedA1.y) / expectedA1.width, 1e-3),
          );
          expect(
            (wcRect.left - a1Rect.left) / a1Rect.width,
            closeTo((170.0 - expectedA1.x) / expectedA1.width, 1e-3),
          );
        }
      },
    );
  });
}
