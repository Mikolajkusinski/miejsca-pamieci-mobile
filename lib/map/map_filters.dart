import 'package:flutter/foundation.dart' show immutable;
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/short_place.dart';
import 'package:memo_places_mobile/Objects/short_trail.dart';

/// Dictionaries managed in the admin panel, in their display order.
@immutable
class Catalogs {
  final List<Category> types;
  final List<Category> sortofs;
  final List<Category> periods;

  const Catalogs({
    this.types = const [],
    this.sortofs = const [],
    this.periods = const [],
  });
}

/// Category filters of the map; null means "all".
@immutable
class MapFilters {
  final int? type;
  final int? sortof;
  final int? period;

  const MapFilters({this.type, this.sortof, this.period});

  int get activeCount => [type, sortof, period].nonNulls.length;

  bool matchesPlace(ShortPlace place, [String query = '']) =>
      _matches(place.type, place.period, place.placeName, query) &&
      (sortof == null || place.sortof == sortof);

  /// Trails have no kind of object, so that filter leaves them alone.
  bool matchesTrail(ShortTrail trail, [String query = '']) =>
      _matches(trail.type, trail.period, trail.trailName, query);

  bool _matches(int typeId, int periodId, String name, String query) =>
      (type == null || typeId == type) &&
      (period == null || periodId == period) &&
      name.toLowerCase().contains(query.trim().toLowerCase());
}
