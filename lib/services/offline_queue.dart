import 'dart:convert';
import 'dart:io';

import 'package:memo_places_mobile/Objects/offline_place.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Places saved on the device until they reach the server. Each change reads
/// the stored list and writes it back in one step, so adding a place while
/// another one is being sent loses neither.
class OfflineQueue {
  static const prefsKey = 'places';

  final Future<Directory> Function() _directory;

  const OfflineQueue({
    Future<Directory> Function() directory = getApplicationDocumentsDirectory,
  }) : _directory = directory;

  Future<List<OfflinePlace>> load() async =>
      _read(await SharedPreferences.getInstance());

  Future<void> add(OfflinePlace place) => _change((queue) => [...queue, place]);

  Future<void> replace(OfflinePlace place) => _change(
    (queue) => [
      for (final item in queue) item.localId == place.localId ? place : item,
    ],
  );

  /// Removes the entry together with its photo files.
  Future<void> remove(OfflinePlace place) async {
    await _change(
      (queue) => [
        for (final item in queue)
          if (item.localId != place.localId) item,
      ],
    );
    for (final name in place.images) {
      await deleteImage(name);
    }
  }

  /// Copies a picked photo out of the picker's temporary directory and
  /// returns the name to keep in the queue.
  Future<String> storeImage(File image, String localId) async {
    final name = '$localId-${p.basename(image.path)}';
    await image.copy((await imageFile(name)).path);
    return name;
  }

  Future<File> imageFile(String name) async =>
      File(p.join((await _directory()).path, name));

  Future<void> deleteImage(String name) async {
    final file = await imageFile(name);
    if (await file.exists()) await file.delete();
  }

  Future<void> _change(
    List<OfflinePlace> Function(List<OfflinePlace>) update,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    // No await between reading and writing: the change must be atomic.
    final next = update(_read(prefs));
    if (next.isEmpty) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setString(
        prefsKey,
        jsonEncode([for (final item in next) item.toJson()]),
      );
    }
  }

  List<OfflinePlace> _read(SharedPreferences prefs) {
    final stored = prefs.getString(prefsKey);
    if (stored == null) return const [];
    return [
      for (final item in jsonDecode(stored) as List)
        OfflinePlace.fromJson(_upgrade(item as Map<String, dynamic>)),
    ];
  }

  /// Entries from before the queue had ids kept full photo paths.
  static Map<String, dynamic> _upgrade(Map<String, dynamic> json) {
    if (json['local_id'] != null) return json;
    return {
      ...json,
      'local_id': 'old-${json['place_name']}-${json['lat']}-${json['lng']}',
      'images': [
        for (final path in json['imagesPaths'] as List? ?? const [])
          p.basename(path as String),
      ],
    };
  }
}
