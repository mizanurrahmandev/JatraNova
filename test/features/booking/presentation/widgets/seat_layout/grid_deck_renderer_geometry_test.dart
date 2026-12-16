import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/data/parsers/bus_layout_json_parser.dart';
import 'package:jatra_nova/features/booking/data/services/bundled_layout_asset_loader.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  Future<void> pumpLayout(
    WidgetTester tester, {
    required BusLayout layout,
    required Map<String, TripSeatEntity> seatByCode,
    ValueChanged<TripSeatEntity>? onSeatTap,
    Size viewportSize = const Size(375, 812),
    double horizontalPadding = 0,
    Locale locale = const Locale('en'),
    ThemeMode themeMode = ThemeMode.light,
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
                        selectedSeatIds: const <String>{},
                        activeDeckIndex: 0,
                        onDeckChanged: (_) {},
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

  String? validationCode(BusLayout layout) {
    return BusLayoutValidator.validateLayout(
      layout,
    ).fold((Failure f) => f.code, (_) => null);
  }

  group('BusLayoutValidator — Layout-1C.3 Grid Geometry Rules', () {
    test(
      'rejects overlapping spans (both declaration orders) and out-of-bounds or non-positive spans',
      () {
        const overlapSpanFirst = BusLayout(
          id: 'overlap_span_first',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(rows: 3, columns: 3),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'stairs_block',
                  type: LayoutElementType.stairs,
                  row: 0,
                  column: 0,
                  rowSpan: 2,
                  colSpan: 2,
                ),
                LayoutElement(
                  id: 'seat_inside_span',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 1,
                  column: 1,
                ),
              ],
            ),
          ],
        );
        expect(validationCode(overlapSpanFirst), 'overlapping_layout_elements');

        const overlapSingleFirst = BusLayout(
          id: 'overlap_single_first',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(rows: 3, columns: 3),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'seat_inside_span',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 1,
                  column: 1,
                ),
                LayoutElement(
                  id: 'stairs_block',
                  type: LayoutElementType.stairs,
                  row: 0,
                  column: 0,
                  rowSpan: 2,
                  colSpan: 2,
                ),
              ],
            ),
          ],
        );
        expect(
          validationCode(overlapSingleFirst),
          'overlapping_layout_elements',
        );

        const outOfBoundsRowSpan = BusLayout(
          id: 'oob_row_span',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(rows: 3, columns: 3),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 2,
                  column: 0,
                  rowSpan: 2,
                ),
              ],
            ),
          ],
        );
        expect(validationCode(outOfBoundsRowSpan), 'invalid_grid_coordinates');

        const outOfBoundsColSpan = BusLayout(
          id: 'oob_col_span',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(rows: 3, columns: 3),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 2,
                  colSpan: 2,
                ),
              ],
            ),
          ],
        );
        expect(validationCode(outOfBoundsColSpan), 'invalid_grid_coordinates');

        const nonPositiveSpan = BusLayout(
          id: 'zero_span',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(rows: 2, columns: 2),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                  rowSpan: 0,
                ),
              ],
            ),
          ],
        );
        expect(validationCode(nonPositiveSpan), 'invalid_grid_span');
      },
    );

    test(
      'rejects wrong columnWeights count and zero, negative, or non-finite weights',
      () {
        BusLayout layoutWithWeights(List<double> weights) {
          return BusLayout(
            id: 'weights_test',
            rendererKind: LayoutRendererKind.grid,
            coachTypeKey: 'non_ac',
            decks: <DeckLayout>[
              DeckLayout(
                id: 'd0',
                deckOrder: 0,
                renderMode: DeckRenderMode.grid,
                gridConfig: GridDeckConfig(
                  rows: 2,
                  columns: 3,
                  columnWeights: weights,
                ),
                elements: const <LayoutElement>[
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
        }

        expect(
          validationCode(layoutWithWeights(const <double>[1.0, 1.0])),
          'invalid_grid_column_weights',
        );
        expect(
          validationCode(layoutWithWeights(const <double>[1.0, 1.0, 1.0, 1.0])),
          'invalid_grid_column_weights',
        );
        expect(
          validationCode(layoutWithWeights(const <double>[1.0, 0.0, 1.0])),
          'invalid_grid_column_weights',
        );
        expect(
          validationCode(layoutWithWeights(const <double>[1.0, -0.5, 1.0])),
          'invalid_grid_column_weights',
        );
        expect(
          validationCode(
            layoutWithWeights(const <double>[1.0, double.nan, 1.0]),
          ),
          'invalid_grid_column_weights',
        );
        expect(
          validationCode(
            layoutWithWeights(const <double>[1.0, double.infinity, 1.0]),
          ),
          'invalid_grid_column_weights',
        );
        expect(
          validationCode(layoutWithWeights(const <double>[1.0, 0.5, 1.0])),
          isNull,
        );
      },
    );

    test(
      'rejects negative/non-finite gaps and zero/negative/non-finite cellAspectRatio',
      () {
        BusLayout layoutWithGridConfig(GridDeckConfig config) {
          return BusLayout(
            id: 'cfg_test',
            rendererKind: LayoutRendererKind.grid,
            coachTypeKey: 'non_ac',
            decks: <DeckLayout>[
              DeckLayout(
                id: 'd0',
                deckOrder: 0,
                renderMode: DeckRenderMode.grid,
                gridConfig: config,
                elements: const <LayoutElement>[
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
        }

        expect(
          validationCode(
            layoutWithGridConfig(
              const GridDeckConfig(rows: 2, columns: 2, rowGap: -1.0),
            ),
          ),
          'invalid_grid_gaps',
        );
        expect(
          validationCode(
            layoutWithGridConfig(
              const GridDeckConfig(rows: 2, columns: 2, columnGap: -0.5),
            ),
          ),
          'invalid_grid_gaps',
        );
        expect(
          validationCode(
            layoutWithGridConfig(
              const GridDeckConfig(rows: 2, columns: 2, rowGap: double.nan),
            ),
          ),
          'invalid_grid_gaps',
        );
        expect(
          validationCode(
            layoutWithGridConfig(
              const GridDeckConfig(
                rows: 2,
                columns: 2,
                columnGap: double.infinity,
              ),
            ),
          ),
          'invalid_grid_gaps',
        );
        expect(
          validationCode(
            layoutWithGridConfig(
              const GridDeckConfig(
                rows: 2,
                columns: 2,
                rowGap: 0.0,
                columnGap: 0.0,
              ),
            ),
          ),
          isNull,
        );

        expect(
          validationCode(
            layoutWithGridConfig(
              const GridDeckConfig(rows: 2, columns: 2, cellAspectRatio: 0.0),
            ),
          ),
          'invalid_cell_aspect_ratio',
        );
        expect(
          validationCode(
            layoutWithGridConfig(
              const GridDeckConfig(rows: 2, columns: 2, cellAspectRatio: -1.2),
            ),
          ),
          'invalid_cell_aspect_ratio',
        );
        expect(
          validationCode(
            layoutWithGridConfig(
              const GridDeckConfig(
                rows: 2,
                columns: 2,
                cellAspectRatio: double.nan,
              ),
            ),
          ),
          'invalid_cell_aspect_ratio',
        );
        expect(
          validationCode(
            layoutWithGridConfig(
              const GridDeckConfig(
                rows: 2,
                columns: 2,
                cellAspectRatio: double.infinity,
              ),
            ),
          ),
          'invalid_cell_aspect_ratio',
        );
      },
    );
  });

  group('GridDeckRenderer — Spans, Weights, Gaps, Aspect Ratio & Regression', () {
    testWidgets(
      '1-4. renders 1x1, colSpan, rowSpan, and combined 2x2 spans with exact internal gap math regardless of element order',
      (WidgetTester tester) async {
        // Deliberately unsorted deck.elements to verify deterministic placement.
        const layout = BusLayout(
          id: 'spanned_layout',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'ac_business',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(
                rows: 4,
                columns: 4,
                rowGap: 12.0,
                columnGap: 6.0,
                cellAspectRatio: 1.0,
              ),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'el_stairs',
                  type: LayoutElementType.stairs,
                  row: 1,
                  column: 2,
                  rowSpan: 2,
                  colSpan: 2,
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
                  id: 's_C1',
                  type: LayoutElementType.seat,
                  seatCode: 'C1',
                  row: 2,
                  column: 0,
                  rowSpan: 2,
                ),
                LayoutElement(
                  id: 'el_driver',
                  type: LayoutElementType.driver,
                  row: 0,
                  column: 2,
                  colSpan: 2,
                ),
                LayoutElement(
                  id: 'el_door',
                  type: LayoutElementType.door,
                  row: 0,
                  column: 0,
                ),
              ],
            ),
          ],
        );

        final seatMap = <String, TripSeatEntity>{
          'A1': seatEntity('A1'),
          'B1': seatEntity('B1'),
          'C1': seatEntity('C1'),
        };
        final tapped = <String>[];

        await pumpLayout(
          tester,
          layout: layout,
          seatByCode: seatMap,
          onSeatTap: (TripSeatEntity s) => tapped.add(s.id),
          viewportSize: const Size(500, 800),
        );

        final a1Rect = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        final b1Rect = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_B1')),
        );
        final c1Rect = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_C1')),
        );
        final driverRect = tester.getRect(
          find.byWidgetPredicate(
            (Widget w) =>
                w is BuiltInDecorElementWidget && w.element.id == 'el_driver',
          ),
        );
        final stairsRect = tester.getRect(
          find.byWidgetPredicate(
            (Widget w) =>
                w is BuiltInDecorElementWidget && w.element.id == 'el_stairs',
          ),
        );

        // 1x1 cell reference dimensions (500 wide -> clamped unitWidth = 68.0, ratio 1.0 -> 68x68).
        expect(a1Rect.width, closeTo(68.0, 0.01));
        expect(a1Rect.height, closeTo(68.0, 0.01));
        expect(b1Rect.left - a1Rect.right, closeTo(6.0, 0.01));

        // colSpan = 2 driver occupies 2 columns + 1 internal columnGap (6.0).
        expect(driverRect.width, closeTo(68.0 * 2 + 6.0, 0.01));
        expect(driverRect.height, closeTo(68.0, 0.01));

        // rowSpan = 2 seat C1 occupies 2 rows + 1 internal rowGap (12.0), clickable & non-overlapping.
        expect(c1Rect.width, closeTo(68.0, 0.01));
        expect(c1Rect.height, closeTo(68.0 * 2 + 12.0, 0.01));
        expect(c1Rect.top - a1Rect.bottom, closeTo(12.0, 0.01));

        // 2x2 combined stairs occupies 2 cols + colGap and 2 rows + rowGap cleanly beside B1.
        expect(stairsRect.width, closeTo(68.0 * 2 + 6.0, 0.01));
        expect(stairsRect.height, closeTo(68.0 * 2 + 12.0, 0.01));
        expect(stairsRect.left - b1Rect.right, closeTo(6.0, 0.01));
        expect(stairsRect.top, closeTo(a1Rect.top, 0.01));

        // Decorative spanned elements remain non-interactive while spanned seat C1 triggers tap.
        await tester.tap(
          find.byWidgetPredicate(
            (Widget w) =>
                w is BuiltInDecorElementWidget && w.element.id == 'el_driver',
          ),
        );
        await tester.tap(
          find.byWidgetPredicate(
            (Widget w) =>
                w is BuiltInDecorElementWidget && w.element.id == 'el_stairs',
          ),
        );
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_C1')));
        await tester.pump();
        expect(tapped, const <String>['trip1_seat_C1']);
      },
    );

    testWidgets(
      '7-9. columnWeights control relative widths, equal/missing weights produce equal widths, and scaled weights match',
      (WidgetTester tester) async {
        BusLayout buildWeightedLayout(List<double> weights) {
          return BusLayout(
            id: 'weighted',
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
                  columnWeights: weights,
                  columnGap: 8.0,
                ),
                elements: const <LayoutElement>[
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
        }

        final seatMap = <String, TripSeatEntity>{
          'A1': seatEntity('A1'),
          'B1': seatEntity('B1'),
          'C1': seatEntity('C1'),
        };

        // Missing weights -> equal width
        await pumpLayout(
          tester,
          layout: buildWeightedLayout(const <double>[]),
          seatByCode: seatMap,
          viewportSize: const Size(375, 812),
        );
        final missingA = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        final missingB = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_B1')),
        );
        expect(missingA.width, closeTo(missingB.width, 0.01));

        // Explicit equal weights [3.0, 3.0, 3.0] -> exact same width as missing
        await pumpLayout(
          tester,
          layout: buildWeightedLayout(const <double>[3.0, 3.0, 3.0]),
          seatByCode: seatMap,
          viewportSize: const Size(375, 812),
        );
        final equalA = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        expect(equalA.width, closeTo(missingA.width, 0.01));

        // Unequal weights [1.0, 0.5, 2.0]
        await pumpLayout(
          tester,
          layout: buildWeightedLayout(const <double>[1.0, 0.5, 2.0]),
          seatByCode: seatMap,
          viewportSize: const Size(375, 812),
        );
        final uA = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        final uB = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_B1')),
        );
        final uC = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_C1')),
        );
        expect(uA.width / uB.width, closeTo(2.0, 0.01));
        expect(uC.width / uA.width, closeTo(2.0, 0.01));

        // Scale-invariant [2.0, 1.0, 4.0] produces identical sizes
        await pumpLayout(
          tester,
          layout: buildWeightedLayout(const <double>[2.0, 1.0, 4.0]),
          seatByCode: seatMap,
          viewportSize: const Size(375, 812),
        );
        final sA = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        final sC = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_C1')),
        );
        expect(sA.width, closeTo(uA.width, 0.01));
        expect(sC.width, closeTo(uC.width, 0.01));
      },
    );

    testWidgets(
      '12-16. horizontal/vertical gaps apply independently, defaults hold when omitted, and cellAspectRatio (width/height) controls height',
      (WidgetTester tester) async {
        BusLayout buildGapAspectLayout({
          double rowGap = 10.0,
          double columnGap = 8.0,
          double? cellAspectRatio,
        }) {
          return BusLayout(
            id: 'gap_aspect',
            rendererKind: LayoutRendererKind.grid,
            coachTypeKey: 'non_ac',
            decks: <DeckLayout>[
              DeckLayout(
                id: 'd0',
                deckOrder: 0,
                renderMode: DeckRenderMode.grid,
                gridConfig: GridDeckConfig(
                  rows: 2,
                  columns: 2,
                  rowGap: rowGap,
                  columnGap: columnGap,
                  cellAspectRatio: cellAspectRatio,
                ),
                elements: const <LayoutElement>[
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
                    id: 's_A2',
                    type: LayoutElementType.seat,
                    seatCode: 'A2',
                    row: 1,
                    column: 0,
                  ),
                ],
              ),
            ],
          );
        }

        final seatMap = <String, TripSeatEntity>{
          'A1': seatEntity('A1'),
          'B1': seatEntity('B1'),
          'A2': seatEntity('A2'),
        };

        // Defaults: rowGap = 10.0, columnGap = 8.0, cellAspectRatio = null -> tileHeight = tileWidth * 1.02
        await pumpLayout(
          tester,
          layout: buildGapAspectLayout(),
          seatByCode: seatMap,
          viewportSize: const Size(375, 812),
        );
        final defA1 = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        final defB1 = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_B1')),
        );
        final defA2 = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_A2')),
        );
        expect(defB1.left - defA1.right, closeTo(8.0, 0.01));
        expect(defA2.top - defA1.bottom, closeTo(10.0, 0.01));
        expect(defA1.width, closeTo(68.0, 0.01));
        expect(defA1.height, closeTo(68.0 * 1.02, 0.01));

        // Independent custom gaps: columnGap = 20.0, rowGap = 4.0
        await pumpLayout(
          tester,
          layout: buildGapAspectLayout(rowGap: 4.0, columnGap: 20.0),
          seatByCode: seatMap,
          viewportSize: const Size(375, 812),
        );
        final custA1 = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        final custB1 = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_B1')),
        );
        final custA2 = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_A2')),
        );
        expect(custB1.left - custA1.right, closeTo(20.0, 0.01));
        expect(custA2.top - custA1.bottom, closeTo(4.0, 0.01));
        expect(custA1.height, closeTo(defA1.height, 0.01));

        // cellAspectRatio = 2.0 -> width / height = 2.0 (68.0 x 34.0)
        await pumpLayout(
          tester,
          layout: buildGapAspectLayout(cellAspectRatio: 2.0),
          seatByCode: seatMap,
          viewportSize: const Size(375, 812),
        );
        final wideTile = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        expect(wideTile.width / wideTile.height, closeTo(2.0, 0.01));

        // cellAspectRatio = 0.5 -> width / height = 0.5 (68.0 x 136.0)
        await pumpLayout(
          tester,
          layout: buildGapAspectLayout(cellAspectRatio: 0.5),
          seatByCode: seatMap,
          viewportSize: const Size(375, 812),
        );
        final tallTile = tester.getSize(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        expect(tallTile.width / tallTile.height, closeTo(0.5, 0.01));
      },
    );

    testWidgets(
      '21 & 22. bundled JSON layouts and dense spanned grids render without overflow at 320x640, 375x812, and 1080x2340',
      (WidgetTester tester) async {
        const cols = <String>['A', 'B', 'C', 'D'];
        final demoSeatMap = <String, TripSeatEntity>{
          for (var i = 0; i < 16; i++)
            '${cols[i % 4]}${(i ~/ 4) + 1}': seatEntity(
              '${cols[i % 4]}${(i ~/ 4) + 1}',
            ),
        };

        // Bundled Non-AC 2+2 and AC Business 2+1 validate and render with narrower aisle column.
        final loader = BundledLayoutAssetLoader(assetBundle: rootBundle);
        for (final coachType in const <String>[
          'non_ac',
          'ac_business',
          'ac_sleeper',
        ]) {
          final loaded = await loader.loadForCoachType(coachType);
          expect(loaded.isRight(), isTrue);
          final layout = loaded.getOrElse(() => throw StateError('fail'));
          expect(BusLayoutValidator.validateLayout(layout).isRight(), isTrue);

          for (final size in const <Size>[
            Size(320, 640),
            Size(375, 812),
            Size(1080, 2340),
          ]) {
            await pumpLayout(
              tester,
              layout: layout,
              seatByCode: demoSeatMap,
              viewportSize: size,
              horizontalPadding: 24,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '$coachType at $size',
            );
          }
        }

        // Verify bundled Non-AC column_weights renders aisle narrower than seat columns.
        final nonAcLayout = (await loader.loadForCoachType(
          'non_ac',
        )).getOrElse(() => throw StateError('fail'));
        await pumpLayout(
          tester,
          layout: nonAcLayout,
          seatByCode: demoSeatMap,
          viewportSize: const Size(375, 812),
          horizontalPadding: 24,
        );
        final a1Width = tester
            .getSize(find.byKey(const Key('seat_tile_trip1_seat_A1')))
            .width;
        final b1Rect = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_B1')),
        );
        final c1Rect = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_C1')),
        );
        final aisleColumnSpan = (c1Rect.left - b1Rect.right) - 16.0;
        expect(aisleColumnSpan / a1Width, closeTo(0.55, 0.02));

        // Verify parsed JSON layout with unknown decor + 7 columns renders without overflow across all 3 sizes.
        final denseParsed = BusLayoutJsonParser.parseJsonString('''
        {
          "schema_version": 1,
          "layout_id": "dense_custom_7col",
          "coach_type_key": "ac_business",
          "renderer_kind": "grid",
          "decks": [
            {
              "id": "d_dense",
              "deck_order": 0,
              "render_mode": "grid",
              "grid_config": {
                "rows": 3,
                "columns": 7,
                "column_weights": [1.0, 1.0, 1.0, 0.5, 1.0, 1.0, 1.0],
                "row_gap": 10.0,
                "column_gap": 6.0,
                "cell_aspect_ratio": 0.9
              },
              "elements": [
                { "id": "lounge", "type": "coffee_bar", "row": 0, "column": 0, "col_span": 3 },
                { "id": "drv", "type": "driver", "row": 0, "column": 5, "col_span": 2 },
                { "id": "s1", "type": "seat", "seat_code": "A1", "row": 1, "column": 0 },
                { "id": "s2", "type": "seat", "seat_code": "B1", "row": 1, "column": 6 }
              ]
            }
          ]
        }
        ''').getOrElse(() => throw StateError('dense parse fail'));

        expect(
          BusLayoutValidator.validateLayout(denseParsed).isRight(),
          isTrue,
        );
        for (final size in const <Size>[
          Size(320, 640),
          Size(375, 812),
          Size(1080, 2340),
        ]) {
          await pumpLayout(
            tester,
            layout: denseParsed,
            seatByCode: <String, TripSeatEntity>{
              'A1': seatEntity('A1'),
              'B1': seatEntity('B1'),
            },
            viewportSize: size,
            horizontalPadding: 24,
          );
          expect(tester.takeException(), isNull, reason: 'dense at $size');
          expect(
            find.byKey(const Key('seat_layout_decor_lounge')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('seat_tile_trip1_seat_A1')),
            findsOneWidget,
          );
        }
      },
    );
  });
}
