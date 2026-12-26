import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';

/// Size of a pin; its tip is in the middle of the bottom edge.
const pinSize = Size(26, 37);

void paintPin(
  Canvas canvas, {
  required Color fill,
  required Color border,
  required Color dot,
}) {
  final shape = Path()
    ..moveTo(13, .5)
    ..cubicTo(6, .5, .5, 6, .5, 13)
    ..relativeCubicTo(0, 5, 2.7, 8.3, 6, 12.5)
    ..relativeCubicTo(2.6, 3.3, 4.8, 6.5, 5.4, 10.1)
    ..relativeCubicTo(.2, 1.2, 2, 1.2, 2.2, 0)
    ..relativeCubicTo(.6, -3.6, 2.8, -6.8, 5.4, -10.1)
    ..relativeCubicTo(3.3, -4.2, 6, -7.5, 6, -12.5)
    ..cubicTo(25.5, 6, 20, .5, 13, .5)
    ..close();
  canvas
    ..drawPath(shape, Paint()..color = fill)
    ..drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = border,
    )
    ..drawCircle(const Offset(13, 13), 5, Paint()..color = dot);
}

/// Draws pins, clusters and the position dot in the theme's colours. Each
/// bitmap is drawn once; markers are rebuilt on every GPS update.
class MarkerIcons {
  static const _selectedScale = 1.5;

  final ColorScheme scheme;
  final TerraColors terra;
  final double pixelRatio;
  final Map<String, BitmapDescriptor> _cache = {};

  /// Takes the finished theme: while the app switches between light and dark,
  /// Theme.of returns colours from the middle of the animation.
  factory MarkerIcons(BuildContext context) {
    final theme = Theme.of(context).brightness == Brightness.dark
        ? darkTheme
        : lightTheme;
    return MarkerIcons._(
      theme.colorScheme,
      theme.extension<TerraColors>()!,
      MediaQuery.devicePixelRatioOf(context),
    );
  }

  MarkerIcons._(this.scheme, this.terra, this.pixelRatio);

  BitmapDescriptor? get me => _cache['me'];

  /// Where a recorded route begins.
  BitmapDescriptor? get start => _cache['start'];

  BitmapDescriptor? pin({required bool verified, bool selected = false}) =>
      _cache['pin-$verified-$selected'];

  BitmapDescriptor? cluster(int count, {required bool verified}) =>
      _cache['cluster-$verified-$count'];

  Future<void> loadPins() async {
    for (final verified in [true, false]) {
      for (final selected in [true, false]) {
        final scale = selected ? _selectedScale : 1.0;
        await _draw('pin-$verified-$selected', pinSize * scale, (canvas) {
          canvas.scale(scale);
          _paintPin(canvas, verified: verified);
        });
      }
    }
  }

  Future<void> loadDots() async {
    await _draw('me', const Size.square(40), _paintMe);
    await _draw('start', const Size.square(18), (canvas) {
      canvas
        ..drawCircle(const Offset(9, 9), 9, Paint()..color = terra.draft)
        ..drawCircle(const Offset(9, 9), 5, Paint()..color = AppColors.paper);
    });
  }

  Future<void> loadCluster(int count, {required bool verified}) {
    final size = count < 10 ? 38.0 : (count < 50 ? 44.0 : 52.0);
    return _draw(
      'cluster-$verified-$count',
      Size.square(size + 10),
      (canvas) => _paintCluster(canvas, size, count, verified),
    );
  }

  Future<void> _draw(
    String key,
    Size size,
    void Function(Canvas canvas) paint,
  ) async {
    if (_cache.containsKey(key)) return;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(pixelRatio);
    paint(canvas);
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (size.width * pixelRatio).ceil(),
      (size.height * pixelRatio).ceil(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    image.dispose();
    _cache[key] = BitmapDescriptor.bytes(
      bytes!.buffer.asUint8List(),
      imagePixelRatio: pixelRatio,
    );
  }

  Color _fill(bool verified) => verified ? scheme.primary : terra.unverified;
  Color _glyph(bool verified) => verified ? scheme.onPrimary : AppColors.white;

  void _paintPin(Canvas canvas, {required bool verified}) => paintPin(
    canvas,
    fill: _fill(verified),
    border: verified ? terra.pinBorder : terra.unverifiedBorder,
    dot: _glyph(verified),
  );

  void _paintCluster(Canvas canvas, double size, int count, bool verified) {
    final center = Offset(size / 2 + 5, size / 2 + 5);
    final fill = _fill(verified);
    canvas
      ..drawCircle(
        center,
        size / 2 + 5,
        Paint()..color = fill.withValues(alpha: 0.3),
      )
      ..drawCircle(center, size / 2, Paint()..color = fill);
    final text = TextPainter(
      text: TextSpan(
        text: '$count',
        style: TextStyle(
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w700,
          fontSize: 14,
          color: _glyph(verified),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
    text.dispose();
  }

  void _paintMe(Canvas canvas) {
    const center = Offset(20, 20);
    canvas
      ..drawCircle(
        center,
        20,
        Paint()..color = terra.me.withValues(alpha: 0.22),
      )
      ..drawCircle(center, 9.5, Paint()..color = AppColors.paper)
      ..drawCircle(center, 6.5, Paint()..color = terra.me);
  }
}
