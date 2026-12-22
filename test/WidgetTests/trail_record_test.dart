import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/services/location_service.dart';
import 'package:memo_places_mobile/trail_record_page.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

class _Walk extends LocationService {
  final StreamController<Position> positions;

  const _Walk(this.positions);

  @override
  Stream<Position> positionStream({LocationSettings? settings}) =>
      positions.stream;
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
  late StreamController<Position> positions;

  setUp(() {
    positions = StreamController();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(
          'dev.flutter.pigeon.wakelock_plus_platform_interface.WakelockPlusApi.toggle',
          (_) async => const StandardMessageCodec().encodeMessage([null]),
        );
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => TrailRecordPage(
                  startLocation: const LatLng(52, 21),
                  locationService: _Walk(positions),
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
    await tester.pumpAndSettle();
  }

  FilledButton finish(WidgetTester tester) => tester.widget(
    find.ancestor(
      of: find.text(LocaleKeys.record_finish),
      matching: find.bySubtype<FilledButton>(),
    ),
  );

  testWidgets('counts the distance and lets finish only a walked trail', (
    tester,
  ) async {
    await open(tester);
    expect(find.textContaining(LocaleKeys.keep_app_open_info), findsOneWidget);
    // The status sits at the top, the buttons at the bottom of the screen.
    expect(
      tester.getCenter(find.text(LocaleKeys.record_trail)).dy,
      lessThan(200),
    );
    expect(
      tester.getCenter(find.text(LocaleKeys.record_start)).dy,
      greaterThan(500),
    );

    await tester.tap(find.text(LocaleKeys.record_start));
    await tester.pump();
    expect(find.text('0.00 km'), findsOneWidget);
    expect(finish(tester).onPressed, isNull);

    positions
      ..add(_at(52, 0))
      ..add(_at(52.001, 30));
    await tester.pump();
    await tester.pump();
    expect(find.text('0.11 km'), findsOneWidget);
    expect(finish(tester).onPressed, isNotNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('asks before it throws a recording away', (tester) async {
    await open(tester);
    await tester.tap(find.text(LocaleKeys.record_start));
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(LocaleKeys.record_discard_title), findsOneWidget);

    await tester.tap(find.text(LocaleKeys.cancel));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(LocaleKeys.record_finish), findsOneWidget);

    await tester.tap(find.text(LocaleKeys.record_discard));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(LocaleKeys.record_discard),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });
}
