import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';
import 'package:memo_places_mobile/theme/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('light theme matches the web palette', () {
    final scheme = lightTheme.colorScheme;
    expect(scheme.primary, const Color(0xFFC8553D));
    expect(scheme.surface, const Color(0xFFFFFDF7));
    expect(scheme.outlineVariant, const Color(0xFFE3DDC6));
    expect(scheme.onSurface, const Color(0xFF2D2A26));
    expect(lightTheme.scaffoldBackgroundColor, const Color(0xFFF4F1DE));
  });

  test('dark theme matches the web palette', () {
    final scheme = darkTheme.colorScheme;
    expect(scheme.primary, const Color(0xFFE07A5F));
    expect(scheme.surface, const Color(0xFF27241F));
    expect(scheme.outlineVariant, const Color(0xFF3A352E));
    expect(scheme.onSurface, const Color(0xFFF4F1DE));
    expect(darkTheme.scaffoldBackgroundColor, const Color(0xFF1C1A17));
  });

  group('text is readable on its background', () {
    double contrast(Color a, Color b) {
      final light = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (light[1] + 0.05) / (light[0] + 0.05);
    }

    for (final theme in [lightTheme, darkTheme]) {
      test(theme.brightness.name, () {
        final scheme = theme.colorScheme;
        final terra = theme.extension<TerraColors>()!;
        for (final (text, background) in [
          (scheme.onPrimary, scheme.primary),
          (scheme.onSurface, scheme.surface),
          (scheme.onSurfaceVariant, scheme.surface),
          (scheme.onTertiary, scheme.tertiary),
          (scheme.onError, scheme.error),
          (scheme.onErrorContainer, scheme.errorContainer),
          (terra.onWarning, terra.warning),
          (terra.onPrimaryTint, TerraColors.primaryTint(scheme)),
        ]) {
          expect(contrast(text, background), greaterThan(4.3),
              reason: '$text on $background');
        }
      });
    }
  });

  group('ThemeProvider', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('defaults to the system mode', () {
      expect(ThemeProvider().themeMode, ThemeMode.system);
    });

    test('persists and restores the chosen mode', () async {
      SharedPreferences.setMockInitialValues({});
      ThemeProvider().setThemeMode(ThemeMode.dark);
      // setThemeMode persists asynchronously; let it complete.
      await Future<void>.delayed(Duration.zero);
      expect(await ThemeProvider.loadSavedMode(), ThemeMode.dark);
    });

    test('persists and restores the text size', () async {
      SharedPreferences.setMockInitialValues({});
      ThemeProvider().setTextSize(TextSize.bigger);
      await Future<void>.delayed(Duration.zero);
      expect(await ThemeProvider.loadSavedTextSize(), TextSize.bigger);
    });
  });
}
