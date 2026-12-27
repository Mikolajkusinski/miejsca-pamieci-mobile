import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:memo_places_mobile/Objects/offline_place.dart';
import 'package:memo_places_mobile/Objects/remote_image.dart';
import 'package:memo_places_mobile/services/api_client.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/offline_queue.dart';
import 'package:memo_places_mobile/services/offline_sync_service.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class StubAuthService implements AuthService {
  @override
  Future<String?> currentIdToken() async => 't';

  @override
  bool get isConfigured => true;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Fails for chosen place names or photos, with a chosen status code.
class StubPlacesRepository extends PlacesRepository {
  final Map<String, int?> createErrors = {};
  String? errorType;
  int attempts = 0;
  final Map<String, int?> uploadErrors = {};
  final List<String> created = [];
  final List<String> uploaded = [];

  StubPlacesRepository()
      : super(
          ApiClient(StubAuthService(),
              inner: MockClient((_) async => http.Response('{}', 500))),
          CatalogRepository(ApiClient(StubAuthService(),
              inner: MockClient((_) async => http.Response('[]', 200)))),
        );

  @override
  Future<int> create(PlaceDraft draft) async {
    attempts++;
    if (createErrors.containsKey(draft.placeName)) {
      throw ApiException('refused', createErrors[draft.placeName], errorType);
    }
    created.add(draft.placeName);
    return created.length;
  }

  @override
  Future<RemoteImage> uploadImage(int placeId, File image) async {
    final name = p.basename(image.path);
    if (uploadErrors.containsKey(name)) {
      throw ApiException('photo refused', uploadErrors[name]);
    }
    uploaded.add(name);
    return RemoteImage(id: uploaded.length, url: name);
  }
}

const me = 'me@example.com';

OfflinePlace offlinePlace(String name,
        {String owner = me, List<String> images = const []}) =>
    OfflinePlace(
      localId: name,
      owner: owner,
      placeName: name,
      description: 'd',
      lat: 52.0,
      lng: 16.0,
      sortof: 1,
      type: 1,
      period: 1,
      images: images,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late OfflineQueue queue;
  late StubPlacesRepository repo;
  late OfflineSyncService sync;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    directory = await Directory.systemTemp.createTemp('offline_sync_test');
    queue = OfflineQueue(directory: () async => directory);
    repo = StubPlacesRepository();
    sync = OfflineSyncService(repo, queue);
  });

  tearDown(() => directory.delete(recursive: true));

  Future<File> photo(String name) =>
      File(p.join(directory.path, name)).writeAsString('photo');

  test('sent places leave the queue, unsent ones wait', () async {
    await queue.add(offlinePlace('works'));
    await queue.add(offlinePlace('server down'));
    repo.createErrors['server down'] = 500;

    final report = await sync.syncPlaces(me);

    expect(report.succeeded, 1);
    expect(report.waiting, 1);
    expect((await queue.load()).single.placeName, 'server down');
    expect((await queue.load()).single.error, isNull);
  });

  test('a failed photo is sent later without creating the place again',
      () async {
    final first = await photo('1.jpg');
    final second = await photo('2.jpg');
    await queue.add(offlinePlace('fort', images: ['1.jpg', '2.jpg']));
    repo.uploadErrors['2.jpg'] = null; // no connection

    expect((await sync.syncPlaces(me)).waiting, 1);
    expect((await queue.load()).single.images, ['2.jpg']);
    expect(first.existsSync(), isFalse);
    expect(second.existsSync(), isTrue);

    repo.uploadErrors.clear();
    expect((await sync.syncPlaces(me)).succeeded, 1);
    expect(repo.created, ['fort']);
    expect(repo.uploaded, ['1.jpg', '2.jpg']);
    expect(await queue.load(), isEmpty);
    expect(second.existsSync(), isFalse);
  });

  test('a refused place keeps the reason and is retried only on request',
      () async {
    await queue.add(offlinePlace('bad'));
    repo.createErrors['bad'] = 400;

    expect((await sync.syncPlaces(me)).rejected, 1);
    expect((await queue.load()).single.error, 'refused');
    expect((await sync.syncPlaces(me)).total, 0);

    repo.createErrors.clear();
    expect((await sync.syncPlaces(me, retryRejected: true)).succeeded, 1);
  });

  test('a limit stops the run, and everything waits', () async {
    for (final (status, type) in [
      (429, null),
      (409, ApiException.tooManyPending),
    ]) {
      repo.attempts = 0;
      repo.errorType = type;
      repo.createErrors['a$status'] = status;
      await queue.add(offlinePlace('a$status'));
      await queue.add(offlinePlace('b$status'));

      final report = await sync.syncPlaces(me);
      expect(report.waiting, 2);
      expect(repo.attempts, 1);
      expect((await queue.load()).map((place) => place.error), [null, null]);

      repo.createErrors.clear();
      expect((await sync.syncPlaces(me)).succeeded, 2);
    }
  });

  test('an expired session does not mark places as refused', () async {
    await queue.add(offlinePlace('fort'));
    repo.createErrors['fort'] = 401;

    expect((await sync.syncPlaces(me)).waiting, 1);
    expect((await queue.load()).single.error, isNull);
  });

  test("another account's places are left alone", () async {
    await queue.add(offlinePlace('theirs', owner: 'other@example.com'));

    expect((await sync.syncPlaces(me)).total, 0);
    expect(repo.created, isEmpty);
    expect(await queue.load(), hasLength(1));
  });

  test('two calls at once send each place once', () async {
    await queue.add(offlinePlace('fort'));
    await Future.wait([sync.syncPlaces(me), sync.syncPlaces(me)]);
    expect(repo.created, ['fort']);
  });

  test('entries saved by earlier versions are still sent', () async {
    await photo('old.jpg');
    SharedPreferences.setMockInitialValues({
      OfflineQueue.prefsKey: jsonEncode([
        {
          'place_name': 'old',
          'description': 'd',
          'lng': 16.0,
          'lat': 52.0,
          'user': 0,
          'sortof': 1,
          'type': 1,
          'period': 1,
          'imagesPaths': ['/var/old-container/Documents/old.jpg'],
        }
      ]),
    });

    expect((await sync.syncPlaces(me)).succeeded, 1);
    expect(repo.uploaded, ['old.jpg']);
    expect(await queue.load(), isEmpty);
  });
}
