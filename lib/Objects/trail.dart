import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';
import 'package:memo_places_mobile/Objects/remote_image.dart';

class Trail {
  final int id;
  final String trailName;
  final String description;
  final String creationDate;
  final List<LatLng> coordinates;
  final int user;
  final String username;
  final int type;
  final Category? typeCategory;
  final int period;
  final Category? periodCategory;
  final String topicLink;
  final String wikiLink;
  final Moderation moderation;
  final List<RemoteImage> images;

  Trail({
    required this.id,
    required this.trailName,
    required this.description,
    required this.creationDate,
    required this.coordinates,
    required this.user,
    required this.type,
    required this.period,
    required this.moderation,
    this.username = '',
    this.typeCategory,
    this.periodCategory,
    this.topicLink = '',
    this.wikiLink = '',
    this.images = const [],
  });

  /// Parses the .NET PathDetailDto. Coordinates arrive as a JSON array of
  /// `{lng, lat}` objects (no longer a string-encoded blob).
  factory Trail.fromJson(
    Map<String, dynamic> json, {
    Map<int, Category> types = const {},
    Map<int, Category> periods = const {},
  }) {
    final typeId = (json['typeId'] as num).toInt();
    final periodId = (json['periodId'] as num).toInt();

    return Trail(
      id: (json['id'] as num).toInt(),
      trailName: json['pathName'] as String,
      description: json['description'] as String? ?? '',
      creationDate: json['creationDate'] as String? ?? '',
      coordinates: [
        for (final point in json['coordinates'] as List? ?? const [])
          LatLng(
            ((point as Map<String, dynamic>)['lat'] as num).toDouble(),
            (point['lng'] as num).toDouble(),
          ),
      ],
      user: (json['userId'] as num?)?.toInt() ?? 0,
      type: typeId,
      typeCategory: types[typeId],
      period: periodId,
      periodCategory: periods[periodId],
      topicLink: json['topicLink'] as String? ?? '',
      wikiLink: json['wikiLink'] as String? ?? '',
      moderation: Moderation.fromJson(json),
      images: [
        for (final image in json['images'] as List? ?? const [])
          RemoteImage.fromJson(image as Map<String, dynamic>),
      ],
    );
  }
}
