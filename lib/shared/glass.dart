import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';

/// Translucent "glass" island floating over the map: tinted paper, blurred
/// backdrop, hairline border and a soft shadow.
class Glass extends StatelessWidget {
  static const pill = BorderRadius.all(Radius.circular(999));
  static const panel = BorderRadius.all(Radius.circular(20));

  static const _denseAlpha = 0.94;

  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;

  /// Overrides the theme's opacity, for surfaces with a lot of text.
  final double? alpha;
  final Widget child;

  const Glass({
    super.key,
    required this.child,
    this.borderRadius = pill,
    this.padding = EdgeInsets.zero,
    this.alpha,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // iOS can't clip the blur of a native map to rounded corners: it shows as a
    // rectangle behind them. There the glass is denser instead.
    final blur = defaultTargetPlatform != TargetPlatform.iOS;
    final opacity = blur
        ? alpha ?? TerraColors.of(context).glassAlpha
        : (alpha == null ? _denseAlpha : 1.0);
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: opacity),
        borderRadius: borderRadius,
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: padding, child: child),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          // Outer only: a normal shadow would show through the glass.
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.14),
            blurRadius: 16,
            blurStyle: BlurStyle.outer,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: blur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: surface,
              )
            : surface,
      ),
    );
  }
}
