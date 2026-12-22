import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/services/trail_math.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// A trail being recorded. Every step goes to a file at once, so closing the
/// app or losing power doesn't lose the route.
class TrailRecording {
  /// The backend's limit of points in one trail.
  static const maxPoints = 10000;

  final File _file;
  final DateTime Function() _now;
  final TrailAccumulator _accumulator = TrailAccumulator();
  final List<LatLng> _points = [];

  /// Time before the current stretch, and when that stretch began. Clock time,
  /// because a [Stopwatch] stands still while the phone sleeps.
  Duration _before = Duration.zero;
  DateTime? _since;

  int? _trailId;

  TrailRecording._(this._file, this._now);

  List<LatLng> get points => List.unmodifiable(_points);

  /// The trail on the server, once it was sent. The recording stays until its
  /// photos are there too.
  int? get trailId => _trailId;
  double get km => _accumulator.totalKm;
  bool get isPaused => _since == null;

  /// One point is not a route.
  bool get canFinish => _points.length > 1;

  Duration get elapsed {
    final since = _since;
    return since == null ? _before : _before + _now().difference(since);
  }

  /// Returns true when the point became part of the route.
  bool add(Position position) {
    if (isPaused || !_accept(position)) return false;
    _write([
      position.latitude,
      position.longitude,
      position.timestamp.millisecondsSinceEpoch,
      _now().millisecondsSinceEpoch,
    ]);
    return true;
  }

  void pause() {
    if (isPaused) return;
    final now = _now();
    _before += now.difference(_since!);
    _since = null;
    _write(['pause', now.millisecondsSinceEpoch]);
  }

  void resume() {
    if (!isPaused) return;
    final now = _now();
    _since = now;
    _write(['resume', now.millisecondsSinceEpoch]);
  }

  /// Remembers the trail made from this recording, so that saving again after
  /// a failed photo doesn't add another one.
  void markSent(int trailId) {
    _trailId = trailId;
    _write(['sent', trailId, _now().millisecondsSinceEpoch]);
  }

  /// Deletes the file: the trail was sent or thrown away.
  void delete() {
    _before = elapsed;
    _since = null;
    if (_file.existsSync()) _file.deleteSync();
  }

  bool _accept(Position position) {
    if (!_accumulator.add(position)) return false;
    _points.add(LatLng(position.latitude, position.longitude));
    return true;
  }

  void _write(List<Object> line) => _file.writeAsStringSync(
    '${jsonEncode(line)}\n',
    mode: FileMode.append,
    flush: true,
  );

  /// Replays the file. A recording that was running when the app closed comes
  /// back paused, with the time counted up to its last entry.
  void _restore() {
    DateTime at(Object? ms) =>
        DateTime.fromMillisecondsSinceEpoch((ms! as num).toInt());
    DateTime? last;
    for (final text in _file.readAsLinesSync()) {
      final List<Object?> line;
      try {
        line = (jsonDecode(text) as List).cast<Object?>();
      } on FormatException {
        continue; // Cut off while it was being written.
      }
      last = at(line.last);
      switch (line.first) {
        case 'resume':
          _since = last;
        case 'pause':
          _before += last.difference(_since ?? last);
          _since = null;
        case 'sent':
          _trailId = (line[1]! as num).toInt();
        case final num latitude:
          _accept(
            Position(
              latitude: latitude.toDouble(),
              longitude: (line[1]! as num).toDouble(),
              timestamp: at(line[2]),
              accuracy: 0,
              altitude: 0,
              altitudeAccuracy: 0,
              heading: 0,
              headingAccuracy: 0,
              speed: 0,
              speedAccuracy: 0,
            ),
          );
      }
    }
    final since = _since;
    if (since == null || last == null) return;
    _before += last.difference(since);
    _since = null;
    // On a new line, in case the last one was cut off.
    _file.writeAsStringSync('\n', mode: FileMode.append);
    _write(['pause', last.millisecondsSinceEpoch]);
  }
}

/// Keeps one unfinished recording per account on this device.
class RecordingStore {
  final Future<Directory> Function() _directory;
  final DateTime Function() _now;

  /// Not in the documents directory: a route shows where the user lives, and
  /// an iPhone can show documents to other apps.
  const RecordingStore({
    Future<Directory> Function() directory = getApplicationSupportDirectory,
    DateTime Function() now = DateTime.now,
  }) : _directory = directory,
       _now = now;

  Future<File> _file(String owner) async {
    final name = base64Url.encode(utf8.encode(owner));
    return File(p.join((await _directory()).path, 'recording-$name.jsonl'));
  }

  /// The recording [owner] didn't finish, or null when there is no route yet.
  Future<TrailRecording?> load(String owner) async {
    final file = await _file(owner);
    if (!file.existsSync()) return null;
    final recording = TrailRecording._(file, _now).._restore();
    if (recording.canFinish) return recording;
    recording.delete();
    return null;
  }

  /// Starts a new recording; an older one is overwritten.
  Future<TrailRecording> start(String owner) async {
    final file = await _file(owner);
    file.writeAsStringSync('');
    return TrailRecording._(file, _now)..resume();
  }
}

/// At most [max] points, evenly picked, always with both ends.
List<LatLng> thinOut(List<LatLng> points, [int max = TrailRecording.maxPoints]) {
  if (points.length <= max) return points;
  final step = (points.length - 1) / (max - 1);
  return [
    for (var i = 0; i < max; i++)
      points[math.min((i * step).round(), points.length - 1)],
  ];
}
