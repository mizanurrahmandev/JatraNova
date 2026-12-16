import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/data/services/demo_bus_layout_catalog_impl.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_details_entity.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/trip_summary_sections.dart';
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
      () async {
        final catalog = DemoBusLayoutCatalogImpl();
        final tripSeats = build16TripSeats();

        for (final busType in const <String>[
          'non_ac',
          'ac_business',
          'ac_sleeper',
        ]) {
          final resolved = await catalog.resolveLayoutForCoachType(busType);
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

    testWidgets(
      'booked and blocked seat tiles and AC pill use high-contrast text colors in light and dark themes',
      (tester) async {
        final now = DateTime.now();
        final deckElements = DemoBusLayoutCatalogImpl
            .standardGrid2x2DemoLayout
            .decks
            .first
            .elements;
        final elBooked = deckElements.firstWhere((e) => e.seatCode == 'A1');
        final elBlocked = deckElements.firstWhere((e) => e.seatCode == 'B1');
        final bookedSeat = TripSeatEntity(
          id: 'trip_ac_seat_A1',
          tripId: 'trip_ac',
          seatNumber: 'A1',
          status: SeatAvailabilityStatus.booked,
        );
        final blockedSeat = TripSeatEntity(
          id: 'trip_ac_seat_B1',
          tripId: 'trip_ac',
          seatNumber: 'B1',
          status: SeatAvailabilityStatus.blocked,
        );
        final tripDetails = TripDetailsEntity(
          tripId: 'trip_ac',
          routeId: 'route_1',
          operator: const TripOperatorEntity(
            id: 'op_1',
            name: 'Green Line',
            isVerified: true,
            allowsExchange: true,
            exchangeCutoffMinutes: 120,
            cancellationPolicy: CancellationPolicyEntity(
              gte24HoursPercent: 90,
              gte6HoursPercent: 50,
              lt6HoursPercent: 0,
            ),
          ),
          busName: 'Green Line Coach',
          busType: 'ac_business',
          origin: const TripStopPointEntity(
            stopId: 'stop_1',
            cityCode: 'DAC',
            cityName: 'Dhaka',
            terminalPoint: 'Gabtoli',
          ),
          destination: const TripStopPointEntity(
            stopId: 'stop_2',
            cityCode: 'CTG',
            cityName: 'Chattogram',
            terminalPoint: 'Dampara',
          ),
          departureAt: now.add(const Duration(hours: 3)),
          arrivalAt: now.add(const Duration(hours: 9)),
          facilities: const ['AC'],
          fareMinor: 120000,
          totalSeats: 27,
          availableSeats: 20,
        );

        Future<void> pumpTiles(ThemeMode mode) async {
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
                themeMode: mode,
                locale: const Locale('en'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        TripScheduleCard(trip: tripDetails, localeCode: 'en'),
                        SizedBox(
                          width: 60,
                          height: 60,
                          child: SeatLayoutTileWidget(
                            element: elBooked,
                            tripSeat: bookedSeat,
                            isSelected: false,
                            onTap: () {},
                          ),
                        ),
                        SizedBox(
                          width: 60,
                          height: 60,
                          child: SeatLayoutTileWidget(
                            element: elBlocked,
                            tripSeat: blockedSeat,
                            isSelected: false,
                            onTap: () {},
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pumpTiles(ThemeMode.light);
        final lightAcPill = tester.widget<Text>(find.text('AC Business'));
        expect(lightAcPill.style?.color, AppColors.lightTextPrimary);
        final lightBooked = tester.widget<Text>(find.text('A1'));
        expect(lightBooked.style?.color, AppColors.lightTextPrimary);
        final lightBlocked = tester.widget<Text>(find.text('B1'));
        expect(lightBlocked.style?.color, AppColors.lightTextSecondary);

        await pumpTiles(ThemeMode.dark);
        final darkAcPill = tester.widget<Text>(find.text('AC Business'));
        expect(darkAcPill.style?.color, AppColors.success);
        final darkBooked = tester.widget<Text>(find.text('A1'));
        expect(darkBooked.style?.color, AppColors.darkTextPrimary);
        final darkBlocked = tester.widget<Text>(find.text('B1'));
        expect(darkBlocked.style?.color, AppColors.darkTextSecondary);
      },
    );

    testWidgets(
      'TripScheduleCard renders localized farePerSeatWithCapacity cleanly in EN and BN without split parsing',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final trip = TripDetailsEntity(
          tripId: 'trip_cap',
          routeId: 'route_cap',
          operator: const TripOperatorEntity(
            id: 'op_1',
            name: 'Demo Express',
            isVerified: true,
            allowsExchange: true,
            exchangeCutoffMinutes: 120,
            cancellationPolicy: CancellationPolicyEntity(
              gte24HoursPercent: 90,
              gte6HoursPercent: 50,
              lt6HoursPercent: 0,
            ),
          ),
          busName: 'Demo Coach',
          busType: 'ac_business',
          origin: const TripStopPointEntity(
            stopId: 'stop_1',
            cityCode: 'DAC',
            cityName: 'Dhaka',
            terminalPoint: 'Gabtoli',
          ),
          destination: const TripStopPointEntity(
            stopId: 'stop_2',
            cityCode: 'RJH',
            cityName: 'Rajshahi',
            terminalPoint: 'Shiroil',
          ),
          departureAt: now.add(const Duration(hours: 2)),
          arrivalAt: now.add(const Duration(hours: 8)),
          facilities: const <String>['ac'],
          fareMinor: 100000,
          totalSeats: 27,
          availableSeats: 20,
        );

        Future<void> pumpCard(Locale locale) async {
          await tester.pumpWidget(
            ScreenUtilInit(
              designSize: const Size(
                AppConstants.designWidth,
                AppConstants.designHeight,
              ),
              minTextAdapt: true,
              builder: (_, _) => MaterialApp(
                theme: AppTheme.light,
                locale: locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: TripScheduleCard(
                      trip: trip,
                      localeCode: locale.languageCode,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pumpCard(const Locale('en'));
        expect(find.text('Fare per Seat (27 Seats)'), findsOneWidget);

        await pumpCard(const Locale('bn'));
        expect(find.text('প্রতি আসনের ভাড়া (27টি আসন)'), findsOneWidget);
      },
    );
  });
}
