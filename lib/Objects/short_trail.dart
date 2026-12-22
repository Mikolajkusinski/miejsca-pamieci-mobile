import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';

class ShortTrail {
  final int id;
  final String trailName;
  final String creationDate;

  final List<LatLng> coordinates;
  final int user;
  final String username;
  final int type;
  final int period;
  final Moderation moderation;

  ShortTrail({
    required this.id,
    required this.trailName,
    required this.creationDate,
    required this.user,
    required this.type,
    required this.period,
    required this.moderation,
    this.coordinates = const [],
    this.username = '',
  });

  /// Parses the .NET PathListDto.
  factory ShortTrail.fromJson(Map<String, dynamic> json) {
    return ShortTrail(
      id: (json['id'] as num).toInt(),
      trailName: json['pathName'] as String,
      creationDate: json['creationDate'] as String? ?? '',
      user: (json['userId'] as num?)?.toInt() ?? 0,
      type: (json['typeId'] as num).toInt(),
      period: (json['periodId'] as num).toInt(),
      moderation: Moderation.fromJson(json),
      coordinates: [
        for (final point in json['coordinates'] as List? ?? const [])
          LatLng((point['lat'] as num).toDouble(),
              (point['lng'] as num).toDouble()),
      ],
    );
  }
}
