import 'package:dartz/dartz.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/error/failure.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/services/i_bus_layout_catalog.dart';
import 'package:jatra_nova/features/booking/domain/validators/bus_layout_validator.dart';

/// Hardcoded local compatibility catalog for existing seeded demo coach types
/// (`non_ac`, `ac_business`, `ac_sleeper`), mapping each coach type to the 16
/// seeded `trip_seats` (`A1`–`D4`).
///
/// Used in production only as the explicit compatibility fallback when a known
/// demo bus type's bundled JSON asset is genuinely missing.
@lazySingleton
class DemoBusLayoutCatalogImpl implements IBusLayoutCatalog {
  @override
  Future<Either<Failure, BusLayout>> resolveLayoutForCoachType(
    String busType,
  ) async => resolveLayoutForCoachTypeSync(busType);

  /// Synchronous resolver retained for explicit compatibility fallback and
  /// deterministic legacy unit/widget tests.
  Either<Failure, BusLayout> resolveLayoutForCoachTypeSync(String busType) {
    final key = busType.trim().toLowerCase();
    final BusLayout? candidate = switch (key) {
      'non_ac' => standardGrid2x2DemoLayout,
      'ac_business' => businessGrid2x1DemoLayout,
      'ac_sleeper' => doubleDeckerSleeperDemoLayout,
      _ => null,
    };

    if (candidate == null) {
      return const Left<Failure, BusLayout>(
        Failure(type: FailureType.notFound, code: 'unsupported_coach_layout'),
      );
    }

    return BusLayoutValidator.validateLayout(candidate);
  }

  /// Grid 2+2 coach layout (16 seats `A1`–`D4`, center aisle, door + driver).
  static const BusLayout standardGrid2x2DemoLayout = BusLayout(
    id: 'demo_non_ac_2x2',
    version: '1.0.0',
    rendererKind: LayoutRendererKind.grid,
    coachTypeKey: 'non_ac',
    decks: <DeckLayout>[
      DeckLayout(
        id: 'deck_main_2x2',
        labelKey: 'main_deck',
        deckOrder: 0,
        rendererKind: LayoutRendererKind.grid,
        rows: 5,
        columns: 5,
        elements: <LayoutElement>[
          // Row 0: Door on front-left, aisles/spaces, Driver on front-right.
          LayoutElement(
            id: 'el_door',
            type: LayoutElementType.door,
            row: 0,
            column: 0,
          ),
          LayoutElement(
            id: 'el_empty_0_1',
            type: LayoutElementType.empty,
            row: 0,
            column: 1,
          ),
          LayoutElement(
            id: 'el_aisle_0',
            type: LayoutElementType.aisle,
            row: 0,
            column: 2,
          ),
          LayoutElement(
            id: 'el_empty_0_3',
            type: LayoutElementType.empty,
            row: 0,
            column: 3,
          ),
          LayoutElement(
            id: 'el_driver',
            type: LayoutElementType.driver,
            row: 0,
            column: 4,
          ),
          // Row 1: A1, B1 | aisle | C1, D1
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
            id: 'el_aisle_1',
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
          // Row 2: A2, B2 | aisle | C2, D2
          LayoutElement(
            id: 's_A2',
            type: LayoutElementType.seat,
            seatCode: 'A2',
            row: 2,
            column: 0,
          ),
          LayoutElement(
            id: 's_B2',
            type: LayoutElementType.seat,
            seatCode: 'B2',
            row: 2,
            column: 1,
          ),
          LayoutElement(
            id: 'el_aisle_2',
            type: LayoutElementType.aisle,
            row: 2,
            column: 2,
          ),
          LayoutElement(
            id: 's_C2',
            type: LayoutElementType.seat,
            seatCode: 'C2',
            row: 2,
            column: 3,
          ),
          LayoutElement(
            id: 's_D2',
            type: LayoutElementType.seat,
            seatCode: 'D2',
            row: 2,
            column: 4,
          ),
          // Row 3: A3, B3 | aisle | C3, D3
          LayoutElement(
            id: 's_A3',
            type: LayoutElementType.seat,
            seatCode: 'A3',
            row: 3,
            column: 0,
          ),
          LayoutElement(
            id: 's_B3',
            type: LayoutElementType.seat,
            seatCode: 'B3',
            row: 3,
            column: 1,
          ),
          LayoutElement(
            id: 'el_aisle_3',
            type: LayoutElementType.aisle,
            row: 3,
            column: 2,
          ),
          LayoutElement(
            id: 's_C3',
            type: LayoutElementType.seat,
            seatCode: 'C3',
            row: 3,
            column: 3,
          ),
          LayoutElement(
            id: 's_D3',
            type: LayoutElementType.seat,
            seatCode: 'D3',
            row: 3,
            column: 4,
          ),
          // Row 4: A4, B4 | aisle | C4, D4
          LayoutElement(
            id: 's_A4',
            type: LayoutElementType.seat,
            seatCode: 'A4',
            row: 4,
            column: 0,
          ),
          LayoutElement(
            id: 's_B4',
            type: LayoutElementType.seat,
            seatCode: 'B4',
            row: 4,
            column: 1,
          ),
          LayoutElement(
            id: 'el_aisle_4',
            type: LayoutElementType.aisle,
            row: 4,
            column: 2,
          ),
          LayoutElement(
            id: 's_C4',
            type: LayoutElementType.seat,
            seatCode: 'C4',
            row: 4,
            column: 3,
          ),
          LayoutElement(
            id: 's_D4',
            type: LayoutElementType.seat,
            seatCode: 'D4',
            row: 4,
            column: 4,
          ),
        ],
      ),
    ],
  );

  /// Grid 2+1 Business coach layout (4 rows of 2+1 plus 4-seat rear row =
  /// 16 seats matching `A1`–`D4`, plus door, driver, and aisle).
  static const BusLayout businessGrid2x1DemoLayout = BusLayout(
    id: 'demo_ac_business_2x1',
    version: '1.0.0',
    rendererKind: LayoutRendererKind.grid,
    coachTypeKey: 'ac_business',
    decks: <DeckLayout>[
      DeckLayout(
        id: 'deck_main_2x1',
        labelKey: 'main_deck',
        deckOrder: 0,
        rendererKind: LayoutRendererKind.grid,
        rows: 6,
        columns: 5,
        elements: <LayoutElement>[
          // Row 0: Door on left, Driver on right
          LayoutElement(
            id: 'b_door',
            type: LayoutElementType.door,
            row: 0,
            column: 0,
          ),
          LayoutElement(
            id: 'b_aisle_0',
            type: LayoutElementType.aisle,
            row: 0,
            column: 2,
          ),
          LayoutElement(
            id: 'b_driver',
            type: LayoutElementType.driver,
            row: 0,
            column: 4,
          ),
          // Row 1 (2+1): A1, B1 | aisle | C1
          LayoutElement(
            id: 'b_A1',
            type: LayoutElementType.seat,
            seatCode: 'A1',
            row: 1,
            column: 0,
          ),
          LayoutElement(
            id: 'b_B1',
            type: LayoutElementType.seat,
            seatCode: 'B1',
            row: 1,
            column: 1,
          ),
          LayoutElement(
            id: 'b_aisle_1',
            type: LayoutElementType.aisle,
            row: 1,
            column: 2,
          ),
          LayoutElement(
            id: 'b_C1',
            type: LayoutElementType.seat,
            seatCode: 'C1',
            row: 1,
            column: 4,
          ),
          // Row 2 (2+1): D1, A2 | aisle | B2
          LayoutElement(
            id: 'b_D1',
            type: LayoutElementType.seat,
            seatCode: 'D1',
            row: 2,
            column: 0,
          ),
          LayoutElement(
            id: 'b_A2',
            type: LayoutElementType.seat,
            seatCode: 'A2',
            row: 2,
            column: 1,
          ),
          LayoutElement(
            id: 'b_aisle_2',
            type: LayoutElementType.aisle,
            row: 2,
            column: 2,
          ),
          LayoutElement(
            id: 'b_B2',
            type: LayoutElementType.seat,
            seatCode: 'B2',
            row: 2,
            column: 4,
          ),
          // Row 3 (2+1): C2, D2 | aisle | A3
          LayoutElement(
            id: 'b_C2',
            type: LayoutElementType.seat,
            seatCode: 'C2',
            row: 3,
            column: 0,
          ),
          LayoutElement(
            id: 'b_D2',
            type: LayoutElementType.seat,
            seatCode: 'D2',
            row: 3,
            column: 1,
          ),
          LayoutElement(
            id: 'b_aisle_3',
            type: LayoutElementType.aisle,
            row: 3,
            column: 2,
          ),
          LayoutElement(
            id: 'b_A3',
            type: LayoutElementType.seat,
            seatCode: 'A3',
            row: 3,
            column: 4,
          ),
          // Row 4 (2+1): B3, C3 | aisle | D3
          LayoutElement(
            id: 'b_B3',
            type: LayoutElementType.seat,
            seatCode: 'B3',
            row: 4,
            column: 0,
          ),
          LayoutElement(
            id: 'b_C3',
            type: LayoutElementType.seat,
            seatCode: 'C3',
            row: 4,
            column: 1,
          ),
          LayoutElement(
            id: 'b_aisle_4',
            type: LayoutElementType.aisle,
            row: 4,
            column: 2,
          ),
          LayoutElement(
            id: 'b_D3',
            type: LayoutElementType.seat,
            seatCode: 'D3',
            row: 4,
            column: 4,
          ),
          // Row 5 (rear bench 2+2): A4, B4 | aisle | C4, D4
          LayoutElement(
            id: 'b_A4',
            type: LayoutElementType.seat,
            seatCode: 'A4',
            row: 5,
            column: 0,
          ),
          LayoutElement(
            id: 'b_B4',
            type: LayoutElementType.seat,
            seatCode: 'B4',
            row: 5,
            column: 1,
          ),
          LayoutElement(
            id: 'b_aisle_5',
            type: LayoutElementType.aisle,
            row: 5,
            column: 2,
          ),
          LayoutElement(
            id: 'b_C4',
            type: LayoutElementType.seat,
            seatCode: 'C4',
            row: 5,
            column: 3,
          ),
          LayoutElement(
            id: 'b_D4',
            type: LayoutElementType.seat,
            seatCode: 'D4',
            row: 5,
            column: 4,
          ),
        ],
      ),
    ],
  );

  /// Multi-Deck Double-Decker Position-Based Sleeper layout (Lower Deck: 8 berths
  /// `A1`–`D2`, driver, door, stairs, toilet; Upper Deck: 8 berths `A3`–`D4`,
  /// stairs) mapping 1-to-1 to the 16 seeded `trip_seats` rows.
  static const BusLayout doubleDeckerSleeperDemoLayout = BusLayout(
    id: 'demo_ac_sleeper_multi_deck',
    version: '1.0.0',
    rendererKind: LayoutRendererKind.multiDeck,
    coachTypeKey: 'ac_sleeper',
    decks: <DeckLayout>[
      DeckLayout(
        id: 'deck_lower',
        labelKey: 'lower_deck',
        deckOrder: 0,
        rendererKind: LayoutRendererKind.position,
        canvasWidth: 320,
        canvasHeight: 380,
        elements: <LayoutElement>[
          LayoutElement(
            id: 'ld_door',
            type: LayoutElementType.door,
            x: 16,
            y: 12,
            width: 64,
            height: 34,
          ),
          LayoutElement(
            id: 'ld_stairs',
            type: LayoutElementType.stairs,
            x: 120,
            y: 12,
            width: 80,
            height: 34,
          ),
          LayoutElement(
            id: 'ld_driver',
            type: LayoutElementType.driver,
            x: 240,
            y: 12,
            width: 64,
            height: 34,
          ),
          // Aisle strip
          LayoutElement(
            id: 'ld_aisle',
            type: LayoutElementType.aisle,
            x: 108,
            y: 64,
            width: 32,
            height: 248,
          ),
          // Left single sleeper column (1 berth wide)
          LayoutElement(
            id: 'ld_A1',
            type: LayoutElementType.sleeper,
            seatCode: 'A1',
            x: 16,
            y: 64,
            width: 76,
            height: 56,
          ),
          LayoutElement(
            id: 'ld_A2',
            type: LayoutElementType.sleeper,
            seatCode: 'A2',
            x: 16,
            y: 132,
            width: 76,
            height: 56,
          ),
          LayoutElement(
            id: 'ld_B1',
            type: LayoutElementType.sleeper,
            seatCode: 'B1',
            x: 16,
            y: 200,
            width: 76,
            height: 56,
          ),
          LayoutElement(
            id: 'ld_B2',
            type: LayoutElementType.sleeper,
            seatCode: 'B2',
            x: 16,
            y: 268,
            width: 76,
            height: 56,
          ),
          // Right double sleeper pairs (2+1 sleeper arrangement)
          LayoutElement(
            id: 'ld_C1',
            type: LayoutElementType.sleeper,
            seatCode: 'C1',
            x: 152,
            y: 64,
            width: 72,
            height: 74,
          ),
          LayoutElement(
            id: 'ld_D1',
            type: LayoutElementType.sleeper,
            seatCode: 'D1',
            x: 232,
            y: 64,
            width: 72,
            height: 74,
          ),
          LayoutElement(
            id: 'ld_C2',
            type: LayoutElementType.sleeper,
            seatCode: 'C2',
            x: 152,
            y: 156,
            width: 72,
            height: 74,
          ),
          LayoutElement(
            id: 'ld_D2',
            type: LayoutElementType.sleeper,
            seatCode: 'D2',
            x: 232,
            y: 156,
            width: 72,
            height: 74,
          ),
          // Rear toilet + empty spacer
          LayoutElement(
            id: 'ld_toilet',
            type: LayoutElementType.toilet,
            x: 224,
            y: 268,
            width: 80,
            height: 48,
          ),
        ],
      ),
      DeckLayout(
        id: 'deck_upper',
        labelKey: 'upper_deck',
        deckOrder: 1,
        rendererKind: LayoutRendererKind.position,
        canvasWidth: 320,
        canvasHeight: 380,
        elements: <LayoutElement>[
          LayoutElement(
            id: 'ud_stairs',
            type: LayoutElementType.stairs,
            x: 120,
            y: 12,
            width: 80,
            height: 34,
          ),
          LayoutElement(
            id: 'ud_aisle',
            type: LayoutElementType.aisle,
            x: 108,
            y: 64,
            width: 32,
            height: 248,
          ),
          LayoutElement(
            id: 'ud_A3',
            type: LayoutElementType.sleeper,
            seatCode: 'A3',
            x: 16,
            y: 64,
            width: 76,
            height: 56,
          ),
          LayoutElement(
            id: 'ud_A4',
            type: LayoutElementType.sleeper,
            seatCode: 'A4',
            x: 16,
            y: 132,
            width: 76,
            height: 56,
          ),
          LayoutElement(
            id: 'ud_B3',
            type: LayoutElementType.sleeper,
            seatCode: 'B3',
            x: 16,
            y: 200,
            width: 76,
            height: 56,
          ),
          LayoutElement(
            id: 'ud_B4',
            type: LayoutElementType.sleeper,
            seatCode: 'B4',
            x: 16,
            y: 268,
            width: 76,
            height: 56,
          ),
          LayoutElement(
            id: 'ud_C3',
            type: LayoutElementType.sleeper,
            seatCode: 'C3',
            x: 152,
            y: 64,
            width: 72,
            height: 74,
          ),
          LayoutElement(
            id: 'ud_D3',
            type: LayoutElementType.sleeper,
            seatCode: 'D3',
            x: 232,
            y: 64,
            width: 72,
            height: 74,
          ),
          LayoutElement(
            id: 'ud_C4',
            type: LayoutElementType.sleeper,
            seatCode: 'C4',
            x: 152,
            y: 156,
            width: 72,
            height: 74,
          ),
          LayoutElement(
            id: 'ud_D4',
            type: LayoutElementType.sleeper,
            seatCode: 'D4',
            x: 232,
            y: 156,
            width: 72,
            height: 74,
          ),
        ],
      ),
    ],
  );
}
