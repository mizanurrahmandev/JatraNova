import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/features/booking/data/services/demo_bus_layout_catalog_impl.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/layout_validation_report.dart';

void main() {
  group('Layout-1A Versioned Domain Model & Backward Compatibility', () {
    test(
      '1 & 2. existing legacy constructors compile and hardcoded catalog initializes',
      () {
        const legacyElement = LayoutElement(
          id: 'legacy_seat',
          type: LayoutElementType.seat,
          seatCode: 'A1',
          row: 1,
          column: 0,
        );
        const legacyDecor = LayoutElement(
          id: 'legacy_driver',
          type: LayoutElementType.driver,
          row: 0,
          column: 4,
        );
        const legacyDeck = DeckLayout(
          id: 'legacy_deck',
          labelKey: 'main_deck',
          deckOrder: 0,
          rendererKind: LayoutRendererKind.grid,
          rows: 5,
          columns: 5,
          elements: <LayoutElement>[legacyDecor, legacyElement],
        );
        const legacyLayout = BusLayout(
          id: 'legacy_layout',
          version: '1.0.0',
          rendererKind: LayoutRendererKind.grid,
          coachTypeKey: 'non_ac',
          decks: <DeckLayout>[legacyDeck],
        );

        expect(legacyLayout.id, 'legacy_layout');
        expect(legacyLayout.version, '1.0.0');
        expect(legacyLayout.coachTypeKey, 'non_ac');
        expect(legacyDeck.rows, 5);
        expect(legacyDeck.columns, 5);
        expect(
          legacyDeck.gridConfig,
          const GridDeckConfig(rows: 5, columns: 5),
        );
        expect(legacyDeck.renderMode, DeckRenderMode.grid);
        expect(legacyElement.isBookable, isTrue);
        expect(legacyDecor.isBookable, isFalse);

        // Existing hardcoded catalog templates remain intact.
        expect(
          DemoBusLayoutCatalogImpl
              .standardGrid2x2DemoLayout
              .bookableElements
              .length,
          16,
        );
        expect(
          DemoBusLayoutCatalogImpl
              .businessGrid2x1DemoLayout
              .bookableElements
              .length,
          16,
        );
        expect(
          DemoBusLayoutCatalogImpl
              .doubleDeckerSleeperDemoLayout
              .bookableElements
              .length,
          16,
        );
      },
    );

    test(
      '3 & 4. default schemaVersion and revision are 1 and optional metadata is retained',
      () {
        const defaultsLayout = BusLayout(
          id: 'min_layout',
          rendererKind: LayoutRendererKind.grid,
          decks: <DeckLayout>[
            DeckLayout(
              id: 'd0',
              deckOrder: 0,
              renderMode: DeckRenderMode.grid,
              gridConfig: GridDeckConfig(rows: 1, columns: 1),
              elements: <LayoutElement>[
                LayoutElement(
                  id: 'e1',
                  elementTypeKey: 'seat',
                  seatCode: 'A1',
                  row: 0,
                  column: 0,
                ),
              ],
            ),
          ],
        );

        expect(defaultsLayout.schemaVersion, 1);
        expect(defaultsLayout.revision, 1);
        expect(defaultsLayout.version, '1.0.0');
        expect(defaultsLayout.coachTypeKey, '');
        expect(defaultsLayout.operatorId, isNull);
        expect(defaultsLayout.localizedNames, isEmpty);
        expect(defaultsLayout.metadata, isEmpty);

        const enrichedLayout = BusLayout(
          id: 'scania_custom',
          schemaVersion: 2,
          revision: 4,
          version: '2.4.0',
          rendererKind: LayoutRendererKind.multiDeck,
          coachTypeKey: 'ac_sleeper',
          operatorId: 'op_demo_jatranova',
          localizedNames: <String, String>{
            'en': 'Scania Sleeper',
            'bn': 'স্ক্যানিয়া স্লিপার',
          },
          metadata: <String, Object?>{'category': 'luxury', 'aisle_count': 1},
          decks: <DeckLayout>[
            DeckLayout(
              id: 'lower',
              deckOrder: 0,
              renderMode: DeckRenderMode.hybrid,
              labelKey: 'lower_deck',
              localizedLabels: <String, String>{
                'en': 'Lower Deck',
                'bn': 'নিচতলা',
              },
              gridConfig: GridDeckConfig(rows: 6, columns: 5),
              canvasSize: LayoutCanvasSize(width: 320, height: 420),
              elements: <LayoutElement>[],
            ),
          ],
        );

        expect(enrichedLayout.schemaVersion, 2);
        expect(enrichedLayout.revision, 4);
        expect(enrichedLayout.operatorId, 'op_demo_jatranova');
        expect(enrichedLayout.localizedNames['bn'], 'স্ক্যানিয়া স্লিপার');
        expect(enrichedLayout.metadata['category'], 'luxury');
        expect(enrichedLayout.decks.first.renderMode, DeckRenderMode.hybrid);
        expect(enrichedLayout.decks.first.localizedLabels['bn'], 'নিচতলা');
        expect(
          enrichedLayout.decks.first.canvasSize,
          const LayoutCanvasSize(width: 320, height: 420),
        );
        expect(enrichedLayout.decks.first.canvasWidth, 320);
        expect(enrichedLayout.decks.first.canvasHeight, 420);
      },
    );

    test(
      '5 & 6. grid spans default to 1 and GridDeckConfig values are preserved',
      () {
        const defaultSpanElement = LayoutElement(
          id: 's1',
          type: LayoutElementType.seat,
          seatCode: 'A1',
          row: 1,
          column: 0,
        );
        expect(defaultSpanElement.rowSpan, 1);
        expect(defaultSpanElement.colSpan, 1);
        expect(defaultSpanElement.rotationDeg, 0);

        const spannedElement = LayoutElement(
          id: 'stairs_1',
          type: LayoutElementType.stairs,
          row: 2,
          column: 3,
          rowSpan: 2,
          colSpan: 2,
        );
        expect(spannedElement.rowSpan, 2);
        expect(spannedElement.colSpan, 2);

        const gridConfig = GridDeckConfig(
          rows: 10,
          columns: 5,
          columnWeights: <double>[1.0, 1.0, 0.55, 1.0, 1.0],
          rowGap: 12.0,
          columnGap: 6.0,
          cellAspectRatio: 0.9,
        );
        expect(gridConfig.rows, 10);
        expect(gridConfig.columns, 5);
        expect(gridConfig.hasCustomColumnWeights, isTrue);
        expect(gridConfig.columnWeights, <double>[1.0, 1.0, 0.55, 1.0, 1.0]);
        expect(gridConfig.rowGap, 12.0);
        expect(gridConfig.columnGap, 6.0);
        expect(gridConfig.cellAspectRatio, 0.9);
      },
    );

    test(
      '7 & 8. unknown canonical element types are retained without losing known enum compatibility',
      () {
        const unknownDecor = LayoutElement(
          id: 'exit_1',
          elementTypeKey: 'emergency_exit',
          row: 3,
          column: 4,
          localizedLabels: <String, String>{
            'en': 'Emergency Exit',
            'bn': 'জরুরি নির্গমন',
          },
          accessibilityTags: <String>['exit', 'step_free'],
          hints: <String, Object?>{'icon': 'exit_to_app'},
        );
        expect(unknownDecor.elementTypeKey, 'emergency_exit');
        expect(unknownDecor.knownType, isNull);
        expect(unknownDecor.isKnownType, isFalse);
        expect(unknownDecor.isBookable, isFalse);
        expect(unknownDecor.localizedLabels['en'], 'Emergency Exit');
        expect(unknownDecor.accessibilityTags, <String>['exit', 'step_free']);
        expect(unknownDecor.hints['icon'], 'exit_to_app');

        const unknownBookable = LayoutElement(
          id: 'rec_1',
          elementTypeKey: 'recliner_suite',
          isBookable: true,
          seatCode: 'R1',
          seatCategory: 'vip_recliner',
          x: 20,
          y: 80,
          width: 84,
          height: 64,
          rotationDeg: 15,
        );
        expect(unknownBookable.elementTypeKey, 'recliner_suite');
        expect(unknownBookable.knownType, isNull);
        expect(unknownBookable.isBookable, isTrue);
        expect(unknownBookable.seatCategory, 'vip_recliner');
        expect(unknownBookable.rotationDeg, 15);
        // Legacy non-null enum getter remains valid without adding enum entries.
        expect(unknownBookable.type, LayoutElementType.seat);

        const knownFromKey = LayoutElement(
          id: 'sleeper_1',
          elementTypeKey: 'sleeper',
          seatCode: 'U1',
          row: 0,
          column: 0,
        );
        expect(knownFromKey.elementTypeKey, 'sleeper');
        expect(knownFromKey.knownType, LayoutElementType.sleeper);
        expect(knownFromKey.isKnownType, isTrue);
        expect(knownFromKey.isBookable, isTrue);
        expect(knownFromKey.type, LayoutElementType.sleeper);
      },
    );

    test(
      '9 & 10. Equatable props include new fields and value objects behave immutably',
      () {
        const baseEl = LayoutElement(
          id: 'e1',
          elementTypeKey: 'recliner',
          isBookable: true,
          seatCode: 'A1',
          seatCategory: 'business',
          row: 1,
          column: 0,
          rowSpan: 1,
          colSpan: 1,
          localizedLabels: <String, String>{'en': 'Seat A1'},
          accessibilityTags: <String>['priority'],
          hints: <String, Object?>{'tier': 'front'},
        );
        const changedSpanEl = LayoutElement(
          id: 'e1',
          elementTypeKey: 'recliner',
          isBookable: true,
          seatCode: 'A1',
          seatCategory: 'business',
          row: 1,
          column: 0,
          rowSpan: 2,
          colSpan: 1,
          localizedLabels: <String, String>{'en': 'Seat A1'},
          accessibilityTags: <String>['priority'],
          hints: <String, Object?>{'tier': 'front'},
        );
        const changedTypeEl = LayoutElement(
          id: 'e1',
          elementTypeKey: 'sleeper_capsule',
          isBookable: true,
          seatCode: 'A1',
          seatCategory: 'business',
          row: 1,
          column: 0,
          rowSpan: 1,
          colSpan: 1,
          localizedLabels: <String, String>{'en': 'Seat A1'},
          accessibilityTags: <String>['priority'],
          hints: <String, Object?>{'tier': 'front'},
        );

        expect(baseEl, isNot(equals(changedSpanEl)));
        expect(baseEl, isNot(equals(changedTypeEl)));

        // Equivalent GridDeckConfig vs legacy rows/columns projections compare equal.
        const legacyGridDeck = DeckLayout(
          id: 'd1',
          deckOrder: 0,
          rendererKind: LayoutRendererKind.grid,
          rows: 4,
          columns: 4,
          elements: <LayoutElement>[],
        );
        const configGridDeck = DeckLayout(
          id: 'd1',
          deckOrder: 0,
          renderMode: DeckRenderMode.grid,
          gridConfig: GridDeckConfig(rows: 4, columns: 4),
          elements: <LayoutElement>[],
        );
        expect(legacyGridDeck, equals(configGridDeck));

        // Revision & schemaVersion differences affect BusLayout equality.
        const layoutRev1 = BusLayout(
          id: 'l1',
          schemaVersion: 1,
          revision: 1,
          rendererKind: LayoutRendererKind.grid,
          decks: <DeckLayout>[legacyGridDeck],
        );
        const layoutRev2 = BusLayout(
          id: 'l1',
          schemaVersion: 1,
          revision: 2,
          rendererKind: LayoutRendererKind.grid,
          decks: <DeckLayout>[legacyGridDeck],
        );
        expect(layoutRev1, isNot(equals(layoutRev2)));

        // Validation report value objects distinguish errors from warnings.
        const report = LayoutValidationReport(
          layout: layoutRev1,
          issues: <LayoutValidationIssue>[
            LayoutValidationIssue(
              severity: LayoutValidationSeverity.warning,
              code: 'small_tap_target',
              deckId: 'd1',
              elementId: 'e1',
            ),
          ],
        );
        expect(report.isValid, isTrue);
        expect(report.hasWarnings, isTrue);
        expect(report.errors, isEmpty);
        expect(report.warnings.length, 1);

        const failedReport = LayoutValidationReport(
          issues: <LayoutValidationIssue>[
            LayoutValidationIssue(
              severity: LayoutValidationSeverity.error,
              code: 'overlapping_layout_elements',
              deckId: 'd1',
              elementId: 'e1',
              debugMessage: 'Element overlaps neighbor',
            ),
          ],
        );
        expect(failedReport.isValid, isFalse);
        expect(failedReport.errors.length, 1);
      },
    );

    group('LayoutElement elementTypeKey & knownType edge-case safety', () {
      test('whitespace-only elementTypeKey with type null does not throw', () {
        const whitespaceElement = LayoutElement(
          id: 'ws_1',
          elementTypeKey: '   ',
          row: 0,
          column: 0,
        );

        expect(whitespaceElement.elementTypeKey, '');
        expect(whitespaceElement.knownType, isNull);
        expect(whitespaceElement.isKnownType, isFalse);
        expect(whitespaceElement.isBookable, isFalse);
        expect(whitespaceElement.type, LayoutElementType.aisle);
      });

      test(
        'empty elementTypeKey with type null triggers constructor assert without crashing getters if skipped',
        () {
          expect(
            () => LayoutElement(
              id: 'empty_key_1',
              elementTypeKey: '',
              row: 0,
              column: 0,
            ),
            throwsAssertionError,
          );
        },
      );

      test('known legacy type without elementTypeKey derives key and enum', () {
        const legacyToilet = LayoutElement(
          id: 'wc_1',
          type: LayoutElementType.toilet,
          row: 4,
          column: 0,
        );

        expect(legacyToilet.elementTypeKey, 'toilet');
        expect(legacyToilet.knownType, LayoutElementType.toilet);
        expect(legacyToilet.isKnownType, isTrue);
        expect(legacyToilet.isBookable, isFalse);
        expect(legacyToilet.type, LayoutElementType.toilet);
      });

      test(
        'unknown non-empty elementTypeKey preserves string without coercing to known enum',
        () {
          const unknownSuite = LayoutElement(
            id: 'suite_1',
            elementTypeKey: '  vip_sleeper_pod  ',
            isBookable: true,
            seatCode: 'V1',
          );

          expect(unknownSuite.elementTypeKey, 'vip_sleeper_pod');
          expect(unknownSuite.knownType, isNull);
          expect(unknownSuite.isKnownType, isFalse);
          expect(unknownSuite.isBookable, isTrue);
          expect(unknownSuite.type, LayoutElementType.seat);
        },
      );

      test(
        'conflicting type and non-empty elementTypeKey gives canonical precedence to elementTypeKey',
        () {
          const unknownTakesPrecedence = LayoutElement(
            id: 'conflict_1',
            type: LayoutElementType.door,
            elementTypeKey: 'emergency_exit',
            row: 2,
            column: 4,
          );

          expect(unknownTakesPrecedence.elementTypeKey, 'emergency_exit');
          expect(unknownTakesPrecedence.knownType, isNull);
          expect(unknownTakesPrecedence.isKnownType, isFalse);
          expect(unknownTakesPrecedence.isBookable, isFalse);

          const knownKeyTakesPrecedence = LayoutElement(
            id: 'conflict_2',
            type: LayoutElementType.door,
            elementTypeKey: 'seat',
            seatCode: 'A1',
            row: 1,
            column: 0,
          );

          expect(knownKeyTakesPrecedence.elementTypeKey, 'seat');
          expect(knownKeyTakesPrecedence.knownType, LayoutElementType.seat);
          expect(knownKeyTakesPrecedence.isKnownType, isTrue);
          expect(knownKeyTakesPrecedence.isBookable, isTrue);
        },
      );
    });
  });
}
