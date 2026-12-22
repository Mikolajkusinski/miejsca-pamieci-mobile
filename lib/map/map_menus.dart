import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/shared/glass.dart';
import 'package:memo_places_mobile/shared/segmented.dart';
import 'package:memo_places_mobile/theme/theme_provider.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

const _radius = BorderRadius.all(Radius.circular(16));

/// Theme, language, text size, help and contact, for guests too.
class SettingsMenu extends StatelessWidget {
  final ValueChanged<Locale> onLanguage;
  final VoidCallback onFaq;
  final VoidCallback onContact;

  const SettingsMenu({
    super.key,
    required this.onLanguage,
    required this.onFaq,
    required this.onContact,
  });

  static const _languages = [
    ('pl', 'Polski'),
    ('en', 'English'),
    ('de', 'Deutsch'),
    ('ru', 'Русский'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final themes = context.watch<ThemeProvider>();
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.labelMedium!.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
    return Glass(
      alpha: 0.95,
      borderRadius: _radius,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading(LocaleKeys.theme_mode.tr()),
            Segmented<ThemeMode>(
              selected: themes.themeMode,
              onChanged: themes.setThemeMode,
              segments: [
                (
                  value: ThemeMode.light,
                  child: const Icon(Icons.light_mode),
                  label: LocaleKeys.theme_light.tr(),
                ),
                (
                  value: ThemeMode.dark,
                  child: const Icon(Icons.dark_mode),
                  label: LocaleKeys.theme_dark.tr(),
                ),
                (
                  value: ThemeMode.system,
                  child: const Icon(Icons.brightness_auto),
                  label: LocaleKeys.theme_system.tr(),
                ),
              ],
            ),
            const SizedBox(height: 14),
            heading(LocaleKeys.language.tr()),
            Segmented<String>(
              selected: Localizations.localeOf(context).languageCode,
              onChanged: (code) => onLanguage(Locale(code)),
              segments: [
                for (final (code, name) in _languages)
                  (value: code, child: Text(code.toUpperCase()), label: name),
              ],
            ),
            const SizedBox(height: 14),
            heading(LocaleKeys.text_size.tr()),
            Segmented<TextSize>(
              selected: themes.textSize,
              onChanged: themes.setTextSize,
              segments: [
                for (final (size, label) in const [
                  (TextSize.base, 'A'),
                  (TextSize.big, 'A+'),
                  (TextSize.bigger, 'A++'),
                ])
                  (
                    value: size,
                    child: Text(
                      label,
                      // Shows its own size whatever is chosen now.
                      textScaler: TextScaler.linear(size.scale),
                    ),
                    label: label,
                  ),
              ],
            ),
            const Divider(height: 20),
            _MenuRow(text: LocaleKeys.faq.tr(), onTap: onFaq),
            _MenuRow(text: LocaleKeys.contact_us.tr(), onTap: onContact),
          ],
        ),
      ),
    );
  }
}

/// What "Add to the map" offers.
class AddMenu extends StatelessWidget {
  final VoidCallback onPlace;
  final VoidCallback onTrail;

  const AddMenu({super.key, required this.onPlace, required this.onTrail});

  @override
  Widget build(BuildContext context) => Glass(
    alpha: 0.95,
    borderRadius: _radius,
    padding: const EdgeInsets.all(6),
    child: IntrinsicWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MenuRow(
            icon: Icons.add_location_alt,
            text: LocaleKeys.add_place.tr(),
            onTap: onPlace,
          ),
          _MenuRow(
            icon: Icons.route,
            text: LocaleKeys.record_trail.tr(),
            onTap: onTrail,
          ),
        ],
      ),
    ),
  );
}

class _MenuRow extends StatelessWidget {
  final IconData? icon;
  final String text;
  final VoidCallback onTap;

  const _MenuRow({this.icon, required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48, minWidth: 200),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            if (icon != null) ...[Icon(icon), const SizedBox(width: 12)],
            Flexible(
              child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
            ),
          ],
        ),
      ),
    ),
  );
}
