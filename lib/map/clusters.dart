import 'dart:ui';

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/short_place.dart';
import 'package:memo_places_mobile/map/map_projection.dart';

/// A pin or a group of close places to draw on the map.
sealed class MapItem {
  LatLng get position;
}

class PlaceItem extends MapItem {
  final ShortPlace place;

  PlaceItem(this.place);

  @override
  LatLng get position => LatLng(place.lat, place.lng);
}

class ClusterItem extends MapItem {
  final List<ShortPlace> places;
  @override
  final LatLng position;

  ClusterItem(this.places, this.position);

  int get count => places.length;
  bool get hasVerified => places.any((p) => p.moderation.isVerified);

  /// Zoom at which the group splits up.
  int expansionZoom(int from) {
    var zoom = from + 1;
    while (zoom <= maxClusterZoom && clusterPlaces(places, zoom).length < 2) {
      zoom++;
    }
    return zoom;
  }
}

/// From the next zoom level on every place has its own pin.
const maxClusterZoom = 14;

/// Places closer than this on the screen are grouped.
const _radius = 56.0;

/// Groups places that would overlap at [zoom], like the web map.
List<MapItem> clusterPlaces(List<ShortPlace> places, int zoom) {
  if (zoom > maxClusterZoom) return [for (final p in places) PlaceItem(p)];

  final pixels = [
    for (final p in places) project(LatLng(p.lat, p.lng), zoom.toDouble()),
  ];
  // Only the neighbouring grid cells can hold places within the radius.
  final grid = <(int, int), List<int>>{};
  (int, int) cell(Offset p) => (p.dx ~/ _radius, p.dy ~/ _radius);
  for (var i = 0; i < places.length; i++) {
    grid.putIfAbsent(cell(pixels[i]), () => []).add(i);
  }

  final taken = List.filled(places.length, false);
  final items = <MapItem>[];
  for (var i = 0; i < places.length; i++) {
    if (taken[i]) continue;
    final (cx, cy) = cell(pixels[i]);
    final group = [
      for (var x = cx - 1; x <= cx + 1; x++)
        for (var y = cy - 1; y <= cy + 1; y++)
          for (final j in grid[(x, y)] ?? const <int>[])
            if (!taken[j] && (pixels[j] - pixels[i]).distance <= _radius) j,
    ];
    for (final j in group) {
      taken[j] = true;
    }
    if (group.length == 1) {
      items.add(PlaceItem(places[i]));
      continue;
    }
    final sum = group.fold(Offset.zero, (acc, j) => acc + pixels[j]);
    items.add(
      ClusterItem([
        for (final j in group) places[j],
      ], unproject(sum / group.length.toDouble(), zoom.toDouble())),
    );
  }
  return items;
}
