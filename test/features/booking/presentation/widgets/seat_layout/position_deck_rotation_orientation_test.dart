import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/data/parsers/bus_layout_json_parser.dart';
import 'package:jatra_nova/features/booking/data/services/bundled_layout_asset_loader.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';
import 'package:jatra_nova/features/booking/domain/validators/layout_rotation_geometry.dart';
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

  Future<void> pumpPositionLayout(
    WidgetTester tester, {
    required BusLayout layout,
    required Map<String, TripSeatEntity> seatByCode,
    ValueChanged<TripSeatEntity>? onSeatTap,
    ThemeMode themeMode = ThemeMode.light,
    Size viewportSize = const Size(375, 812),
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

  group('LayoutRotationGeometry & BusLayoutValidator Rotation Rules', () {
    test(
      '1, 2 & 5. calculates rotated bounding boxes accurately and accepts finite schema rotations inside canvas',
      () {
        // 100x40 centered at (100, 100) -> x=50, y=80
        final bounds0 = LayoutRotationGeometry.computeRotatedBounds(
          x: 50,
          y: 80,
          width: 100,
          height: 40,
          rotationDeg: 0,
        );
        expect(bounds0.minX, closeTo(50, 1e-6));
        expect(bounds0.maxX, closeTo(150, 1e-6));
        expect(bounds0.minY, closeTo(80, 1e-6));
        expect(bounds0.maxY, closeTo(120, 1e-6));

        final bounds90 = LayoutRotationGeometry.computeRotatedBounds(
          x: 50,
          y: 80,
          width: 100,
          height: 40,
          rotationDeg: 90,
        );
        expect(bounds90.minX, closeTo(80, 1e-6));
        expect(bounds90.maxX, closeTo(120, 1e-6));
        expect(bounds90.minY, closeTo(50, 1e-6));
        expect(bounds90.maxY, closeTo(150, 1e-6));

        final bounds45 = LayoutRotationGeometry.computeRotatedBounds(
          x: 50,
          y: 80,
          width: 100,
          height: 40,
          rotationDeg: 45,
        );
        final expectedHalf = (50 + 20) * math.sqrt1_2;
        expect(bounds45.minX, closeTo(100 - expectedHalf, 1e-6));
        expect(bounds45.maxX, closeTo(100 + expectedHalf, 1e-6));
        expect(bounds45.minY, closeTo(100 - expectedHalf, 1e-6));
        expect(bounds45.maxY, closeTo(100 + expectedHalf, 1e-6));

        for (final angle in const <double>[0, 15, 45, 90, -90, 180, 270, 360]) {
          final layout = BusLayout(
            id: 'rot_valid_$angle',
            rendererKind: LayoutRendererKind.position,
            coachTypeKey: 'ac_sleeper',
            decks: <DeckLayout>[
              DeckLayout(
                id: 'd0',
                deckOrder: 0,
                renderMode: DeckRenderMode.position,
                canvasSize: const LayoutCanvasSize(width: 300, height: 300),
                elements: <LayoutElement>[
                  LayoutElement(
                    id: 's1',
                    type: LayoutElementType.sleeper,
                    seatCode: 'A1',
                    x: 100,
                    y: 120,
                    width: 80,
                    height: 40,
                    rotationDeg: angle,
                  ),
                ],
              ),
            ],
          );
          expect(
            validationCode(layout),
            isNull,
            reason: 'Expected angle=$angle to be valid',
          );
        }
      },
    );

    test(
      '3, 4 & 6. rejects non-finite rotation, non-numeric JSON rotation, and rotated elements exceeding canvas bounds',
      () {
        for (final badAngle in const <double>[
          double.nan,
          double.infinity,
          double.negativeInfinity,
        ]) {
          final badPos = BusLayout(
            id: 'bad_rot',
            rendererKind: LayoutRendererKind.position,
            coachTypeKey: 'ac_sleeper',
            decks: <DeckLayout>[
              DeckLayout(
                id: 'd0',
                deckOrder: 0,
                renderMode: DeckRenderMode.position,
                canvasSize: const LayoutCanvasSize(width: 300, height: 300),
                elements: <LayoutElement>[
                  LayoutElement(
                    id: 's1',
                    type: LayoutElementType.sleeper,
                    seatCode: 'A1',
                    x: 100,
                    y: 100,
                    width: 60,
                    height: 40,
                    rotationDeg: badAngle,
                  ),
                ],
              ),
            ],
          );
          expect(validationCode(badPos), 'invalid_position_coordinates');
        }

        // JSON non-numeric rotation fails parsing cleanly
        final badJsonRot = BusLayoutJsonParser.parseJsonString('''
        {
          "schema_version": 1,
          "layout_id": "bad_rot_json",
          "coach_type_key": "ac_sleeper",
          "renderer_kind": "position",
          "decks": [
            {
              "id": "d0",
              "deck_order": 0,
              "render_mode": "position",
              "canvas_size": { "width": 300, "height": 300 },
              "elements": [
                { "id": "s1", "type": "sleeper", "seat_code": "A1", "x": 100, "y": 100, "width": 60, "height": 40, "rotation": "ninety" }
              ]
            }
          ]
        }
        ''');
        expect(
          badJsonRot.fold((Failure f) => f.code, (_) => null),
          'parse_invalid_field_type',
        );

        // 80x40 at (10, 10) fits unrotated inside 300x300, but 90deg rotates center (50, 30) -> y=[-10..70] < 0!
        const rotatedOutTop = BusLayout(
          id: 'rot_oob_top',
          rendererKind: LayoutRendererKind.position,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.position,
              canvasSize: LayoutCanvasSize(width: 300, height: 300),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's1',
                  type: LayoutElementType.sleeper,
                  seatCode: 'A1',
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
        expect(validationCode(rotatedOutTop), 'invalid_position_coordinates');

        // 80x40 at (210, 250) fits unrotated inside 300x300, but 45deg spills beyond maxY = 300
        const rotatedOutBottom = BusLayout(
          id: 'rot_oob_bottom',
          rendererKind: LayoutRendererKind.position,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.position,
              canvasSize: LayoutCanvasSize(width: 300, height: 300),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's1',
                  type: LayoutElementType.sleeper,
                  seatCode: 'A1',
                  x: 210,
                  y: 250,
                  width: 80,
                  height: 40,
                  rotationDeg: 45,
                ),
              ],
            ),
          ],
        );
        expect(
          validationCode(rotatedOutBottom),
          'invalid_position_coordinates',
        );
      },
    );

    test(
      '7. detects rotated OBB overlaps accurately (rejects rotated collision, allows non-touching parallel rotated AABB overlap)',
      () {
        // Unrotated boxes do NOT overlap:
        // A: [0..80] x [50..90]
        // B: [90..130] x [20..120]
        // Rotating B by 90deg turns it into [60..160] x [50..90] -> collides with A!
        const rotatedCollision = BusLayout(
          id: 'rot_overlap',
          rendererKind: LayoutRendererKind.position,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.position,
              canvasSize: LayoutCanvasSize(width: 300, height: 300),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's1',
                  type: LayoutElementType.sleeper,
                  seatCode: 'A1',
                  x: 0,
                  y: 50,
                  width: 80,
                  height: 40,
                  rotationDeg: 0,
                ),
                LayoutElement(
                  id: 's2',
                  type: LayoutElementType.sleeper,
                  seatCode: 'B1',
                  x: 90,
                  y: 20,
                  width: 40,
                  height: 100,
                  rotationDeg: 90,
                ),
              ],
            ),
          ],
        );
        expect(validationCode(rotatedCollision), 'overlapping_layout_elements');

        // Two parallel 45deg bars (80x16) offset perpendicularly so AABBs overlap
        // significantly while true OBBs remain separated.
        const parallelNonOverlapping = BusLayout(
          id: 'parallel_rotated_ok',
          rendererKind: LayoutRendererKind.position,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.position,
              canvasSize: LayoutCanvasSize(width: 300, height: 300),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's1',
                  type: LayoutElementType.sleeper,
                  seatCode: 'A1',
                  x: 60,
                  y: 92,
                  width: 80,
                  height: 16,
                  rotationDeg: 45,
                ),
                LayoutElement(
                  id: 's2',
                  type: LayoutElementType.sleeper,
                  seatCode: 'B1',
                  x: 84,
                  y: 68,
                  width: 80,
                  height: 16,
                  rotationDeg: 45,
                ),
              ],
            ),
          ],
        );
        expect(validationCode(parallelNonOverlapping), isNull);
      },
    );
  });

  group('PositionDeckRenderer & SeatLayoutTileWidget Rotation + Orientation', () {
    testWidgets(
      'hit-testing and seat callbacks match the rotated rectangle bounds (not unrotated rect)',
      (WidgetTester tester) async {
        // Canvas = 375x375 at viewport width 375 -> scale == 1.0!
        // Berth A1: 100x40 centered at (150, 150) -> x=100, y=130, width=100, height=40.
        // Rotated 90deg: rendered rect spans x=[130..170], y=[100..200].
        const layout = BusLayout(
          id: 'rot_hit_test',
          rendererKind: LayoutRendererKind.position,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.position,
              canvasSize: LayoutCanvasSize(width: 375, height: 375),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'el_door',
                  type: LayoutElementType.door,
                  x: 20,
                  y: 20,
                  width: 80,
                  height: 36,
                  rotationDeg: 90,
                ),
                LayoutElement(
                  id: 's_A1',
                  type: LayoutElementType.sleeper,
                  seatCode: 'A1',
                  x: 100,
                  y: 130,
                  width: 100,
                  height: 40,
                  rotationDeg: 90,
                ),
              ],
            ),
          ],
        );

        final seatMap = <String, TripSeatEntity>{'A1': seatEntity('A1')};
        final tapped = <String>[];

        await pumpPositionLayout(
          tester,
          layout: layout,
          seatByCode: seatMap,
          onSeatTap: (TripSeatEntity s) => tapped.add(s.id),
          viewportSize: const Size(375, 812),
        );

        // Berth A1 height=40 enforces minimum 48px minor touch dimension -> scale = 48/40 = 1.2 (renderWidth=450 <= 480).
        // Scroll horizontally cleanly or inspect actual rendered bounds while verifying rotated hit-testing at 1.2x scale.
        const expectedScale = 1.2;
        final a1Rect = tester.getRect(
          find.byKey(const Key('seat_tile_trip1_seat_A1')),
        );
        expect(a1Rect.width, closeTo(40.0 * expectedScale, 0.2));
        expect(a1Rect.height, closeTo(100.0 * expectedScale, 0.2));

        // Tap inside unrotated left overhang (x=110*1.2, y=150*1.2) which is OUTSIDE the rotated 90deg rect [156..204]
        await tester.tapAt(
          const Offset(110 * expectedScale, 150 * expectedScale),
        );
        await tester.pump();
        expect(tapped, isEmpty);

        // Tap rotated decorative door -> must remain non-interactive
        await tester.tapAt(
          const Offset(60 * expectedScale, 38 * expectedScale),
        );
        await tester.pump();
        expect(tapped, isEmpty);

        // Tap top tip of 90deg-rotated berth (x=150*1.2, y=110*1.2) which is OUTSIDE unrotated y=[156..204]
        // but INSIDE rotated y=[120..240]!
        await tester.tapAt(
          const Offset(150 * expectedScale, 110 * expectedScale),
        );
        await tester.pump();
        expect(tapped, const <String>['trip1_seat_A1']);
      },
    );

    testWidgets(
      '9-14. interprets vertical, horizontal, forward, and unknown orientations while preserving keys, text readability, and inventory mapping',
      (WidgetTester tester) async {
        const layout = BusLayout(
          id: 'orient_test',
          rendererKind: LayoutRendererKind.position,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.position,
              canvasSize: LayoutCanvasSize(width: 375, height: 320),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 's_vert',
                  type: LayoutElementType.sleeper,
                  seatCode: 'A1',
                  x: 16,
                  y: 16,
                  width: 72,
                  height: 76,
                  hints: <String, Object?>{'orientation': 'vertical'},
                ),
                LayoutElement(
                  id: 's_horiz',
                  type: LayoutElementType.sleeper,
                  seatCode: 'B1',
                  x: 100,
                  y: 16,
                  width: 110,
                  height: 50,
                  hints: <String, Object?>{'orientation': 'horizontal'},
                ),
                LayoutElement(
                  id: 's_fwd',
                  type: LayoutElementType.seat,
                  seatCode: 'C1',
                  x: 16,
                  y: 110,
                  width: 70,
                  height: 70,
                  hints: <String, Object?>{'orientation': 'forward'},
                ),
                LayoutElement(
                  id: 's_unk',
                  type: LayoutElementType.seat,
                  seatCode: 'D1',
                  x: 100,
                  y: 110,
                  width: 70,
                  height: 70,
                  hints: <String, Object?>{'orientation': 'diagonal'},
                ),
                LayoutElement(
                  id: 'dec_vert',
                  type: LayoutElementType.toilet,
                  x: 200,
                  y: 110,
                  width: 60,
                  height: 70,
                  hints: <String, Object?>{'orientation': 'vertical'},
                ),
              ],
            ),
          ],
        );

        final seats = <TripSeatEntity>[
          seatEntity('A1'),
          seatEntity('B1'),
          seatEntity('C1'),
          seatEntity('D1'),
        ];
        final mapped = BusLayoutValidator.mapSeatsToTrip(
          layout: layout,
          tripSeats: seats,
        ).getOrElse(() => throw StateError('mapping failed'));
        final tapped = <String>[];

        await pumpPositionLayout(
          tester,
          layout: layout,
          seatByCode: mapped,
          onSeatTap: (TripSeatEntity s) => tapped.add(s.id),
        );

        // Vertical sleeper rotates ONLY the berth icon via RotatedBox, leaving text upright in Column
        final a1Tile = find.byKey(const Key('seat_tile_trip1_seat_A1'));
        expect(
          find.descendant(of: a1Tile, matching: find.byType(RotatedBox)),
          findsOneWidget,
        );
        expect(find.text('A1'), findsOneWidget);

        // Horizontal sleeper arranges Icon + Text side-by-side in a Row
        final b1Tile = find.byKey(const Key('seat_tile_trip1_seat_B1'));
        expect(
          find.descendant(of: b1Tile, matching: find.byType(Row)),
          findsOneWidget,
        );
        expect(find.text('B1'), findsOneWidget);

        // Forward and unknown orientations resolve cleanly via Column fallback
        final c1Tile = find.byKey(const Key('seat_tile_trip1_seat_C1'));
        final d1Tile = find.byKey(const Key('seat_tile_trip1_seat_D1'));
        expect(
          find.descendant(of: c1Tile, matching: find.byType(Column)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: d1Tile, matching: find.byType(Column)),
          findsOneWidget,
        );

        // Vertically oriented decorative element renders Column and remains non-interactive
        final decorFinder = find.byType(BuiltInDecorElementWidget);
        expect(
          find.descendant(of: decorFinder, matching: find.byType(Column)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: decorFinder, matching: find.byType(InkWell)),
          findsNothing,
        );

        await tester.tap(decorFinder);
        await tester.tap(a1Tile);
        await tester.tap(b1Tile);
        await tester.tap(c1Tile);
        await tester.tap(d1Tile);
        await tester.pump();

        expect(tapped, const <String>[
          'trip1_seat_A1',
          'trip1_seat_B1',
          'trip1_seat_C1',
          'trip1_seat_D1',
        ]);
      },
    );

    testWidgets(
      '15 & 19. bundled AC Sleeper JSON layout renders vertical berths in Light and Dark themes cleanly',
      (WidgetTester tester) async {
        final loader = BundledLayoutAssetLoader(assetBundle: rootBundle);
        final sleeperLayout = (await loader.loadForCoachType(
          'ac_sleeper',
        )).getOrElse(() => throw StateError('fail'));
        expect(
          BusLayoutValidator.validateLayout(sleeperLayout).isRight(),
          isTrue,
        );

        const cols = <String>['A', 'B', 'C', 'D'];
        final seatMap = <String, TripSeatEntity>{
          for (var i = 0; i < 16; i++)
            '${cols[i % 4]}${(i ~/ 4) + 1}': seatEntity(
              '${cols[i % 4]}${(i ~/ 4) + 1}',
            ),
        };

        await pumpPositionLayout(
          tester,
          layout: sleeperLayout,
          seatByCode: seatMap,
          themeMode: ThemeMode.light,
        );
        expect(tester.takeException(), isNull);
        final lightA1 = tester.widget<Text>(find.text('A1'));
        expect(lightA1.style?.color, AppColors.onboardingHeadingNavy);

        await pumpPositionLayout(
          tester,
          layout: sleeperLayout,
          seatByCode: seatMap,
          themeMode: ThemeMode.dark,
        );
        expect(tester.takeException(), isNull);
        final darkA1 = tester.widget<Text>(find.text('A1'));
        expect(darkA1.style?.color, AppColors.darkTextPrimary);
      },
    );
  });
}
