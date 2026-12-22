import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How much larger than usual the texts are, on top of the phone's setting.
/// The same steps as on the website.
enum TextSize {
  base(1),
  big(16 / 14),
  bigger(18 / 14);

  final double scale;

  const TextSize(this.scale);
}

/// Holds the user's theme (system / light / dark) and text size, persisted in
/// SharedPreferences. Load the saved values before runApp and pass them in.
class ThemeProvider with ChangeNotifier {
  ThemeProvider({
    ThemeMode initialMode = ThemeMode.system,
    TextSize initialTextSize = TextSize.base,
  }) : _themeMode = initialMode,
       _textSize = initialTextSize;

  static const prefsKey = 'themeMode';
  static const textSizeKey = 'textSize';

  ThemeMode _themeMode;
  TextSize _textSize;

  ThemeMode get themeMode => _themeMode;
  TextSize get textSize => _textSize;

  static Future<TextSize> loadSavedTextSize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(textSizeKey);
      return TextSize.values.asNameMap()[saved] ?? TextSize.base;
    } on Exception {
      return TextSize.base;
    }
  }

  static Future<ThemeMode> loadSavedMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(prefsKey);
      return ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
    } on Exception {
      return ThemeMode.system;
    }
  }

  void setThemeMode(ThemeMode mode) {
    if (mode == _themeMode) return;
    _themeMode = mode;
    notifyListeners();
    _persist(prefsKey, mode.name);
  }

  void setTextSize(TextSize size) {
    if (size == _textSize) return;
    _textSize = size;
    notifyListeners();
    _persist(textSizeKey, size.name);
  }

  Future<void> _persist(String key, String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } on Exception {
      // Best effort — the in-memory value is already applied.
    }
  }
}
