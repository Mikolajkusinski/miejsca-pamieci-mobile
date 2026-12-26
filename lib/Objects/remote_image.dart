/// A photo already on the server.
class RemoteImage {
  final int id;
  final String url;

  const RemoteImage({required this.id, required this.url});

  factory RemoteImage.fromJson(Map<String, dynamic> json) => RemoteImage(
    id: (json['id'] as num).toInt(),
    url: json['url'] as String,
  );
}
