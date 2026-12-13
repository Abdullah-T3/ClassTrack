import 'package:flutter/material.dart' show ThemeMode;

import '../repositories/repositories.dart';
import 'base_view_model.dart';

/// App-wide preferences. Only non-sensitive values are stored here
/// (SharedPreferences through [SettingsRepository]).
class SettingsViewModel extends BaseViewModel {
  SettingsViewModel(this._settings) {
    _load();
  }

  final SettingsRepository _settings;

  /// The user's choice: true = dark, false = light, null = never chosen.
  bool? _darkModeChoice;
  bool? get darkModeChoice => _darkModeChoice;

  /// Until the user picks a theme, the app follows the phone's setting.
  ThemeMode get themeMode => switch (_darkModeChoice) {
    null => ThemeMode.system,
    true => ThemeMode.dark,
    false => ThemeMode.light,
  };

  Future<void> _load() async {
    try {
      _darkModeChoice = await _settings.getDarkMode();
      notifyListeners();
    } catch (_) {
      // Keep following the phone if the preference cannot be read.
    }
  }

  Future<void> setDarkMode(bool value) async {
    _darkModeChoice = value;
    notifyListeners();
    try {
      await _settings.setDarkMode(value);
    } catch (_) {
      // The choice still applies for this run of the app.
    }
  }
}
