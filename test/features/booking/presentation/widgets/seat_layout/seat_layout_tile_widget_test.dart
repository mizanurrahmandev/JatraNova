import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/features/booking/domain/entities/bus_layout.dart';
import 'package:jatra_nova/features/booking/domain/entities/trip_seat_entity.dart';
import 'package:jatra_nova/features/booking/presentation/widgets/seat_layout/bus_layout_renderer.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  TripSeatEntity makeSeat(
    String code, {
    SeatAvailabilityStatus status = SeatAvailabilityStatus.available,
  }) {
    return TripSeatEntity(
      id: 'seat_$code',
      tripId: 'trip_1',
      seatNumber: code,
      seatClass: 'standard',
      status: status,
    );
  }

  LayoutElement makeElement(
    String code, {
    LayoutElementType type = LayoutElementType.seat,
    Map<String, Object?> hints = const <String, Object?>{},
  }) {
    return LayoutElement(
      id: 'el_$code',
      type: type,
      seatCode: code,
      hints: hints,
    );
  }

  Future<void> pumpTile(
    WidgetTester tester, {
    required Size tileSize,
    Size viewportSize = const Size(375, 812),
    required LayoutElement element,
    required TripSeatEntity tripSeat,
    bool isSelected = false,
    bool isInteractive = true,
    bool compact = true,
    VoidCallback? onTap,
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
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
        builder: (_, _) => MediaQuery(
          data: MediaQueryData(
            size: viewportSize,
            textScaler: TextScaler.linear(textScale),
          ),
          child: MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: tileSize.width,
                  height: tileSize.height,
                  child: SeatLayoutTileWidget(
                    element: element,
                    tripSeat: tripSeat,
                    isSelected: isSelected,
                    isInteractive: isInteractive,
                    compact: compact,
                    onTap: onTap ?? () {},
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

  group('SeatLayoutTileWidget internal metrics stabilization', () {
    testWidgets(
      '1. renders compact 44x44 small tile cleanly without RenderFlex overflow',
      (WidgetTester tester) async {
        var tapped = 0;
        await pumpTile(
          tester,
          tileSize: const Size(44, 44),
          element: makeElement('A1'),
          tripSeat: makeSeat('A1'),
          onTap: () => tapped++,
        );

        expect(tester.takeException(), isNull);
        final inkKey = find.byKey(const Key('seat_tile_seat_A1'));
        expect(inkKey, findsOneWidget);
        expect(tester.getSize(inkKey), const Size(44, 44));

        final text = tester.widget<Text>(find.text('A1'));
        expect(text.style?.fontSize, greaterThanOrEqualTo(9.5));

        final icon = tester.widget<Icon>(find.byType(Icon));
        expect(icon.size, greaterThanOrEqualTo(10.0));

        await tester.tap(inkKey);
        await tester.pump();
        expect(tapped, 1);
      },
    );

    testWidgets(
      '2. standard 68x69 tile uses proportional padding, border radius, icon, and typography',
      (WidgetTester tester) async {
        await pumpTile(
          tester,
          tileSize: const Size(68, 69),
          viewportSize: const Size(375, 812),
          element: makeElement('B2'),
          tripSeat: makeSeat('B2'),
        );

        expect(tester.takeException(), isNull);
        expect(
          find.descendant(
            of: find.byType(SeatLayoutTileWidget),
            matching: find.byType(FittedBox),
          ),
          findsNothing,
        );

        final container = tester.widget<Container>(
          find.descendant(
            of: find.byType(SeatLayoutTileWidget),
            matching: find.byType(Container),
          ),
        );
        final padding = container.padding! as EdgeInsets;
        expect(padding.left, closeTo(5.44, 0.01));
        expect(padding.top, closeTo(4.83, 0.01));

        final decoration = container.decoration! as BoxDecoration;
        expect(decoration.borderRadius, BorderRadius.circular(10.0));

        final icon = tester.widget<Icon>(find.byType(Icon));
        expect(icon.size, closeTo(17.0, 0.01));

        final text = tester.widget<Text>(find.text('B2'));
        expect(text.style?.fontSize, closeTo(11.9, 0.01));
      },
    );

    testWidgets(
      '3. large 1080x2340 viewport with unchanged 68x69 physical tile keeps identical internal metrics (no 2.88x ScreenUtil inflation)',
      (WidgetTester tester) async {
        await pumpTile(
          tester,
          tileSize: const Size(68, 69),
          viewportSize: const Size(1080, 2340),
          element: makeElement('C3'),
          tripSeat: makeSeat('C3'),
        );

        expect(tester.takeException(), isNull);

        final container = tester.widget<Container>(
          find.descendant(
            of: find.byType(SeatLayoutTileWidget),
            matching: find.byType(Container),
          ),
        );
        final padding = container.padding! as EdgeInsets;
        expect(padding.left, closeTo(5.44, 0.01));
        expect(padding.top, closeTo(4.83, 0.01));
        expect(padding.horizontal, lessThan(12.0));

        final decoration = container.decoration! as BoxDecoration;
        expect(decoration.borderRadius, BorderRadius.circular(10.0));

        final icon = tester.widget<Icon>(find.byType(Icon));
        expect(icon.size, closeTo(17.0, 0.01));

        final text = tester.widget<Text>(find.text('C3'));
        expect(text.style?.fontSize, closeTo(11.9, 0.01));
      },
    );

    testWidgets(
      '4. long seat identifiers (UPPER-12B, SL-10A) enforce minimum readable font floor, use ellipsis, keep full Semantics/Tooltip, and never overflow in vertical or horizontal tiles',
      (WidgetTester tester) async {
        final semanticsHandle = tester.ensureSemantics();

        for (final code in const <String>['UPPER-12B', 'SL-10A']) {
          for (final config
              in const <({Size size, Map<String, Object?> hints})>[
                (size: Size(68, 69), hints: <String, Object?>{}),
                (
                  size: Size(76, 44),
                  hints: <String, Object?>{'orientation': 'horizontal'},
                ),
              ]) {
            await pumpTile(
              tester,
              tileSize: config.size,
              element: makeElement(
                code,
                type: LayoutElementType.sleeper,
                hints: config.hints,
              ),
              tripSeat: makeSeat(code),
            );

            expect(tester.takeException(), isNull);

            final text = tester.widget<Text>(find.text(code));
            expect(text.maxLines, 1);
            expect(text.overflow, TextOverflow.ellipsis);
            expect(text.style?.fontSize, greaterThanOrEqualTo(9.5));

            final tooltip = tester.widget<Tooltip>(
              find.descendant(
                of: find.byType(SeatLayoutTileWidget),
                matching: find.byType(Tooltip),
              ),
            );
            expect(tooltip.message, code);

            final semanticsWidget = find.descendant(
              of: find.byType(SeatLayoutTileWidget),
              matching: find.byWidgetPredicate(
                (Widget w) => w is Semantics && w.properties.button == true,
              ),
            );
            expect(tester.getSemantics(semanticsWidget).label, contains(code));
          }
        }
        semanticsHandle.dispose();
      },
    );

    testWidgets(
      '5. sleeper tile uses sleeper corner radius/icon and honors vertical and horizontal orientation without distortion',
      (WidgetTester tester) async {
        // Vertical sleeper -> RotatedBox + Column
        await pumpTile(
          tester,
          tileSize: const Size(76, 56),
          element: makeElement(
            'U1',
            type: LayoutElementType.sleeper,
            hints: const <String, Object?>{'orientation': 'vertical'},
          ),
          tripSeat: makeSeat('U1'),
        );
        expect(tester.takeException(), isNull);
        expect(
          find.descendant(
            of: find.byType(SeatLayoutTileWidget),
            matching: find.byType(RotatedBox),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(SeatLayoutTileWidget),
            matching: find.byType(Column),
          ),
          findsOneWidget,
        );
        final vContainer = tester.widget<Container>(
          find.descendant(
            of: find.byType(SeatLayoutTileWidget),
            matching: find.byType(Container),
          ),
        );
        final vDec = vContainer.decoration! as BoxDecoration;
        expect(vDec.borderRadius, BorderRadius.circular(56 * 0.19));

        // Horizontal sleeper -> Row without RotatedBox
        await pumpTile(
          tester,
          tileSize: const Size(96, 56),
          element: makeElement(
            'U2',
            type: LayoutElementType.sleeper,
            hints: const <String, Object?>{'orientation': 'horizontal'},
          ),
          tripSeat: makeSeat('U2'),
        );
        expect(tester.takeException(), isNull);
        expect(
          find.descendant(
            of: find.byType(SeatLayoutTileWidget),
            matching: find.byType(RotatedBox),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(SeatLayoutTileWidget),
            matching: find.byType(Row),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      '6 & 7. preserves available, selected, booked, heldBySelf, heldByOther, blocked, and disabled interaction states',
      (WidgetTester tester) async {
        var tapCount = 0;

        // Selected -> AppColors.primary background & 2.0 border
        await pumpTile(
          tester,
          tileSize: const Size(60, 62),
          element: makeElement('S1'),
          tripSeat: makeSeat('S1'),
          isSelected: true,
          onTap: () => tapCount++,
        );
        final selectedMaterial = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(SeatLayoutTileWidget),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(selectedMaterial.color, AppColors.primary);
        final selectedBox =
            tester
                    .widget<Container>(
                      find.descendant(
                        of: find.byType(SeatLayoutTileWidget),
                        matching: find.byType(Container),
                      ),
                    )
                    .decoration!
                as BoxDecoration;
        expect((selectedBox.border! as Border).top.width, 2.0);
        await tester.tap(find.byKey(const Key('seat_tile_seat_S1')));
        await tester.pump();
        expect(tapCount, 1);

        // heldBySelf -> interactive
        await pumpTile(
          tester,
          tileSize: const Size(60, 62),
          element: makeElement('S2'),
          tripSeat: makeSeat('S2', status: SeatAvailabilityStatus.heldBySelf),
          onTap: () => tapCount++,
        );
        await tester.tap(find.byKey(const Key('seat_tile_seat_S2')));
        await tester.pump();
        expect(tapCount, 2);

        // Non-selectable states + disabled (isInteractive: false)
        for (final entry
            in const <
              ({SeatAvailabilityStatus status, bool interactive, String code})
            >[
              (
                status: SeatAvailabilityStatus.booked,
                interactive: true,
                code: 'S3',
              ),
              (
                status: SeatAvailabilityStatus.heldByOther,
                interactive: true,
                code: 'S4',
              ),
              (
                status: SeatAvailabilityStatus.blocked,
                interactive: true,
                code: 'S5',
              ),
              (
                status: SeatAvailabilityStatus.available,
                interactive: false,
                code: 'S6',
              ),
            ]) {
          await pumpTile(
            tester,
            tileSize: const Size(60, 62),
            element: makeElement(entry.code),
            tripSeat: makeSeat(entry.code, status: entry.status),
            isInteractive: entry.interactive,
            onTap: () => tapCount++,
          );
          final inkWell = tester.widget<InkWell>(
            find.byKey(Key('seat_tile_seat_${entry.code}')),
          );
          expect(inkWell.onTap, isNull);
          await tester.tap(find.byKey(Key('seat_tile_seat_${entry.code}')));
          await tester.pump();
        }
        expect(tapCount, 2);
      },
    );

    testWidgets(
      '8 & 9. preserves Light/Dark theme colors and English/Bangla semantic status labels cleanly',
      (WidgetTester tester) async {
        // Light + English
        final semanticsHandle = tester.ensureSemantics();

        await pumpTile(
          tester,
          tileSize: const Size(68, 69),
          element: makeElement('D1'),
          tripSeat: makeSeat('D1'),
          themeMode: ThemeMode.light,
          locale: const Locale('en'),
        );
        final lightContext = tester.element(find.byType(SeatLayoutTileWidget));
        final enL10n = AppLocalizations.of(lightContext)!;
        expect(
          tester.widget<Text>(find.text('D1')).style?.color,
          AppColors.onboardingHeadingNavy,
        );
        final d1Semantics = find.descendant(
          of: find.byType(SeatLayoutTileWidget),
          matching: find.byWidgetPredicate(
            (Widget w) => w is Semantics && w.properties.button == true,
          ),
        );
        expect(
          tester.getSemantics(d1Semantics).label,
          'D1, ${enL10n.legendAvailable}',
        );

        // Dark + Bangla + Reserved by other
        await pumpTile(
          tester,
          tileSize: const Size(68, 69),
          viewportSize: const Size(1080, 2340),
          element: makeElement('D2'),
          tripSeat: makeSeat('D2', status: SeatAvailabilityStatus.heldByOther),
          themeMode: ThemeMode.dark,
          locale: const Locale('bn'),
        );
        expect(tester.takeException(), isNull);
        final darkContext = tester.element(find.byType(SeatLayoutTileWidget));
        final bnL10n = AppLocalizations.of(darkContext)!;
        expect(
          tester.widget<Text>(find.text('D2')).style?.color,
          AppColors.warning,
        );
        final d2Semantics = find.descendant(
          of: find.byType(SeatLayoutTileWidget),
          matching: find.byWidgetPredicate(
            (Widget w) => w is Semantics && w.properties.button == true,
          ),
        );
        expect(
          tester.getSemantics(d2Semantics).label,
          'D2, ${bnL10n.legendHeldByOther}',
        );
        semanticsHandle.dispose();
      },
    );
  });
}
