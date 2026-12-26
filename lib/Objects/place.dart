import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';
import 'package:memo_places_mobile/Objects/remote_image.dart';

class Place {
  final int id;
  final String placeName;
  final String description;
  final String creationDate;
  final double lng;
  final double lat;
  final int user;
  final String username;
  final int sortof;
  final Category? sortofCategory;
  final int type;
  final Category? typeCategory;
  final int period;
  final Category? periodCategory;
  final String topicLink;
  final String wikiLink;
  final List<RemoteImage> images;
  final Moderation moderation;

  /// Opens with the first approval and stays open while an edit waits for a
  /// moderator.
  final bool forumOpen;

  Place({
    required this.id,
    required this.placeName,
    required this.description,
    required this.creationDate,
    required this.lng,
    required this.lat,
    required this.user,
    required this.moderation,
    required this.sortof,
    required this.type,
    required this.period,
    this.username = '',
    this.sortofCategory,
    this.typeCategory,
    this.periodCategory,
    this.topicLink = '',
    this.wikiLink = '',
    this.images = const [],
    this.forumOpen = false,
  });

  /// Parses the .NET PlaceDetailDto. Categories are resolved from the
  /// lookup tables because the DTO only carries ids.
  factory Place.fromJson(
    Map<String, dynamic> json, {
    Map<int, Category> types = const {},
    Map<int, Category> sortofs = const {},
    Map<int, Category> periods = const {},
  }) {
    final typeId = (json['typeId'] as num).toInt();
    final sortofId = (json['sortofId'] as num).toInt();
    final periodId = (json['periodId'] as num).toInt();

    return Place(
      id: (json['id'] as num).toInt(),
      placeName: json['placeName'] as String,
      description: json['description'] as String? ?? '',
      creationDate: json['creationDate'] as String? ?? '',
      lng: (json['lng'] as num).toDouble(),
      lat: (json['lat'] as num).toDouble(),
      user: (json['userId'] as num?)?.toInt() ?? 0,
      sortof: sortofId,
      sortofCategory: sortofs[sortofId],
      type: typeId,
      typeCategory: types[typeId],
      period: periodId,
      periodCategory: periods[periodId],
      topicLink: json['topicLink'] as String? ?? '',
      wikiLink: json['wikiLink'] as String? ?? '',
      moderation: Moderation.fromJson(json),
      forumOpen:
          (json['verified'] as bool? ?? false) || json['verifiedDate'] != null,
      images: [
        for (final image in json['images'] as List? ?? const [])
          RemoteImage.fromJson(image as Map<String, dynamic>),
      ],
    );
  }
}
