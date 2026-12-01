import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/app_preferences.dart';

const _themeStorageKey = 'khazaen.theme_mode';

final initialThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.system);

final themeModeProvider = StateNotifierProvider<ThemeModeController, ThemeMode>((ref) {
  return ThemeModeController(
    ref.watch(appPreferencesProvider),
    ref.watch(initialThemeModeProvider),
  );
});

class ThemeModeController extends StateNotifier<ThemeMode> {
  ThemeModeController(this._preferences, ThemeMode initialMode) : super(initialMode);

  final AppPreferences _preferences;

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    await _preferences.setString(_themeStorageKey, mode.name);
  }
}

ThemeMode themeModeFromStorage(String? value) {
  return ThemeMode.values.firstWhere(
    (mode) => mode.name == value,
    orElse: () => ThemeMode.system,
  );
}
