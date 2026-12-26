import 'package:flutter/material.dart';
import 'package:memo_places_mobile/map/marker_icons.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';

/// The selected pin as a widget, for a place that isn't on the map yet.
/// Its tip points at the middle of the space it gets.
class MapPin extends StatelessWidget {
  static const _scale = 1.6;

  const MapPin({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Center(
      child: Transform.translate(
        offset: Offset(0, -pinSize.height * _scale / 2),
        child: CustomPaint(
          size: pinSize * _scale,
          painter: _PinPainter(
            Theme.of(context).colorScheme,
            TerraColors.of(context),
          ),
        ),
      ),
    ),
  );
}

class _PinPainter extends CustomPainter {
  final ColorScheme scheme;
  final TerraColors terra;

  const _PinPainter(this.scheme, this.terra);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawOval(
        Rect.fromCenter(
          center: Offset(size.width / 2, size.height),
          width: 8,
          height: 4,
        ),
        Paint()..color = scheme.shadow.withValues(alpha: 0.45),
      )
      ..scale(size.width / pinSize.width);
    paintPin(
      canvas,
      fill: scheme.primary,
      border: terra.pinBorder,
      dot: scheme.onPrimary,
    );
  }

  @override
  bool shouldRepaint(_PinPainter old) =>
      old.scheme != scheme || old.terra != terra;
}
