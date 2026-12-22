import 'package:flutter/material.dart';

/// The brand mark in the text colour, so it stays visible in dark mode.
class AppLogo extends StatelessWidget {
  final double height;

  const AppLogo({super.key, required this.height});

  @override
  Widget build(BuildContext context) => Image.asset(
    'lib/assets/images/logo_mark.png',
    height: height,
    color: Theme.of(context).colorScheme.onSurface,
    filterQuality: FilterQuality.medium,
    semanticLabel: 'Miejsca Pamięci',
  );
}
