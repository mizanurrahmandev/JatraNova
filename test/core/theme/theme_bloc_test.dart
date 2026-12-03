import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jatra_nova/core/theme/theme_bloc.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/theme/theme_state.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late IPreferencesService preferencesService;
  late ThemeBloc themeBloc;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    preferencesService = PreferencesServiceImpl(prefs);
    themeBloc = ThemeBloc(preferencesService);
  });

  tearDown(() async {
    await themeBloc.close();
  });

  group('ThemeBloc', () {
    test('defaults to ThemeMode.light', () {
      expect(themeBloc.state, const ThemeState(themeMode: ThemeMode.light));
    });

    test('loads persisted dark and system theme on initialization', () async {
      await preferencesService.setThemeMode('dark');
      themeBloc.add(const ThemeInitialized());
      await expectLater(
        themeBloc.stream,
        emits(const ThemeState(themeMode: ThemeMode.dark)),
      );

      await preferencesService.setThemeMode('system');
      themeBloc.add(const ThemeInitialized());
      await expectLater(
        themeBloc.stream,
        emits(const ThemeState(themeMode: ThemeMode.system)),
      );
    });

    test('persists theme changes across restart and session clear', () async {
      themeBloc.add(const ThemeChanged(ThemeMode.dark));
      await expectLater(
        themeBloc.stream,
        emits(const ThemeState(themeMode: ThemeMode.dark)),
      );
      expect(preferencesService.themeMode, 'dark');

      await preferencesService.savePersistentSession(userId: 'user_rahim');
      await preferencesService.clearSession();
      expect(preferencesService.themeMode, 'dark');

      final restarted = ThemeBloc(preferencesService);
      addTearDown(restarted.close);
      restarted.add(const ThemeInitialized());
      await expectLater(
        restarted.stream,
        emits(const ThemeState(themeMode: ThemeMode.dark)),
      );
    });
  });
}
