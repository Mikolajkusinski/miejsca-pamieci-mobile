import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';
import 'package:memo_places_mobile/Objects/short_place.dart';
import 'package:memo_places_mobile/Objects/short_trail.dart';
import 'package:memo_places_mobile/map/clusters.dart';
import 'package:memo_places_mobile/map/map_filters.dart';
import 'package:memo_places_mobile/map/map_projection.dart';

ShortPlace _place(
  int id,
  double lat,
  double lng, {
  bool verified = false,
  int type = 1,
  int sortof = 1,
  int period = 1,
}) => ShortPlace(
  id: id,
  placeName: 'Place $id',
  creationDate: '',
  lat: lat,
  lng: lng,
  user: 1,
  sortof: sortof,
  type: type,
  period: period,
  moderation: Moderation(
    verified ? ModerationStatus.verified : ModerationStatus.pending,
  ),
);

void main() {
  test('projection round-trips', () {
    const warsaw = LatLng(52.23, 21.01);
    final back = unproject(project(warsaw, 11), 11);
    expect(back.latitude, closeTo(warsaw.latitude, 1e-9));
    expect(back.longitude, closeTo(warsaw.longitude, 1e-9));
  });

  group('clusterPlaces', () {
    // Two about 700 m apart, one in another city.
    final places = [
      _place(1, 52.23, 21.01),
      _place(2, 52.23, 21.02, verified: true),
      _place(3, 50.06, 19.94),
    ];

    test('groups close places and leaves distant ones alone', () {
      final items = clusterPlaces(places, 7);
      expect(items, hasLength(2));
      final cluster = items.whereType<ClusterItem>().single;
      expect(cluster.count, 2);
      expect(cluster.hasVerified, isTrue);
      expect(cluster.position.longitude, closeTo(21.015, 1e-6));
      expect(items.whereType<PlaceItem>().single.place.id, 3);
    });

    test('a tapped cluster splits at its expansion zoom, not before', () {
      final cluster = clusterPlaces(places, 7).whereType<ClusterItem>().single;
      final zoom = cluster.expansionZoom(7);
      expect(clusterPlaces(cluster.places, zoom - 1), hasLength(1));
      expect(clusterPlaces(cluster.places, zoom), hasLength(2));
    });

    test('places at the same spot separate only above the cluster zoom', () {
      final same = [_place(1, 52, 21), _place(2, 52, 21)];
      expect(clusterPlaces(same, maxClusterZoom), hasLength(1));
      expect(clusterPlaces(same, maxClusterZoom + 1), hasLength(2));
    });

    test('keeps every place exactly once', () {
      final many = [
        for (var i = 0; i < 500; i++)
          _place(i, 49 + (i * 37 % 100) / 20, 14 + (i * 53 % 100) / 10),
      ];
      for (final zoom in [4, 7, 10]) {
        final ids = [
          for (final item in clusterPlaces(many, zoom))
            ...switch (item) {
              PlaceItem(:final place) => [place.id],
              ClusterItem(:final places) => places.map((p) => p.id),
            },
        ];
        expect(ids..sort(), List.generate(500, (i) => i));
      }
    });
  });

  group('cameraShowing', () {
    const free = Rect.fromLTRB(40, 200, 350, 400);
    const anchor = Offset(195, 400);

    Offset onScreen(LatLng point, CameraPosition camera) =>
        project(point, camera.zoom) -
        project(camera.target, camera.zoom) +
        anchor;

    test('puts a single place in the middle of the free part', () {
      const point = LatLng(52, 21);
      final camera = cameraShowing(
        const [point],
        free: free,
        anchor: anchor,
        maxZoom: 14,
      );
      expect(camera.zoom, 14);
      expect((onScreen(point, camera) - free.center).distance, lessThan(0.01));
    });

    test('fits a whole route in the free part', () {
      const route = [LatLng(50, 19), LatLng(50.3, 19.9), LatLng(50.1, 20)];
      final camera = cameraShowing(
        route,
        free: free,
        anchor: anchor,
        maxZoom: 16,
      );
      for (final point in route) {
        expect(free.inflate(0.01).contains(onScreen(point, camera)), isTrue);
      }
    });
  });

  group('MapFilters', () {
    final place = _place(1, 52, 21, type: 2, sortof: 3, period: 4);
    final trail = ShortTrail.fromJson(const {
      'id': 1,
      'pathName': 'Szlak Orła',
      'typeId': 2,
      'periodId': 4,
      'coordinates': [
        {'lng': 21.0, 'lat': 52.0},
      ],
    });

    test('match every chosen category', () {
      expect(const MapFilters().matchesPlace(place), isTrue);
      expect(const MapFilters(type: 2, period: 4).matchesPlace(place), isTrue);
      expect(const MapFilters(type: 2, period: 5).matchesPlace(place), isFalse);
      expect(const MapFilters(type: 1).matchesTrail(trail), isFalse);
      expect(const MapFilters(type: 2, period: 4).activeCount, 2);
    });

    test('the kind of object leaves trails alone', () {
      const filters = MapFilters(sortof: 9);
      expect(filters.matchesPlace(place), isFalse);
      expect(filters.matchesTrail(trail), isTrue);
    });

    test('search ignores case and spaces around', () {
      expect(const MapFilters().matchesTrail(trail, ' orła '), isTrue);
      expect(const MapFilters().matchesTrail(trail, 'wilka'), isFalse);
    });

    test('a trail from the list has its route', () {
      expect(trail.coordinates, const [LatLng(52, 21)]);
    });
  });
}
