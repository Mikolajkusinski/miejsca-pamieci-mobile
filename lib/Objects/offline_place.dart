/// A place saved on the device, waiting to be sent to the server.
class OfflinePlace {
  /// Identifies the entry in the local queue; unrelated to the server id.
  final String localId;

  /// E-mail of the account that added it, so another account signed in on
  /// this device never sends it as its own.
  final String? owner;
  final String placeName;
  final String description;
  final double lng;
  final double lat;
  final int sortof;
  final int type;
  final int period;

  /// File names inside the app's documents directory. Not full paths: iOS
  /// moves that directory on every app update.
  final List<String> images;

  /// Server id once the place exists there and only photos are left to send.
  final int? remoteId;

  /// Why the server refused the entry. Such entries wait for the user
  /// instead of being retried on every start.
  final String? error;

  const OfflinePlace({
    required this.localId,
    required this.owner,
    required this.placeName,
    required this.description,
    required this.lat,
    required this.lng,
    required this.sortof,
    required this.type,
    required this.period,
    this.images = const [],
    this.remoteId,
    this.error,
  });

  bool belongsTo(String email) => owner == null || owner == email;

  OfflinePlace copyWith({
    List<String>? images,
    int? remoteId,
    String? Function()? error,
  }) => OfflinePlace(
    localId: localId,
    owner: owner,
    placeName: placeName,
    description: description,
    lat: lat,
    lng: lng,
    sortof: sortof,
    type: type,
    period: period,
    images: images ?? this.images,
    remoteId: remoteId ?? this.remoteId,
    error: error == null ? this.error : error(),
  );

  factory OfflinePlace.fromJson(Map<String, dynamic> json) => OfflinePlace(
    localId: json['local_id'] as String,
    owner: json['owner'] as String?,
    placeName: json['place_name'] as String,
    description: json['description'] as String,
    lng: (json['lng'] as num).toDouble(),
    lat: (json['lat'] as num).toDouble(),
    sortof: json['sortof'] as int,
    type: json['type'] as int,
    period: json['period'] as int,
    images: List<String>.from(json['images'] as List? ?? const []),
    remoteId: json['remote_id'] as int?,
    error: json['error'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'local_id': localId,
    'owner': owner,
    'place_name': placeName,
    'description': description,
    'lng': lng,
    'lat': lat,
    'sortof': sortof,
    'type': type,
    'period': period,
    'images': images,
    'remote_id': remoteId,
    'error': error,
  };
}
