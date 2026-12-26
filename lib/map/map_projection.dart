import 'dart:math' as math;
import 'dart:ui';

import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Poland, like the web app.
const defaultCenter = LatLng(52.1, 19.4);
const defaultZoom = 6.0;

/// How far the map zooms out: about a continent.
const minMapZoom = 4.0;

/// Zoom for a single place or the user's position.
const pointZoom = 14.0;

/// Zoom for pointing at a new place.
const pickZoom = 16.0;

/// Web Mercator position in logical pixels at [zoom] (256 px tiles).
Offset project(LatLng point, double zoom) {
  final world = 256 * math.pow(2, zoom);
  final sinLat = math
      .sin(point.latitude * math.pi / 180)
      .clamp(-0.9999, 0.9999);
  return Offset(
    (point.longitude + 180) / 360 * world,
    (0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi)) * world,
  );
}

LatLng unproject(Offset pixel, double zoom) {
  final world = 256 * math.pow(2, zoom);
  final n = math.pi * (1 - 2 * pixel.dy / world);
  final sinh = (math.exp(n) - math.exp(-n)) / 2;
  return LatLng(math.atan(sinh) * 180 / math.pi, pixel.dx / world * 360 - 180);
}

/// Camera that shows all [points] in [free], the part of the map no panel
/// covers. [anchor] is the screen point the map puts the camera target at.
CameraPosition cameraShowing(
  List<LatLng> points, {
  required Rect free,
  required Offset anchor,
  required double maxZoom,
}) {
  final flat = [for (final point in points) project(point, 0)];
  var bounds = Rect.fromPoints(flat.first, flat.first);
  for (final point in flat) {
    bounds = bounds.expandToInclude(Rect.fromPoints(point, point));
  }
  double fit(double available, double needed) => needed == 0
      ? maxZoom
      : math.log(math.max(available, 1) / needed) / math.ln2;
  final zoom = math
      .min(fit(free.width, bounds.width), fit(free.height, bounds.height))
      .clamp(minMapZoom, math.max(maxZoom, minMapZoom))
      .toDouble();
  final center = bounds.center * math.pow(2, zoom).toDouble();
  return CameraPosition(
    target: unproject(center - (free.center - anchor), zoom),
    zoom: zoom,
  );
}
