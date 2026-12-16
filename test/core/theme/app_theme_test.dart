import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/app.dart';
import 'package:jatra_nova/core/database/app_database.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_event.dart';
import 'package:jatra_nova/core/theme/app_colors.dart';
import 'package:jatra_nova/core/theme/app_text_styles.dart';
import 'package:jatra_nova/core/theme/app_theme.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:jatra_nova/core/utils/session_bloc.dart';
import 'package:jatra_nova/core/utils/session_event.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('AppColors canonical tokens & backward-compatible aliases', () {
    test('retains Home visual source-of-truth tokens and aliases', () {
      expect(AppColors.lightScaffold, const Color(0xFFF2F7FD));
      expect(AppColors.lightSurface, const Color(0xFFFFFFFF));
      expect(AppColors.primary, const Color(0xFF123B70));
      expect(AppColors.secondary, const Color(0xFF1976D2));
      expect(AppColors.accent, const Color(0xFF14BBA6));
      expect(AppColors.ctaNavy, const Color(0xFF092854));
      expect(AppColors.lightTextPrimary, const Color(0xFF0A2246));
      expect(AppColors.lightTextMuted, const Color(0xFF64748B));
      expect(AppColors.lightCardBorder, const Color(0xFFE2E8F0));
      expect(AppColors.heroGradientStart, const Color(0xFF0A2E6E));
      expect(AppColors.heroGradientEnd, const Color(0xFF1976D2));

      // Compatibility aliases map identically to canonical tokens.
      expect(AppColors.onboardingBackgroundFallback, AppColors.lightScaffold);
      expect(AppColors.onboardingHeadingNavy, AppColors.lightTextPrimary);
      expect(AppColors.onboardingSubtitleSlate, AppColors.lightTextSecondary);
      expect(AppColors.onboardingButtonNavy, AppColors.ctaNavy);
      expect(AppColors.homeHeroStart, AppColors.heroGradientStart);
      expect(AppColors.homeHeroEnd, AppColors.heroGradientEnd);
      expect(AppColors.homeIconBgBlue, AppColors.lightIconBgBlue);
      expect(AppColors.homeIconBgTeal, AppColors.lightIconBgTeal);
      expect(AppColors.homeDemoBadgeBg, AppColors.lightBadgeInfoBg);
      expect(AppColors.homeTextMuted, AppColors.lightTextMuted);
      expect(AppColors.homeSurfaceBorder, AppColors.lightCardBorder);
    });
  });

  group('AppTheme.light & AppTheme.dark', () {
    test('defines expected Light ColorScheme and scaffold background', () {
      final theme = AppTheme.light;
      final cs = theme.colorScheme;

      expect(theme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, AppColors.lightScaffold);
      expect(cs.primary, AppColors.primary);
      expect(cs.onPrimary, AppColors.white);
      expect(cs.secondary, AppColors.secondary);
      expect(cs.tertiary, AppColors.accent);
      expect(cs.error, AppColors.error);
      expect(cs.surface, AppColors.lightSurface);
      expect(cs.onSurface, AppColors.lightTextPrimary);
      expect(cs.onSurfaceVariant, AppColors.lightTextMuted);
      expect(cs.outline, AppColors.lightCardBorder);
      expect(cs.outlineVariant, AppColors.lightDivider);
    });

    test('defines expected Dark ColorScheme and scaffold contrast', () {
      final theme = AppTheme.dark;
      final cs = theme.colorScheme;

      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, AppColors.darkScaffold);
      expect(cs.primary, AppColors.secondary);
      expect(cs.secondary, AppColors.accent);
      expect(cs.tertiary, AppColors.accent);
      expect(cs.error, AppColors.error);
      expect(cs.surface, AppColors.darkSurface);
      expect(cs.surfaceContainerHigh, AppColors.darkSurfaceSecondary);
      expect(cs.surfaceContainerHighest, AppColors.darkSurfaceSecondary);
      expect(cs.onSurface, AppColors.darkTextPrimary);
      expect(cs.onSurfaceVariant, AppColors.darkTextMuted);
      expect(cs.outline, AppColors.darkCardBorder);
      expect(cs.outlineVariant, AppColors.darkDivider);
      expect(theme.scaffoldBackgroundColor, isNot(cs.surface));
    });

    test(
      'configures solid zero-elevation 1px outlined CardThemeData in both themes',
      () {
        for (final entry in <(ThemeData, Color, Color)>[
          (AppTheme.light, AppColors.lightSurface, AppColors.lightCardBorder),
          (AppTheme.dark, AppColors.darkSurface, AppColors.darkCardBorder),
        ]) {
          final (theme, expectedSurface, expectedBorder) = entry;
          final cardTheme = theme.cardTheme;

          expect(cardTheme.color, expectedSurface);
          expect(cardTheme.surfaceTintColor, Colors.transparent);
          expect(cardTheme.shadowColor, Colors.transparent);
          expect(cardTheme.elevation, 0);
          expect(cardTheme.margin, EdgeInsets.zero);

          final shape = cardTheme.shape! as RoundedRectangleBorder;
          expect(shape.borderRadius, BorderRadius.circular(16));
          expect(shape.side.color, expectedBorder);
          expect(shape.side.width, 1);
        }
      },
    );

    test('configures ElevatedButton and OutlinedButton themes', () {
      final lightElevated = AppTheme.light.elevatedButtonTheme.style!;
      expect(
        lightElevated.backgroundColor?.resolve(<WidgetState>{}),
        AppColors.primary,
      );
      expect(
        lightElevated.backgroundColor?.resolve(<WidgetState>{
          WidgetState.disabled,
        }),
        AppColors.lightDisabledBackground,
      );
      expect(
        lightElevated.foregroundColor?.resolve(<WidgetState>{
          WidgetState.disabled,
        }),
        AppColors.lightDisabledForeground,
      );
      expect(lightElevated.elevation?.resolve(<WidgetState>{}), 0);

      final darkElevated = AppTheme.dark.elevatedButtonTheme.style!;
      expect(
        darkElevated.backgroundColor?.resolve(<WidgetState>{}),
        AppColors.secondary,
      );
      expect(
        darkElevated.backgroundColor?.resolve(<WidgetState>{
          WidgetState.disabled,
        }),
        AppColors.darkDisabledBackground,
      );

      final lightOutlined = AppTheme.light.outlinedButtonTheme.style!;
      expect(
        lightOutlined.foregroundColor?.resolve(<WidgetState>{}),
        AppColors.primary,
      );
      expect(
        lightOutlined.side?.resolve(<WidgetState>{})?.color,
        AppColors.lightCardBorder,
      );

      final darkOutlined = AppTheme.dark.outlinedButtonTheme.style!;
      expect(
        darkOutlined.foregroundColor?.resolve(<WidgetState>{}),
        AppColors.darkTextPrimary,
      );
      expect(
        darkOutlined.side?.resolve(<WidgetState>{})?.color,
        AppColors.darkCardBorder,
      );
    });

    test('configures InputDecorationTheme, DividerTheme, and DialogTheme', () {
      final lightInput = AppTheme.light.inputDecorationTheme;
      expect(lightInput.filled, isTrue);
      expect(lightInput.fillColor, AppColors.lightSurface);
      expect(
        (lightInput.enabledBorder! as OutlineInputBorder).borderSide.color,
        AppColors.lightCardBorder,
      );
      expect(
        (lightInput.focusedBorder! as OutlineInputBorder).borderSide.color,
        AppColors.secondary,
      );
      expect(
        (lightInput.errorBorder! as OutlineInputBorder).borderSide.color,
        AppColors.error,
      );
      expect(
        (lightInput.disabledBorder! as OutlineInputBorder).borderSide.color,
        AppColors.lightDivider,
      );

      final darkInput = AppTheme.dark.inputDecorationTheme;
      expect(darkInput.filled, isTrue);
      expect(darkInput.fillColor, AppColors.darkSurfaceSecondary);
      expect(
        (darkInput.enabledBorder! as OutlineInputBorder).borderSide.color,
        AppColors.darkCardBorder,
      );
      expect(
        (darkInput.disabledBorder! as OutlineInputBorder).borderSide.color,
        AppColors.darkDivider,
      );

      expect(AppTheme.light.dividerTheme.color, AppColors.lightDivider);
      expect(AppTheme.dark.dividerTheme.color, AppColors.darkDivider);
      expect(
        AppTheme.light.dialogTheme.backgroundColor,
        AppColors.lightSurface,
      );
      expect(AppTheme.dark.dialogTheme.backgroundColor, AppColors.darkSurface);
      expect(AppTheme.light.dialogTheme.elevation, 0);
      expect(AppTheme.dark.dialogTheme.elevation, 0);
    });

    test(
      'configures ChipThemeData, BottomSheetThemeData, SnackBarThemeData, and SystemUiOverlayStyle in Light and Dark',
      () {
        final lightChip = AppTheme.light.chipTheme;
        expect(lightChip.backgroundColor, AppColors.lightSurfaceSecondary);
        expect(lightChip.selectedColor, AppColors.languageCardSelectedFill);
        expect(lightChip.side?.color, AppColors.lightCardBorder);
        expect(lightChip.labelStyle?.color, AppColors.lightTextPrimary);
        expect(lightChip.elevation, 0);

        final darkChip = AppTheme.dark.chipTheme;
        expect(darkChip.backgroundColor, AppColors.darkSurfaceSecondary);
        expect(darkChip.selectedColor, AppColors.darkNavSelectedPill);
        expect(darkChip.side?.color, AppColors.darkCardBorder);
        expect(darkChip.labelStyle?.color, AppColors.darkTextPrimary);
        expect(darkChip.elevation, 0);

        final lightSheet = AppTheme.light.bottomSheetTheme;
        expect(lightSheet.backgroundColor, AppColors.lightSurface);
        expect(lightSheet.modalBackgroundColor, AppColors.lightSurface);
        expect(lightSheet.elevation, 0);
        expect(lightSheet.modalElevation, 0);

        final darkSheet = AppTheme.dark.bottomSheetTheme;
        expect(darkSheet.backgroundColor, AppColors.darkSurface);
        expect(darkSheet.modalBackgroundColor, AppColors.darkSurface);
        expect(darkSheet.elevation, 0);
        expect(darkSheet.modalElevation, 0);

        final lightSnack = AppTheme.light.snackBarTheme;
        expect(lightSnack.behavior, SnackBarBehavior.floating);
        expect(lightSnack.backgroundColor, AppColors.primary);
        expect(lightSnack.contentTextStyle?.color, AppColors.white);
        expect(lightSnack.actionTextColor, AppColors.accent);
        expect(lightSnack.elevation, 0);

        final darkSnack = AppTheme.dark.snackBarTheme;
        expect(darkSnack.behavior, SnackBarBehavior.floating);
        expect(darkSnack.backgroundColor, AppColors.darkSurfaceSecondary);
        expect(darkSnack.contentTextStyle?.color, AppColors.white);
        expect(darkSnack.actionTextColor, AppColors.accent);
        expect(darkSnack.elevation, 0);

        expect(
          AppTheme.light.appBarTheme.systemOverlayStyle,
          AppTheme.lightSystemUiOverlayStyle,
        );
        expect(
          AppTheme.dark.appBarTheme.systemOverlayStyle,
          AppTheme.darkSystemUiOverlayStyle,
        );
        expect(
          AppTheme.systemUiOverlayStyleFor(
            Brightness.light,
          ).statusBarIconBrightness,
          Brightness.dark,
        );
        expect(
          AppTheme.systemUiOverlayStyleFor(
            Brightness.dark,
          ).statusBarIconBrightness,
          Brightness.light,
        );
        expect(
          AppTheme.systemUiOverlayStyleFor(
            Brightness.light,
          ).systemNavigationBarColor,
          AppColors.lightSurface,
        );
        expect(
          AppTheme.systemUiOverlayStyleFor(
            Brightness.dark,
          ).systemNavigationBarColor,
          AppColors.darkSurface,
        );
      },
    );
  });

  group('AppTextStyles & EN/BN compatibility', () {
    testWidgets(
      'exposes all semantic AppTextStyles via Theme.of(context).textTheme in Light and Dark',
      (WidgetTester tester) async {
        for (final entry in <(ThemeData, Color, Color)>[
          (
            AppTheme.light,
            AppColors.lightTextPrimary,
            AppColors.lightTextMuted,
          ),
          (AppTheme.dark, AppColors.darkTextPrimary, AppColors.darkTextMuted),
        ]) {
          final (theme, expectedPrimary, expectedMuted) = entry;
          late BuildContext captured;

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Builder(
                builder: (BuildContext context) {
                  captured = context;
                  return const SizedBox.shrink();
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          final textTheme = Theme.of(captured).textTheme;
          expect(AppTextStyles.displayHero(captured), textTheme.displaySmall);
          expect(AppTextStyles.headline(captured), textTheme.headlineSmall);
          expect(AppTextStyles.sectionTitle(captured), textTheme.titleLarge);
          expect(AppTextStyles.cardTitle(captured), textTheme.titleMedium);
          expect(AppTextStyles.bodyLarge(captured), textTheme.bodyLarge);
          expect(AppTextStyles.bodyMedium(captured), textTheme.bodyMedium);
          expect(AppTextStyles.bodySmall(captured), textTheme.bodySmall);
          expect(AppTextStyles.label(captured), textTheme.labelMedium);
          expect(AppTextStyles.caption(captured), textTheme.labelSmall);
          expect(AppTextStyles.buttonLabel(captured), textTheme.labelLarge);

          expect(AppTextStyles.displayHero(captured).color, expectedPrimary);
          expect(AppTextStyles.sectionTitle(captured).color, expectedPrimary);
          expect(AppTextStyles.caption(captured).color, expectedMuted);
        }
      },
    );

    testWidgets(
      'renders English and Bangla typography cleanly in Light and Dark themes on 320x640 and 375x812',
      (WidgetTester tester) async {
        for (final size in const <Size>[Size(320, 640), Size(375, 812)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          for (final theme in <ThemeData>[AppTheme.light, AppTheme.dark]) {
            for (final locale in const <Locale>[Locale('en'), Locale('bn')]) {
              await tester.pumpWidget(
                MaterialApp(
                  theme: theme,
                  locale: locale,
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  home: Builder(
                    builder: (BuildContext context) {
                      final l10n = AppLocalizations.of(context)!;
                      return Scaffold(
                        body: SingleChildScrollView(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    l10n.appName,
                                    style: AppTextStyles.displayHero(context),
                                  ),
                                  Text(
                                    l10n.popularRoutes,
                                    style: AppTextStyles.sectionTitle(context),
                                  ),
                                  Text(
                                    l10n.searchBuses,
                                    style: AppTextStyles.cardTitle(context),
                                  ),
                                  Text(
                                    l10n.appTagline,
                                    style: AppTextStyles.bodyMedium(context),
                                  ),
                                  Text(
                                    l10n.demoBadge,
                                    style: AppTextStyles.caption(context),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
          }
        }
      },
    );
  });

  group('JatraNovaApp centralized system UI overlay', () {
    setUpAll(() {
      sqfliteFfiInit();
    });

    setUp(() async {
      await getIt.reset();
      await AppDatabase.configureForTesting(
        databaseFactory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await configureInjection();
      await getIt<IPreferencesService>().setOnboardingCompleted(true);
      getIt<LocaleBloc>().add(const LocaleInitialized());
      getIt<ThemeBloc>().add(const ThemeInitialized());
      getIt<SessionBloc>().add(const SessionRestored());
    });

    tearDown(() async {
      await getIt.reset();
      await AppDatabase.resetConfiguration();
    });

    testWidgets(
      'updates root AnnotatedRegion SystemUiOverlayStyle on runtime Light/Dark/System switches',
      (WidgetTester tester) async {
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;

        await tester.pumpWidget(const JatraNovaApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1600));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)),
        );
        await tester.pumpAndSettle();

        AnnotatedRegion<SystemUiOverlayStyle> rootRegion() =>
            tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
              find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
            );

        expect(rootRegion().value, AppTheme.lightSystemUiOverlayStyle);

        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.dark));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        expect(rootRegion().value, AppTheme.darkSystemUiOverlayStyle);

        getIt<ThemeBloc>().add(const ThemeChanged(ThemeMode.system));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
        expect(rootRegion().value, AppTheme.darkSystemUiOverlayStyle);

        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        await tester.pumpAndSettle();
        expect(rootRegion().value, AppTheme.lightSystemUiOverlayStyle);
      },
    );
  });
}
