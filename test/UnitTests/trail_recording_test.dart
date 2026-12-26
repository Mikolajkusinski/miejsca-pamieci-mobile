import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/services/trail_recording.dart';

void main() {
  const owner = 'a@example.com';
  late Directory directory;
  late DateTime now;
  late RecordingStore store;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('recording');
    now = DateTime(2026, 1, 1, 12);
    store = RecordingStore(directory: () async => directory, now: () => now);
  });
  tearDown(() => directory.deleteSync(recursive: true));

  void walk(TrailRecording recording, double latitude, {int seconds = 60}) {
    now = now.add(Duration(seconds: seconds));
    recording.add(
      Position(
        latitude: latitude,
        longitude: 21,
        timestamp: now,
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 5,
        heading: 0,
        headingAccuracy: 5,
        speed: 1,
        speedAccuracy: 1,
      ),
    );
  }

  test('a pause stops the clock and the route', () async {
    final recording = await store.start(owner);
    walk(recording, 52);
    walk(recording, 52.001);
    recording.pause();
    walk(recording, 52.002);
    expect(recording.points, hasLength(2));
    expect(recording.elapsed, const Duration(minutes: 2));

    recording.resume();
    walk(recording, 52.002);
    expect(recording.points, hasLength(3));
    expect(recording.elapsed, const Duration(minutes: 3));
  });

  test('closing the app keeps the route and the time so far', () async {
    final recording = await store.start(owner);
    walk(recording, 52);
    recording.pause();
    now = now.add(const Duration(hours: 1));
    recording.resume();
    walk(recording, 52.001);

    // The app is gone; the phone lies around for a day.
    now = now.add(const Duration(days: 1));
    final restored = (await store.load(owner))!;
    expect(restored.points, recording.points);
    expect(restored.km, closeTo(recording.km, 1e-9));
    expect(restored.isPaused, isTrue);
    expect(restored.elapsed, const Duration(minutes: 2));

    restored.resume();
    walk(restored, 52.002);
    now = now.add(const Duration(days: 1));
    final again = (await store.load(owner))!;
    expect(again.points, hasLength(3));
    expect(again.elapsed, const Duration(minutes: 3));
  });

  test('a line cut off by a crash is skipped', () async {
    final recording = await store.start(owner);
    walk(recording, 52);
    walk(recording, 52.001);
    final file = directory.listSync().single as File;
    file.writeAsStringSync('[52.002,21,17', mode: FileMode.append);

    final restored = (await store.load(owner))!;
    expect(restored.points, hasLength(2));
    restored.resume();
    walk(restored, 52.003);
    expect((await store.load(owner))!.points, hasLength(3));
  });

  test('recordings belong to accounts and disappear when deleted', () async {
    final recording = await store.start(owner);
    walk(recording, 52);
    walk(recording, 52.001);
    expect(await store.load('b@example.com'), isNull);

    recording.delete();
    expect(await store.load(owner), isNull);
    expect(directory.listSync(), isEmpty);
  });

  test('remembers the trail it was sent as', () async {
    final recording = await store.start(owner);
    walk(recording, 52);
    walk(recording, 52.001);
    recording
      ..pause()
      ..markSent(9);
    final restored = (await store.load(owner))!;
    expect(restored.trailId, 9);
    expect(restored.points, hasLength(2));
    expect(restored.elapsed, recording.elapsed);
  });

  test('a recording without a route is not worth recovering', () async {
    walk(await store.start(owner), 52);
    expect(await store.load(owner), isNull);
  });

  test('thinOut keeps both ends and the limit', () {
    final points = [for (var i = 0; i < 25; i++) LatLng(50 + i / 10, 21)];
    expect(thinOut(points, 25), same(points));
    final thin = thinOut(points, 10);
    expect(thin, hasLength(10));
    expect(thin.first, points.first);
    expect(thin.last, points.last);
  });
}
