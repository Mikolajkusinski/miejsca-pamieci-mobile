import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';
import 'package:memo_places_mobile/Objects/trail.dart';
import 'package:memo_places_mobile/services/api_client.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/trail_recording.dart';
import 'package:memo_places_mobile/services/trails_repository.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/trail_form.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

class StubAuthService implements AuthService {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

ApiClient _api() => ApiClient(
  StubAuthService(),
  inner: MockClient((_) async => http.Response('[]', 200)),
);

class StubCatalog extends CatalogRepository {
  StubCatalog() : super(_api());

  static const _one = [Category(id: 1, name: 'one', order: 1)];

  @override
  Future<List<Category>> getTypes() async => _one;

  @override
  Future<List<Category>> getPeriods() async => _one;
}

class StubTrails extends TrailsRepository {
  /// Null: deleted on the server.
  Trail? stored;
  final List<String> log = [];

  StubTrails(this.stored) : super(_api(), CatalogRepository(_api()));

  @override
  Future<Trail> getById(int id) async =>
      stored ?? (throw const ApiException('not found', 404));

  @override
  Future<int> create(TrailDraft draft) async {
    log.add('create');
    return 10;
  }

  @override
  Future<void> update(int id, TrailDraft draft) async =>
      log.add('update $id ${draft.pathName}');
}

Trail _trail(ModerationStatus status) => Trail(
  id: 9,
  trailName: 'Szlak',
  description: 'd',
  creationDate: '',
  coordinates: const [LatLng(52, 21), LatLng(52.001, 21)],
  user: 1,
  type: 1,
  period: 1,
  moderation: Moderation(status),
  images: const [],
);

void main() {
  late Directory directory;
  late RecordingStore store;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('forms');
    store = RecordingStore(directory: () async => directory);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('PonnamKarthik/fluttertoast'),
          (_) async => true,
        );
  });
  tearDown(() => directory.deleteSync(recursive: true));

  Future<TrailRecording> sentRecording() async {
    final recording = await store.start('a@example.com');
    for (final (second, latitude) in [(0, 52.0), (30, 52.001)]) {
      recording.add(
        Position(
          latitude: latitude,
          longitude: 21,
          timestamp: DateTime(2026, 1, 1, 12, 0, second),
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
    return recording
      ..pause()
      ..markSent(9);
  }

  Future<void> open(WidgetTester tester, StubTrails trails, Widget form) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<CatalogRepository>(create: (_) => StubCatalog()),
          Provider<TrailsRepository>.value(value: trails),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => form),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    // The toast has its own timer.
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('a recording that was already sent changes its trail', (
    tester,
  ) async {
    final trails = StubTrails(_trail(ModerationStatus.pending));
    await open(
      tester,
      trails,
      TrailForm.forRecording(await sentRecording()),
    );
    expect(find.text('Szlak'), findsOneWidget);
    await save(tester, LocaleKeys.save);
    expect(trails.log, ['update 9 Szlak']);
  });

  testWidgets('a sent trail deleted meanwhile starts as a new one', (
    tester,
  ) async {
    final trails = StubTrails(null);
    final recording = await sentRecording();
    await open(tester, trails, TrailForm.forRecording(recording));
    expect(find.text(LocaleKeys.add_trail), findsOneWidget);
    expect(find.text('Szlak'), findsNothing);
  });

  testWidgets('a rejected entry is resubmitted only with a change', (
    tester,
  ) async {
    final trails = StubTrails(null);
    await open(
      tester,
      trails,
      TrailForm.edit(_trail(ModerationStatus.rejected)),
    );
    await save(tester, LocaleKeys.save_and_resubmit);
    expect(trails.log, isEmpty);
    expect(find.text(LocaleKeys.save_and_resubmit), findsOneWidget);

    await tester.enterText(find.text('Szlak'), 'Szlak 2');
    await save(tester, LocaleKeys.save_and_resubmit);
    expect(trails.log, ['update 9 Szlak 2']);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('Back does not close the busy dialog', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => runWithBusyOverlay(
              context,
              () => Future<void>.delayed(const Duration(seconds: 1)),
            ),
            child: const Text('save'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('save'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('save'), findsOneWidget);
  });
}
