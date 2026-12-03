import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/data/services/demo_bus_layout_catalog_impl.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  List<TripSeatEntity> build16TripSeats() {
    const cols = <String>['A', 'B', 'C', 'D'];
    final seats = <TripSeatEntity>[];
    for (var i = 0; i < 16; i++) {
      final row = (i ~/ 4) + 1;
      final col = cols[i % 4];
      final code = '$col$row';
      final SeatAvailabilityStatus status = switch (i) {
        0 => SeatAvailabilityStatus.blocked,
        1 => SeatAvailabilityStatus.booked,
        2 => SeatAvailabilityStatus.heldByOther,
        3 => SeatAvailabilityStatus.heldBySelf,
        _ => SeatAvailabilityStatus.available,
      };
      seats.add(
        TripSeatEntity(
          id: 'trip1_seat_$code',
          tripId: 'trip1',
          seatNumber: code,
          status: status,
          holdExpiry: status == SeatAvailabilityStatus.heldBySelf
              ? DateTime.utc(2026, 12, 2, 12, 5)
              : null,
        ),
      );
    }
    return seats;
  }

  group('Hybrid Seat Layout Validator & Catalog', () {
    test(
      'validates Grid 2+2, Grid 2+1, Multi-Deck Sleeper, and standalone Position layouts and maps 16 trip seats',
      () {
        final catalog = DemoBusLayoutCatalogImpl();
        final tripSeats = build16TripSeats();

        for (final busType in const <String>[
          'non_ac',
          'ac_business',
          'ac_sleeper',
        ]) {
          final resolved = catalog.resolveLayoutForCoachType(busType);
          expect(resolved.isRight(), isTrue, reason: 'busType=$busType');
          final layout = resolved.getOrElse(() => throw StateError('fail'));

          final mapped = BusLayoutValidator.mapSeatsToTrip(
            layout: layout,
            tripSeats: tripSeats,
          );
          expect(mapped.isRight(), isTrue, reason: 'mapping=$busType');
          expect(mapped.getOrElse(() => throw StateError('fail')).length, 16);
        }

        // Standalone single-deck position-based layout
        const standalonePos = BusLayout(
          id: 'pos_sleeper_1',
          version: '1.0.0',
          rendererKind: LayoutRendererKind.position,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'pos_deck',
              labelKey: 'main_deck',
              deckOrder: 0,
              rendererKind: LayoutRendererKind.position,
              canvasWidth: 300,
              canvasHeight: 200,
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'p_driver',
                  type: LayoutElementType.driver,
                  x: 220,
                  y: 10,
                  width: 60,
                  height: 30,
                ),
                LayoutElement(
                  id: 'p_s1',
                  type: LayoutElementType.sleeper,
                  seatCode: 'S1',
                  x: 20,
                  y: 60,
                  width: 80,
                  height: 50,
                  rotationDeg: 0,
                ),
                LayoutElement(
                  id: 'p_s2',
                  type: LayoutElementType.sleeper,
                  seatCode: 'S2',
                  x: 120,
                  y: 60,
                  width: 80,
                  height: 50,
                  rotationDeg: 0,
                ),
              ],
            ),
          ],
        );
        expect(
          BusLayoutValidator.validateLayout(standalonePos).isRight(),
          isTrue,
        );
      },
    );

    test(
      'rejects duplicate element IDs, duplicate seat IDs, invalid coordinates, overlapping boxes, invalid deck counts, and seat mapping mismatches',
      () {
        // Duplicate element ID
        const dupElId = BusLayout(
          id: 'bad_dup_el',
          version: '1.0',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd1',
              labelKey: 'main_deck',
              deckOrder: 0,
              rendererKind: LayoutRendererKind.grid,
              rows: 2,
              columns: 2,
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'same',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                ),
                LayoutElement(
                  id: 'same',
                  type: LayoutElementType.seat,
                  seatCode: 'B1',
                  row: 0,
                  column: 1,
                ),
              ],
            ),
          ],
        );
        expect(
          BusLayoutValidator.validateLayout(
            dupElId,
          ).fold((f) => f.code, (_) => null),
          'duplicate_layout_element_id',
        );

        // Duplicate seat ID
        const dupSeatId = BusLayout(
          id: 'bad_dup_seat',
          version: '1.0',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd1',
              labelKey: 'main_deck',
              deckOrder: 0,
              rendererKind: LayoutRendererKind.grid,
              rows: 2,
              columns: 2,
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'e1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                ),
                LayoutElement(
                  id: 'e2',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 0,
                  column: 1,
                ),
              ],
            ),
          ],
        );
        expect(
          BusLayoutValidator.validateLayout(
            dupSeatId,
          ).fold((f) => f.code, (_) => null),
          'duplicate_seat_id',
        );

        // Out of bounds grid coordinates
        const outOfBoundsGrid = BusLayout(
          id: 'bad_grid_oob',
          version: '1.0',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd1',
              labelKey: 'main_deck',
              deckOrder: 0,
              rendererKind: LayoutRendererKind.grid,
              rows: 2,
              columns: 2,
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'e1',
                  type: LayoutElementType.seat,
                  seatCode: 'A1',
                  row: 2,
                  column: 0,
                ),
              ],
            ),
          ],
        );
        expect(
          BusLayoutValidator.validateLayout(
            outOfBoundsGrid,
          ).fold((f) => f.code, (_) => null),
          'invalid_grid_coordinates',
        );

        // Overlapping position coordinates
        const overlappingPos = BusLayout(
          id: 'bad_pos_overlap',
          version: '1.0',
          rendererKind: LayoutRendererKind.position,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd1',
              labelKey: 'main_deck',
              deckOrder: 0,
              rendererKind: LayoutRendererKind.position,
              canvasWidth: 200,
              canvasHeight: 200,
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'e1',
                  type: LayoutElementType.sleeper,
                  seatCode: 'A1',
                  x: 10,
                  y: 10,
                  width: 80,
                  height: 50,
                ),
                LayoutElement(
                  id: 'e2',
                  type: LayoutElementType.sleeper,
                  seatCode: 'B1',
                  x: 50,
                  y: 20,
                  width: 80,
                  height: 50,
                ),
              ],
            ),
          ],
        );
        expect(
          BusLayoutValidator.validateLayout(
            overlappingPos,
          ).fold((f) => f.code, (_) => null),
          'overlapping_layout_elements',
        );

        // Multi-deck with only 1 deck -> invalid_deck_count
        const badMultiDeck = BusLayout(
          id: 'bad_multi',
          version: '1.0',
          rendererKind: LayoutRendererKind.multiDeck,
          coachTypeKey: 'ac_sleeper',
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd1',
              labelKey: 'lower_deck',
              deckOrder: 0,
              rendererKind: LayoutRendererKind.position,
              canvasWidth: 200,
              canvasHeight: 200,
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'e1',
                  type: LayoutElementType.sleeper,
                  seatCode: 'A1',
                  x: 10,
                  y: 10,
                  width: 50,
                  height: 40,
                ),
              ],
            ),
          ],
        );
        expect(
          BusLayoutValidator.validateLayout(
            badMultiDeck,
          ).fold((f) => f.code, (_) => null),
          'invalid_deck_count',
        );

        // Layout vs TripSeats mismatch
        final mismatch = BusLayoutValidator.mapSeatsToTrip(
          layout: DemoBusLayoutCatalogImpl.standardGrid2x2DemoLayout,
          tripSeats: build16TripSeats().take(10).toList(),
        );
        expect(
          mismatch.fold((f) => f.code, (_) => null),
          'seat_mapping_mismatch',
        );
      },
    );
  });

  group('Hybrid Seat Layout Widget Renderers', () {
    testWidgets(
      'renders Grid 2+2 and disables blocked, booked, and heldByOther seats while permitting available/heldBySelf taps',
      (WidgetTester tester) async {
        final seats = build16TripSeats();
        const layout = DemoBusLayoutCatalogImpl.standardGrid2x2DemoLayout;
        final map = BusLayoutValidator.mapSeatsToTrip(
          layout: layout,
          tripSeats: seats,
        ).getOrElse(() => throw StateError('fail'));
        final tapped = <String>[];

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(
              AppConstants.designWidth,
              AppConstants.designHeight,
            ),
            minTextAdapt: true,
            builder: (_, _) => MaterialApp(
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              theme: AppTheme.light,
              home: Builder(
                builder: (BuildContext context) => Scaffold(
                  body: SingleChildScrollView(
                    child: BusLayoutRendererFactory.forLayout(layout)
                        .buildLayout(
                          context,
                          BusLayoutRenderRequest(
                            layout: layout,
                            seatByCode: map,
                            selectedSeatIds: const <String>{'trip1_seat_A3'},
                            activeDeckIndex: 0,
                            onDeckChanged: (_) {},
                            onSeatTap: (s) => tapped.add(s.id),
                          ),
                        ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tapping blocked (A1), booked (B1), heldByOther (C1) must not trigger callback.
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_A1')));
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_B1')));
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_C1')));
        // Tapping heldBySelf (D1) & available (B2) triggers callback.
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_D1')));
        await tester.tap(find.byKey(const Key('seat_tile_trip1_seat_B2')));
        await tester.pump();

        expect(tapped, const <String>['trip1_seat_D1', 'trip1_seat_B2']);
      },
    );

    testWidgets(
      'renders Multi-Deck Position Sleeper layout and switches between Lower Deck and Upper Deck',
      (WidgetTester tester) async {
        final seats = build16TripSeats();
        const layout = DemoBusLayoutCatalogImpl.doubleDeckerSleeperDemoLayout;
        final map = BusLayoutValidator.mapSeatsToTrip(
          layout: layout,
          tripSeats: seats,
        ).getOrElse(() => throw StateError('fail'));
        var deck = 0;

        await tester.pumpWidget(
          ScreenUtilInit(
            designSize: const Size(
              AppConstants.designWidth,
              AppConstants.designHeight,
            ),
            minTextAdapt: true,
            builder: (_, _) => MaterialApp(
              locale: const Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              theme: AppTheme.light,
              home: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) =>
                    Scaffold(
                      body: SingleChildScrollView(
                        child: BusLayoutRendererFactory.forLayout(layout)
                            .buildLayout(
                              context,
                              BusLayoutRenderRequest(
                                layout: layout,
                                seatByCode: map,
                                selectedSeatIds: const <String>{},
                                activeDeckIndex: deck,
                                onDeckChanged: (int next) =>
                                    setState(() => deck = next),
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

        expect(find.text('Lower Deck'), findsOneWidget);
        expect(find.text('Upper Deck'), findsOneWidget);
        expect(
          find.byKey(const Key('seat_tile_trip1_seat_A2')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('seat_tile_trip1_seat_A3')), findsNothing);

        await tester.tap(
          find.byKey(const Key('seat_layout_deck_tab_deck_upper')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('seat_tile_trip1_seat_A3')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('seat_tile_trip1_seat_A2')), findsNothing);
      },
    );
  });
}
