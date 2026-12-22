import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/services/location_service.dart';
import 'package:memo_places_mobile/services/trail_recording.dart';
import 'package:memo_places_mobile/trail_record_page.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Like the plugin: one stream at a time, opened for the map or for recording.
class _Walk extends LocationService {
  final List<String> log = [];
  LocationResult? denied;
  StreamController<Position>? positions;

  @override
  Future<LocationResult?> problem() async => denied;

  @override
  Stream<Position> positionStream({LocationSettings? settings}) {
    expect(positions, isNull, reason: 'the previous stream is still open');
    final kind = settings == null ? 'map' : 'recording';
    log.add('open $kind');
    return (positions = StreamController(
      // Async, because the default future never completes in a widget test.
      onCancel: () async {
        log.add('close $kind');
        positions = null;
      },
    )).stream;
  }
}

Position _at(double lat, int second) => Position(
  latitude: lat,
  longitude: 21,
  timestamp: DateTime(2026, 1, 1, 12, 0, second),
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 5,
  heading: 0,
  headingAccuracy: 5,
  speed: 1,
  speedAccuracy: 1,
);

void main() {
  const owner = 'a@example.com';
  late _Walk walk;
  late Directory directory;
  late RecordingStore store;

  setUp(() {
    walk = _Walk();
    directory = Directory.systemTemp.createTempSync('recording');
    store = RecordingStore(directory: () async => directory);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('PonnamKarthik/fluttertoast'),
          (_) async => true,
        );
  });
  tearDown(() => directory.deleteSync(recursive: true));

  Future<void> settle(WidgetTester tester) async {
    // The clock on the screen ticks, so pumpAndSettle would never end.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> open(WidgetTester tester, {TrailRecording? unfinished}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => TrailRecordPage(
                  owner: owner,
                  startLocation: const LatLng(52, 21),
                  unfinished: unfinished,
                  store: store,
                  locationService: walk,
                  mapOverride: const SizedBox.expand(),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await settle(tester);
  }

  Future<void> go(WidgetTester tester, List<Position> positions) async {
    positions.forEach(walk.positions!.add);
    await settle(tester);
  }

  ButtonStyleButton finish(WidgetTester tester) => tester.widget(
    find.ancestor(
      of: find.text(LocaleKeys.record_finish),
      matching: find.bySubtype<FilledButton>(),
    ),
  );

  testWidgets('counts the distance and lets finish only a walked trail', (
    tester,
  ) async {
    await open(tester);
    // The status sits at the top, the buttons at the bottom of the screen.
    expect(
      tester.getCenter(find.text(LocaleKeys.record_trail)).dy,
      lessThan(200),
    );
    expect(
      tester.getCenter(find.text(LocaleKeys.record_start)).dy,
      greaterThan(500),
    );

    await tap(tester, LocaleKeys.record_start);
    expect(find.text('0.00 km'), findsOneWidget);
    expect(finish(tester).onPressed, isNull);

    await go(tester, [_at(52, 0), _at(52.001, 30)]);
    expect(find.text('0.11 km'), findsOneWidget);
    expect(finish(tester).onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a pause ends background tracking and ignores the way', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, LocaleKeys.record_start);
    await go(tester, [_at(52, 0), _at(52.001, 30)]);

    await tap(tester, LocaleKeys.record_pause);
    expect(find.text(LocaleKeys.record_paused), findsOneWidget);
    await go(tester, [_at(52.002, 50)]);
    expect(find.text('0.11 km'), findsOneWidget);

    await tap(tester, LocaleKeys.record_resume);
    expect(find.text(LocaleKeys.recording), findsOneWidget);
    expect(walk.log, [
      'open map',
      'close map',
      'open recording',
      'close recording',
      'open map',
      'close map',
      'open recording',
    ]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('says why it cannot start', (tester) async {
    walk.denied = const LocationServicesOff();
    await open(tester);
    await tap(tester, LocaleKeys.record_start);
    expect(find.text(LocaleKeys.record_start), findsOneWidget);
    expect(directory.listSync(), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('asks before it throws a recording away', (tester) async {
    await open(tester);
    await tap(tester, LocaleKeys.record_start);
    await go(tester, [_at(52, 0), _at(52.001, 30)]);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text(LocaleKeys.record_discard_title), findsOneWidget);
    await tap(tester, LocaleKeys.cancel);
    expect(find.text(LocaleKeys.record_finish), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);
    await tap(tester, LocaleKeys.record_discard);
    expect(find.text('open'), findsOneWidget);
    // The map can follow the user again, and nothing is left behind.
    expect(walk.positions, isNull);
    expect(directory.listSync(), isEmpty);
  });

  testWidgets('a recording kept for later goes on where it stopped', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, LocaleKeys.record_start);
    await go(tester, [_at(52, 0), _at(52.001, 30)]);
    await tester.binding.handlePopRoute();
    await settle(tester);
    await tap(tester, LocaleKeys.record_later);
    expect(find.text('open'), findsOneWidget);

    final unfinished = await store.load(owner);
    await open(tester, unfinished: unfinished);
    expect(find.text(LocaleKeys.recording), findsOneWidget);
    expect(find.text('0.11 km'), findsOneWidget);
    await go(tester, [_at(52.002, 59)]);
    expect(find.text('0.22 km'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
