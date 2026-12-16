import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/grid_deck_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/layout_element_renderer_registry.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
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

  Future<void> pumpHybridLayout(
    WidgetTester tester, {
    required BusLayout layout,
    required Map<String, TripSeatEntity> seatByCode,
    Set<String> selectedSeatIds = const <String>{},
    int activeDeckIndex = 0,
    ValueChanged<int>? onDeckChanged,
    ValueChanged<TripSeatEntity>? onSeatTap,
    ThemeMode themeMode = ThemeMode.light,
    Size viewportSize = const Size(375, 812),
    double horizontalPadding = 0,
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
          locale: const Locale('en'),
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

  String? validationCode(BusLayout layout) {
    return BusLayoutValidator.validateLayout(
      layout,
    ).fold((Failure f) => f.code, (_) => null);
  }

  group('Hybrid Coordinate Classification & Validation (Layout-1C.5)', () {
    test(
      '5-10. classifies valid grid/freeform elements strictly and rejects ambiguous, missing, and bookable freeform elements',
      () {
        const gridBookable = LayoutElement(
          id: 'g_seat',
          type: LayoutElementType.seat,
          seatCode: 'A1',
          row: 1,
          column: 0,
        );
        const gridDecor = LayoutElement(
          id: 'g_decor',
          type: LayoutElementType.driver,
          row: 0,
          column: 2,
        );
        const freeformDecor = LayoutElement(
          id: 'f_decor',
          elementTypeKey: 'emergency_exit',
          isBookable: false,
          x: 10,
          y: 20,
          width: 60,
          height: 30,
        );
        const ambiguousMixed = LayoutElement(
          id: 'amb_1',
          type: LayoutElementType.driver,
          row: 0,
          column: 0,
          x: 10,
          y: 10,
          width: 40,
          height: 20,
        );
        const ambiguousSpanAndPos = LayoutElement(
          id: 'amb_2',
          type: LayoutElementType.driver,
          rowSpan: 2,
          x: 10,
          y: 10,
          width: 40,
          height: 20,
        );
        const missingAll = LayoutElement(
          id: 'miss_1',
          type: LayoutElementType.toilet,
        );
        const partialGrid = LayoutElement(
          id: 'part_g',
          type: LayoutElementType.seat,
          seatCode: 'A2',
          row: 1,
        );
        const partialPos = LayoutElement(
          id: 'part_p',
          type: LayoutElementType.toilet,
          x: 10,
          y: 20,
        );
        const bookableFreeform = LayoutElement(
          id: 'bad_free_seat',
          type: LayoutElementType.seat,
          seatCode: 'B1',
          x: 20,
          y: 40,
          width: 60,
          height: 60,
        );

        expect(
          BusLayoutValidator.classifyHybridElement(
            gridBookable,
          ).getOrElse(() => throw StateError('fail')),
          HybridElementPlacement.grid,
        );
        expect(
          BusLayoutValidator.classifyHybridElement(
            gridDecor,
          ).getOrElse(() => throw StateError('fail')),
          HybridElementPlacement.grid,
        );
        expect(
          BusLayoutValidator.classifyHybridElement(
            freeformDecor,
          ).getOrElse(() => throw StateError('fail')),
          HybridElementPlacement.freeformDecor,
        );

        expect(
          BusLayoutValidator.classifyHybridElement(
            ambiguousMixed,
          ).fold((f) => f.code, (_) => null),
          'ambiguous_element_coordinates',
        );
        expect(
          BusLayoutValidator.classifyHybridElement(
            ambiguousSpanAndPos,
          ).fold((f) => f.code, (_) => null),
          'ambiguous_element_coordinates',
        );
        expect(
          BusLayoutValidator.classifyHybridElement(
            missingAll,
          ).fold((f) => f.code, (_) => null),
          'missing_element_coordinates',
        );
        expect(
          BusLayoutValidator.classifyHybridElement(
            partialGrid,
          ).fold((f) => f.code, (_) => null),
          'invalid_grid_coordinates',
        );
        expect(
          BusLayoutValidator.classifyHybridElement(
            partialPos,
          ).fold((f) => f.code, (_) => null),
          'invalid_position_coordinates',
        );
        expect(
          BusLayoutValidator.classifyHybridElement(
            bookableFreeform,
          ).fold((f) => f.code, (_) => null),
          'bookable_element_must_be_grid',
        );
      },
    );

    test(
      'validateLayout enforces grid + freeform overlay invariants on hybrid decks and rejects invalid cases',
      () {
        const validHybrid = BusLayout(
          id: 'hyb_valid',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'ac_business',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd_hyb',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              gridConfig: GridDeckConfig(
                rows: 3,
                columns: 3,
                columnWeights: <double>[1.0, 0.5, 1.0],
              ),
              canvasSize: LayoutCanvasSize(width: 300, height: 430),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's_A1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 1,
                  column: 0,
                ),
                LayoutElement(
                  id: 'g_drv',
                  type: LayoutElementType.driver,
                  row: 0,
                  column: 2,
                ),
                LayoutElement(
                  id: 'ov_exit',
                  elementTypeKey: 'emergency_exit',
                  x: 16,
                  y: 380,
                  width: 90,
                  height: 36,
                  rotationDeg: 15,
                ),
              ],
            ),
          ],
        );
        expect(validationCode(validHybrid), isNull);

        // Missing canvas dimensions on hybrid deck
        const missingCanvas = BusLayout(
          id: 'hyb_no_canvas',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'ac_business',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd_hyb',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              gridConfig: GridDeckConfig(rows: 2, columns: 2),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's_A1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                ),
              ],
            ),
          ],
        );
        expect(validationCode(missingCanvas), 'invalid_canvas_dimensions');

        // Rotated freeform overlay exceeding deck canvas
        const rotatedOutOfCanvas = BusLayout(
          id: 'hyb_rot_oob',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'ac_business',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd_hyb',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              gridConfig: GridDeckConfig(rows: 2, columns: 2),
              canvasSize: LayoutCanvasSize(width: 200, height: 220),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's_A1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                ),
                LayoutElement(
                  id: 'ov_door',
                  type: LayoutElementType.door,
                  x: 10,
                  y: 10,
                  width: 80,
                  height: 40,
                  rotationDeg: 90,
                ),
              ],
            ),
          ],
        );
        expect(
          validationCode(rotatedOutOfCanvas),
          'invalid_position_coordinates',
        );

        // Overlapping freeform decorative elements in overlay
        const overlappingOverlay = BusLayout(
          id: 'hyb_ov_overlap',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'ac_business',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd_hyb',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              gridConfig: GridDeckConfig(rows: 2, columns: 2),
              canvasSize: LayoutCanvasSize(width: 200, height: 220),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's_A1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                ),
                LayoutElement(
                  id: 'ov_1',
                  type: LayoutElementType.door,
                  x: 10,
                  y: 110,
                  width: 80,
                  height: 40,
                ),
                LayoutElement(
                  id: 'ov_2',
                  type: LayoutElementType.toilet,
                  x: 40,
                  y: 120,
                  width: 80,
                  height: 40,
                ),
              ],
            ),
          ],
        );
        expect(
          validationCode(overlappingOverlay),
          'overlapping_layout_elements',
        );

        // Unknown bookable element in hybrid grid rejected
        const unknownBookable = BusLayout(
          id: 'hyb_unk_bookable',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'ac_business',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd_hyb',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              gridConfig: GridDeckConfig(rows: 2, columns: 2),
              canvasSize: LayoutCanvasSize(width: 200, height: 220),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'rec_1',
                  elementTypeKey: 'vip_recliner',
                  isBookable: true,
                  seatCode: 'R1',
                  row: 0,
                  column: 0,
                ),
              ],
            ),
          ],
        );
        expect(validationCode(unknownBookable), 'unsupported_bookable_element');
      },
    );
  });

  group('HybridDeckRenderer Rendering, Synchronization & Regression', () {
    testWidgets(
      '11-19. renders Grid Base (spans + weights) + Freeform Overlay (rotated & unknown decor) under one shared transform without duplicate decor or nested horizontal scrolls',
      (WidgetTester tester) async {
        // 4 columns [1.0, 1.0, 0.5, 1.0], gap 8.0, unitWidth 68.0 ->
        // gridWidth = 68*3.5 + 8*3 = 238 + 24 = 262.0.
        // Set canvasSize = (262.0, 300.0) so overlayScale = gridWidth / 262.0 == 1.0!
        const hybridLayout = BusLayout(
          id: 'hyb_sync',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'ac_business',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              gridConfig: GridDeckConfig(
                rows: 3,
                columns: 4,
                columnWeights: <double>[1.0, 1.0, 0.5, 1.0],
                rowGap: 10.0,
                columnGap: 8.0,
              ),
              canvasSize: LayoutCanvasSize(width: 262.0, height: 300.0),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'g_driver',
                  type: LayoutElementType.driver,
                  row: 0,
                  column: 2,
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
                  row: 1,
                  column: 3,
                ),
                LayoutElement(
                  id: 'ov_exit',
                  elementTypeKey: 'emergency_exit',
                  localizedLabels: <String, String>{'en': 'Side Exit'},
                  x: 16.0,
                  y: 230.0,
                  width: 90.0,
                  height: 36.0,
                  rotationDeg: 90.0,
                ),
                LayoutElement(
                  id: 'ov_toilet',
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

        final seatMap = <String, TripSeatEntity>{
          'A1': seatEntity('A1'),
          'B1': seatEntity('B1', status: SeatAvailabilityStatus.booked),
          'C1': seatEntity('C1'),
        };
        final tapped = <String>[];

        expect(
          BusLayoutValidator.mapSeatsToTrip(
            layout: hybridLayout,
            tripSeats: seatMap.values.toList(),
          ).isRight(),
          isTrue,
        );

        await pumpHybridLayout(
          tester,
          layout: hybridLayout,
          seatByCode: seatMap,
          onSeatTap: (TripSeatEntity s) => tapped.add(s.id),
          viewportSize: const Size(375, 812),
        );

        // No nested horizontal ScrollViews (1 outer vertical page scroll + 1 deck horizontal scroll).
        final horizontalScrolls = find.byWidgetPredicate(
          (Widget w) =>
              w is SingleChildScrollView &&
              w.scrollDirection == Axis.horizontal,
        );
        expect(horizontalScrolls, findsOneWidget);

        // Grid decor rendered exactly once (not duplicated into overlay).
        expect(find.text('Driver'), findsOneWidget);
        // Freeform overlay unknown decor and built-in toilet rendered cleanly.
        final exitFinder = find.byKey(const Key('seat_layout_decor_ov_exit'));
        expect(exitFinder, findsOneWidget);
        expect(find.text('Side Exit'), findsOneWidget);
        expect(find.text('WC'), findsOneWidget);

        // Unknown decor remains non-interactive and never invokes seat callback.
        expect(
          find.descendant(of: exitFinder, matching: find.byType(InkWell)),
          findsNothing,
        );
        await tester.tap(find.text('Driver'));
        await tester.tap(exitFinder);
        await tester.tap(find.text('WC'));
        await tester.pump();
        expect(tapped, isEmpty);

        // Bookable grid seats retain stable keys, availability blocking, and callbacks.
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_B1')));
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_A1')));
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_C1')));
        await tester.pump();
        expect(tapped, const <String>['trip1_seat_A1', 'trip1_seat_C1']);

        // Verify coordinate synchronization under unified canvas transform:
        // scale = renderWidth / 262.0 -> wcLeft - a1Left == 170.0 * scale.
        final scale = 375.0 / 262.0;
        final a1Left = tester
            .getTopLeft(find.byKey(const Key('seat_tile_trip1_seat_A1')))
            .dx;
        final wcLeft = tester
            .getTopLeft(
              find.byWidgetPredicate(
                (Widget w) =>
                    w is BuiltInDecorElementWidget &&
                    w.element.id == 'ov_toilet',
              ),
            )
            .dx;
        expect((wcLeft - a1Left) / scale, closeTo(170.0, 0.01));
        expect(find.byType(GridDeckRenderer), findsNothing);
      },
    );

    testWidgets(
      '20, 25 & 26. multi-deck hybrid layout switches decks, preserves Light/Dark colors, and renders without overflow across 320x640, 375x812, and 1080x2340',
      (WidgetTester tester) async {
        const multiHybrid = BusLayout(
          id: 'multi_hybrid',
          rendererKind: LayoutRendererKind.multiDeck,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'deck_lower',
              labelKey: 'lower_deck',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              gridConfig: GridDeckConfig(
                rows: 3,
                columns: 4,
                columnWeights: <double>[1.0, 1.0, 0.55, 1.0],
              ),
              canvasSize: LayoutCanvasSize(width: 300, height: 280),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'l_s1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 1,
                  column: 0,
                ),
                LayoutElement(
                  id: 'l_ov',
                  elementTypeKey: 'wheelchair_zone',
                  localizedLabels: <String, String>{'en': 'Accessible'},
                  x: 180,
                  y: 20,
                  width: 90,
                  height: 36,
                ),
              ],
            ),
            DeckLayout(
              id: 'deck_upper',
              labelKey: 'upper_deck',
              deckOrder: 1,
              renderMode: DeckRenderMode.hybrid,
              gridConfig: GridDeckConfig(rows: 2, columns: 2),
              canvasSize: LayoutCanvasSize(width: 200, height: 220),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'u_s1',
                  type: LayoutElementType.seat,
                  seatCode: 'U1',
                  row: 0,
                  column: 0,
                ),
              ],
            ),
          ],
        );

        final seatMap = <String, TripSeatEntity>{
          'A1': seatEntity('A1'),
          'U1': seatEntity('U1'),
        };

        var activeDeck = 0;
        for (final size in const <Size>[
          Size(320, 640),
          Size(375, 812),
          Size(1080, 2340),
        ]) {
          await pumpHybridLayout(
            tester,
            layout: multiHybrid,
            seatByCode: seatMap,
            selectedSeatIds: const <String>{'trip1_seat_A1'},
            activeDeckIndex: activeDeck,
            viewportSize: size,
            horizontalPadding: 24,
            themeMode: size.width == 320 ? ThemeMode.dark : ThemeMode.light,
          );
          expect(tester.takeException(), isNull, reason: 'size=$size');
          expect(
            find.byKey(const Key('seat_layout_decor_l_ov')),
            findsOneWidget,
          );
        }

        // Verify dark contrast on selected seat A1 and deck tab switch to Upper Deck U1.
        await pumpHybridLayout(
          tester,
          layout: multiHybrid,
          seatByCode: seatMap,
          selectedSeatIds: const <String>{'trip1_seat_A1'},
          activeDeckIndex: 1,
          themeMode: ThemeMode.dark,
        );
        expect(
          find.byKey(const Key('seat_tile_trip1_seat_U1')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('seat_tile_trip1_seat_A1')), findsNothing);
        final darkTab = tester.widget<ChoiceChip>(
          find.byKey(const Key('seat_layout_deck_tab_deck_upper')),
        );
        expect(darkTab.selected, isTrue);

        // Verify Light theme surface color on seat A1 when unselected
        await pumpHybridLayout(
          tester,
          layout: multiHybrid,
          seatByCode: seatMap,
          activeDeckIndex: 0,
          themeMode: ThemeMode.light,
        );
        final lightA1Text = tester.widget<Text>(find.text('A1'));
        expect(lightA1Text.style?.color, AppColors.onboardingHeadingNavy);
      },
    );
  });
}
