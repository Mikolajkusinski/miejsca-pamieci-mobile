import 'dart:ui';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/map/map_islands.dart';
import 'package:memo_places_mobile/shared/app_logo.dart';
import 'package:memo_places_mobile/shared/glass.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// First launch: the live map, blurred, with an introduction on top.
class WelcomeCard extends StatelessWidget {
  final VoidCallback onMap;
  final VoidCallback onSignIn;

  const WelcomeCard({super.key, required this.onMap, required this.onSignIn});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
      child: Container(
        color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.3),
        alignment: Alignment.bottomCenter,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(islandInset),
            child: Glass(
              alpha: 0.95,
              borderRadius: Glass.panel,
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppLogo(height: 112),
                  const SizedBox(height: 18),
                  Text(
                    'Miejsca Pamięci',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    LocaleKeys.welcome_tagline.tr(),
                    textAlign: TextAlign.center,
                    style: textTheme.bodyLarge!.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: onMap,
                    child: Text(LocaleKeys.go_to_map.tr()),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: onSignIn,
                    child: Text(LocaleKeys.sign_in.tr()),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
