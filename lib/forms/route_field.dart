import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/map/map_projection.dart';
import 'package:memo_places_mobile/shared/format.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// The shape of a trail with its length. Drawn without a map, so it also works
/// where the trail was just recorded and there is no signal.
class RouteField extends StatelessWidget {
  final List<LatLng> points;
  final double km;

  /// Known only right after recording.
  final Duration? time;

  const RouteField({
    super.key,
    required this.points,
    required this.km,
    this.time,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final terra = TerraColors.of(context);
    final time = this.time;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 190,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Color.lerp(
              Theme.of(context).scaffoldBackgroundColor,
              scheme.tertiary,
              0.18,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: CustomPaint(
            painter: _RoutePainter(points, terra.draft, scheme.surface),
          ),
        ),
        const SizedBox(height: 8),
        DefaultTextStyle.merge(
          style: TextStyle(color: scheme.onSurfaceVariant),
          child: Wrap(
            spacing: 16,
            children: [
              Text('${formatKm(context, km)} km'),
              if (time != null) Text(formatDuration(time)),
              Text(
                LocaleKeys.points_count.tr(
                  namedArgs: {'count': '${points.length}'},
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoutePainter extends CustomPainter {
  static const _margin = 24.0;

  final List<LatLng> points;
  final Color line;
  final Color paper;

  const _RoutePainter(this.points, this.line, this.paper);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    // High zoom only for precision; the route is scaled to the box anyway.
    final flat = [for (final point in points) project(point, 20)];
    var bounds = Rect.fromPoints(flat.first, flat.first);
    for (final point in flat) {
      bounds = bounds.expandToInclude(Rect.fromPoints(point, point));
    }
    final scale = math.min(
      (size.width - 2 * _margin) / math.max(bounds.width, 1),
      (size.height - 2 * _margin) / math.max(bounds.height, 1),
    );
    final center = size.center(Offset.zero);
    Offset at(Offset point) => center + (point - bounds.center) * scale;

    canvas
      ..drawPath(
        Path()..addPolygon([for (final point in flat) at(point)], false),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = line,
      )
      ..drawCircle(at(flat.first), 7, Paint()..color = line)
      ..drawCircle(at(flat.first), 4, Paint()..color = paper);
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.points != points || old.line != line || old.paper != paper;
}
