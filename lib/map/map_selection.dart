import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';
import 'package:memo_places_mobile/Objects/short_place.dart';
import 'package:memo_places_mobile/Objects/short_trail.dart';

/// What the user tapped on the map — drives the Memory Sheet.
sealed class MapSelection {
  const MapSelection();

  /// What the camera shows when the sheet opens.
  List<LatLng> get points;

  String get title;
  String get creationDate;
  Moderation get moderation;
}

class SelectedPlace extends MapSelection {
  final ShortPlace place;

  const SelectedPlace(this.place);

  @override
  List<LatLng> get points => [LatLng(place.lat, place.lng)];

  @override
  String get title => place.placeName;

  @override
  String get creationDate => place.creationDate;

  @override
  Moderation get moderation => place.moderation;
}

class SelectedTrail extends MapSelection {
  final ShortTrail trail;

  const SelectedTrail(this.trail);

  @override
  List<LatLng> get points => trail.coordinates;

  @override
  String get title => trail.trailName;

  @override
  String get creationDate => trail.creationDate;

  @override
  Moderation get moderation => trail.moderation;
}
