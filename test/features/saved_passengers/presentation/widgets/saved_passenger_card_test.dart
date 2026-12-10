import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/constants/app_constants.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/widgets/app_card.dart';
import 'package:jatra_nova/core/widgets/app_status_badge.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_entity.dart';
import 'package:jatra_nova/features/saved_passengers/domain/entities/saved_passenger_relationship.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/widgets/saved_passenger_card.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

void main() {
  final passenger = SavedPassengerEntity(
    id: 'sp_1',
    userId: 'user_rahim',
    fullName: 'Sadia Rahman',
    displayName: 'Apa',
    mobile: '01711223344',
    email: 'sadia@jatranova.demo',
    relationshipLabel: SavedPassengerRelationships.sibling,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );

  Widget buildHarness(Widget child, {ThemeData? theme}) {
    return ScreenUtilInit(
      designSize: const Size(
        AppConstants.designWidth,
        AppConstants.designHeight,
      ),
      builder: (_, _) => MaterialApp(
        theme: theme ?? AppTheme.light,
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: Center(child: child)),
      ),
    );
  }

  group('SavedPassengerCard', () {
    testWidgets(
      'uses AppCard foundation without shadow and fires Edit/Delete callbacks',
      (WidgetTester tester) async {
        var edits = 0;
        var deletes = 0;

        for (final entry in <(ThemeData, Color, Color)>[
          (AppTheme.light, AppColors.lightSurface, AppColors.lightCardBorder),
          (AppTheme.dark, AppColors.darkSurface, AppColors.darkCardBorder),
        ]) {
          final (theme, expectedSurface, expectedBorder) = entry;
          await tester.pumpWidget(
            buildHarness(
              SavedPassengerCard(
                passenger: passenger,
                onEdit: () => edits++,
                onDelete: () => deletes++,
              ),
              theme: theme,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(AppCard), findsOneWidget);
          expect(find.byType(AppStatusBadge), findsOneWidget);
          expect(find.text('Apa'), findsOneWidget);
          expect(find.text('Sadia Rahman'), findsOneWidget);
          expect(find.text('01711223344'), findsOneWidget);
          expect(find.text('sadia@jatranova.demo'), findsOneWidget);

          final cardMaterial = tester.widget<Material>(
            find
                .descendant(
                  of: find.byKey(const Key('saved_passenger_card_sp_1')),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(cardMaterial.color, expectedSurface);
          expect(cardMaterial.elevation, 0);
          expect(cardMaterial.shadowColor, Colors.transparent);
          final shape = cardMaterial.shape! as RoundedRectangleBorder;
          expect(shape.side.color, expectedBorder);
        }

        await tester.tap(find.byKey(const Key('saved_passenger_edit_sp_1')));
        await tester.tap(find.byKey(const Key('saved_passenger_delete_sp_1')));
        await tester.pump();
        expect(edits, 1);
        expect(deletes, 1);
      },
    );

    testWidgets('disables Edit and Delete buttons when isBusy is true', (
      WidgetTester tester,
    ) async {
      var edits = 0;
      var deletes = 0;

      await tester.pumpWidget(
        buildHarness(
          SavedPassengerCard(
            passenger: passenger,
            isBusy: true,
            onEdit: () => edits++,
            onDelete: () => deletes++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('saved_passenger_edit_sp_1')));
      await tester.tap(find.byKey(const Key('saved_passenger_delete_sp_1')));
      await tester.pump();
      expect(edits, 0);
      expect(deletes, 0);
    });
  });
}
