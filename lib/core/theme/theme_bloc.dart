import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';
import 'package:jatra_nova/core/theme/theme_event.dart';
import 'package:jatra_nova/core/theme/theme_state.dart';
import 'package:jatra_nova/core/utils/preferences_service.dart';

/// App-wide BLoC managing Light, Dark, and System theme preference via
/// [IPreferencesService].
@lazySingleton
class ThemeBloc extends Bloc<ThemeEvent, ThemeState> {
  ThemeBloc(this._preferencesService) : super(ThemeState.initial()) {
    on<ThemeInitialized>(_onInitialized);
    on<ThemeChanged>(_onThemeChanged);
  }

  final IPreferencesService _preferencesService;

  void _onInitialized(ThemeInitialized event, Emitter<ThemeState> emit) {
    emit(
      state.copyWith(
        themeMode: _themeModeFromKey(_preferencesService.themeMode),
      ),
    );
  }

  Future<void> _onThemeChanged(
    ThemeChanged event,
    Emitter<ThemeState> emit,
  ) async {
    await _preferencesService.setThemeMode(_keyFromThemeMode(event.themeMode));
    emit(state.copyWith(themeMode: event.themeMode));
  }

  static ThemeMode _themeModeFromKey(String key) {
    return switch (key) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  static String _keyFromThemeMode(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
  }
}
