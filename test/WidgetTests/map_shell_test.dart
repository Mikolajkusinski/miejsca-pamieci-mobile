import 'dart:async';
import 'dart:io';

// Plurals need a language; the tests read the keys.
// ignore: implementation_imports
import 'package:easy_localization/src/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';
import 'package:memo_places_mobile/Objects/place.dart';
import 'package:memo_places_mobile/Objects/short_place.dart';
import 'package:memo_places_mobile/Objects/short_trail.dart';
import 'package:memo_places_mobile/Objects/trail.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:memo_places_mobile/forum/forum_page.dart';
import 'package:memo_places_mobile/forum/forum_place_page.dart';
import 'package:memo_places_mobile/map/map_islands.dart';
import 'package:memo_places_mobile/map/map_shell.dart';
import 'package:memo_places_mobile/map/map_selection.dart';
import 'package:memo_places_mobile/map/memory_sheet.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_client.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/forum_repository.dart';
import 'package:memo_places_mobile/services/location_service.dart';
import 'package:memo_places_mobile/services/offline_sync_service.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:memo_places_mobile/services/session_store.dart';
import 'package:memo_places_mobile/services/trail_recording.dart';
import 'package:memo_places_mobile/services/trails_repository.dart';
import 'package:memo_places_mobile/theme/theme_provider.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StubAuthService implements AuthService {
  @override
  Future<String?> currentIdToken() async => null;

  @override
  bool get isConfigured => false;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

ApiClient _emptyApi() => ApiClient(
  StubAuthService(),
  inner: MockClient((_) async => http.Response('[]', 200)),
);

ApiClient _forumApi() => ApiClient(
  StubAuthService(),
  inner: MockClient(
    (request) async => http.Response(
      request.url.path.endsWith('/places')
          ? '{"items": [], "total": 0, "asOf": "2026-12-26T10:00:00+00:00"}'
          : '[]',
      200,
    ),
  ),
);

final _stubPlace = ShortPlace(
  id: 7,
  placeName: 'Fort VII',
  creationDate: '2024-05-12',
  lng: 16.9,
  lat: 52.4,
  user: 1,
  sortof: 1,
  type: 1,
  period: 1,
  moderation: const Moderation(ModerationStatus.verified),
);

/// The list has fewer points.
const _fullRoute = [LatLng(52.1, 21), LatLng(52.15, 21.1), LatLng(52.2, 21)];

final _stubTrail = ShortTrail(
  id: 3,
  trailName: 'Szlak fortów',
  creationDate: '2024-05-12',
  user: 1,
  type: 2,
  period: 1,
  moderation: const Moderation(ModerationStatus.verified),
  coordinates: const [LatLng(52.4, 16.9), LatLng(52.5, 16.9)],
);

class StubCatalogRepository extends CatalogRepository {
  StubCatalogRepository() : super(_emptyApi());

  @override
  Future<List<Category>> getTypes() async => const [
    Category(id: 1, name: 'Istniejące', order: 1),
    Category(id: 2, name: 'Nieistniejące', order: 2),
  ];
}

class StubPlacesRepository extends PlacesRepository {
  List<ShortPlace> places = [_stubPlace];

  StubPlacesRepository() : super(_emptyApi(), CatalogRepository(_emptyApi()));

  @override
  Future<List<ShortPlace>> getAll() async => places;

  @override
  Future<Place> getById(int id) async => Place(
    id: id,
    placeName: 'Fort VII',
    description: 'A place of memory.',
    creationDate: '2024-05-12',
    lng: 16.9,
    lat: 52.4,
    user: 1,
    moderation: const Moderation(ModerationStatus.verified),
    forumOpen: true,
    sortof: 1,
    type: 1,
    period: 1,
    periodCategory: const Category(id: 6, name: 'WWII', order: 1),
    images: const [],
  );
}

/// The list leaves out a place whose edit waits for a moderator.
class WaitingPlacesRepository extends StubPlacesRepository {
  /// Only its author and moderators can open it.
  final bool allowed;

  WaitingPlacesRepository({required this.allowed}) {
    places = [];
  }

  @override
  Future<Place> getById(int id) => allowed
      ? super.getById(id)
      : throw const ApiException('not found', 404);
}

class StubTrailsRepository extends TrailsRepository {
  StubTrailsRepository() : super(_emptyApi(), CatalogRepository(_emptyApi()));

  @override
  Future<List<ShortTrail>> getAll() async => [_stubTrail];

  @override
  Future<Trail> getById(int id) async => Trail(
    id: id,
    trailName: _stubTrail.trailName,
    description: '',
    creationDate: _stubTrail.creationDate,
    user: 0,
    type: 1,
    period: 1,
    moderation: _stubTrail.moderation,
    coordinates: _fullRoute,
  );
}

class StubSessionStore extends SessionStore {
  Session? session;

  StubSessionStore(this.session);

  @override
  Future<Session?> load() async => session;

  @override
  Future<void> save(Session session) async => this.session = session;

  @override
  Future<void> clear() async => session = null;
}

class StubAccounts extends AccountRepository {
  final Account? account;

  /// Null: the server doesn't accept the sign-in.
  StubAccounts(this.account) : super(_emptyApi());

  @override
  Future<Account> me() async =>
      account ?? (throw const ApiException('expired', 401));
}

class SlowAccounts extends StubAccounts {
  final answer = Completer<Account>();

  SlowAccounts() : super(null);

  @override
  Future<Account> me() => answer.future;
}

late Directory _directory;
RecordingStore _recordings() =>
    RecordingStore(directory: () async => _directory);

class DeniedForeverLocationService extends LocationService {
  const DeniedForeverLocationService();

  @override
  Future<LocationResult> getCurrent() async => const LocationDeniedForever();
}

/// The first fix comes when [fix] completes. Like the plugin: one stream.
class SlowLocationService extends LocationService {
  final fix = Completer<LocationResult>();
  final List<String> log = [];
  bool _open = false;

  @override
  Future<LocationResult?> problem() async => null;

  @override
  Future<LocationResult> getCurrent() => fix.future;

  @override
  Stream<Position> positionStream({LocationSettings? settings}) {
    expect(_open, isFalse, reason: 'the previous stream is still open');
    _open = true;
    log.add(settings == null ? 'map' : 'recording');
    return StreamController<Position>(
      onCancel: () async => _open = false,
    ).stream;
  }
}

final _session = Session(
  user: User(id: 1, username: 'Miko', email: 'miko@example.com'),
);

Widget _shell({
  Session? session,
  bool showWelcome = false,
  Account? account = const Account(id: 1, username: 'Miko'),
  SessionStore? store,
  AccountRepository? accounts,
  PlacesRepository? places,
  LocationService location = const DeniedForeverLocationService(),
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => ThemeProvider()),
      Provider<SessionStore>.value(value: store ?? StubSessionStore(session)),
      Provider<AccountRepository>(create: (_) => accounts ?? StubAccounts(account)),
      Provider<CatalogRepository>(create: (_) => StubCatalogRepository()),
      Provider<PlacesRepository>(create: (_) => places ?? StubPlacesRepository()),
      Provider<OfflineSyncService>(
        create: (context) =>
            OfflineSyncService(context.read<PlacesRepository>()),
      ),
      Provider<TrailsRepository>(create: (_) => StubTrailsRepository()),
      Provider<ForumRepository>(create: (_) => ForumRepository(_forumApi())),
    ],
    child: MaterialApp(
      home: MapShell(
        showWelcome: showWelcome,
        recordingStore: _recordings(),
        locationService: location,
        mapOverride: const SizedBox.expand(),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    // The app's localization delegates do this.
    await initializeDateFormatting();
    Localization.load(const Locale('en'));
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _directory = Directory.systemTemp.createTempSync('shell');
    addTearDown(() => _directory.deleteSync(recursive: true));
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('PonnamKarthik/fluttertoast'),
      (_) async => true,
    );
  });

  testWidgets('guests see the map controls and are sent to sign in to add', (
    tester,
  ) async {
    await tester.pumpWidget(_shell());
    await tester.pumpAndSettle();

    expect(find.text(LocaleKeys.search), findsOneWidget);
    expect(find.byType(MapControls), findsOneWidget);
    expect(find.text(LocaleKeys.sign_in), findsOneWidget);
    expect(find.text(LocaleKeys.add_to_map), findsOneWidget);
    // Permanently denied location shows guidance, not a spinner.
    expect(
      find.text(LocaleKeys.permissions_permanently_denied),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('signed-in users choose between a place and a trail', (
    tester,
  ) async {
    await tester.pumpWidget(_shell(session: _session));
    await tester.pumpAndSettle();

    expect(find.text('M'), findsOneWidget);
    await tester.tap(find.text(LocaleKeys.add_to_map));
    await tester.pumpAndSettle();
    expect(find.text(LocaleKeys.add_place), findsOneWidget);
    expect(find.text(LocaleKeys.record_trail), findsOneWidget);
  });

  testWidgets('a sign-in the server refuses ends, also on the screen', (
    tester,
  ) async {
    await tester.pumpWidget(_shell(session: _session, account: null));
    await tester.pumpAndSettle();
    expect(find.text('M'), findsNothing);
    expect(find.text(LocaleKeys.sign_in), findsOneWidget);
    // The toast has its own timer.
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('the name comes from the server', (tester) async {
    await tester.pumpWidget(
      _shell(
        session: _session,
        account: const Account(id: 1, username: 'Zofia'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Z'), findsOneWidget);
  });

  testWidgets('a late answer does not undo signing out', (tester) async {
    final store = StubSessionStore(_session);
    final accounts = SlowAccounts();
    await tester.pumpWidget(_shell(store: store, accounts: accounts));
    await tester.pumpAndSettle();
    await store.clear();
    accounts.answer.complete(const Account(id: 1, username: 'Zofia'));
    await tester.pumpAndSettle();
    expect(store.session, isNull);
  });

  testWidgets('the forum can end with a place on the map', (tester) async {
    await tester.pumpWidget(_shell(session: _session));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(LocaleKeys.forum));
    await tester.pumpAndSettle();
    expect(find.byType(ForumPage), findsOneWidget);
    Navigator.pop(tester.element(find.byType(ForumPage)), 7);
    await tester.pumpAndSettle();
    expect(find.byType(MemorySheet), findsOneWidget);

    await tester.tap(find.text(LocaleKeys.forum_talks));
    await tester.pumpAndSettle();
    expect(find.byType(ForumPlacePage), findsOneWidget);
  });

  testWidgets('a place the map does not list is opened, or explained', (
    tester,
  ) async {
    final toasts = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('PonnamKarthik/fluttertoast'),
      (call) async {
        toasts.add((call.arguments as Map?)?['msg']);
        return true;
      },
    );
    for (final allowed in [true, false]) {
      await tester.pumpWidget(
        _shell(
          session: _session,
          places: WaitingPlacesRepository(allowed: allowed),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(LocaleKeys.forum));
      await tester.pumpAndSettle();
      Navigator.pop(tester.element(find.byType(ForumPage)), 7);
      await tester.pumpAndSettle();
      expect(
        find.byType(MemorySheet),
        allowed ? findsOneWidget : findsNothing,
      );
      expect(toasts, allowed ? isEmpty : [LocaleKeys.place_not_on_map]);
      // Toasts have their own timer.
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('offers to recover an unfinished recording', (tester) async {
    final recording = await _recordings().start(_session.user.email);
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
    await tester.pumpWidget(_shell(session: _session));
    await tester.pumpAndSettle();
    expect(find.text(LocaleKeys.recover_title), findsOneWidget);
    expect(find.text(LocaleKeys.recover_continue), findsOneWidget);
    expect(find.text(LocaleKeys.recover_finish), findsOneWidget);

    await tester.tap(find.text(LocaleKeys.recover_discard));
    await tester.pumpAndSettle();
    expect(_directory.listSync(), isNotEmpty);
    await tester.tap(find.text(LocaleKeys.record_discard));
    await tester.pumpAndSettle();
    expect(find.text(LocaleKeys.recover_title), findsNothing);
    expect(_directory.listSync(), isEmpty);
  });

  testWidgets('the first fix does not take the stream from the recorder', (
    tester,
  ) async {
    final location = SlowLocationService();
    await tester.pumpWidget(_shell(session: _session, location: location));
    await tester.pumpAndSettle();
    await tester.tap(find.text(LocaleKeys.add_to_map));
    await tester.pumpAndSettle();
    await tester.tap(find.text(LocaleKeys.record_trail));
    await tester.pumpAndSettle();
    expect(location.log, ['map']);

    location.fix.complete(
      LocationOk(
        Position(
          latitude: 52,
          longitude: 21,
          timestamp: DateTime(2026),
          accuracy: 5,
          altitude: 0,
          altitudeAccuracy: 5,
          heading: 0,
          headingAccuracy: 5,
          speed: 0,
          speedAccuracy: 1,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(location.log, ['map']);

    // The map follows the user again when the recorder closes.
    await tester.tap(find.text(LocaleKeys.cancel));
    await tester.pumpAndSettle();
    expect(find.text(LocaleKeys.add_to_map), findsOneWidget);
    expect(location.log, ['map', 'map']);
  });

  testWidgets('an ended session closes the add menu', (tester) async {
    final accounts = SlowAccounts();
    await tester.pumpWidget(_shell(session: _session, accounts: accounts));
    await tester.pumpAndSettle();
    await tester.tap(find.text(LocaleKeys.add_to_map));
    await tester.pumpAndSettle();
    expect(find.text(LocaleKeys.record_trail), findsOneWidget);

    accounts.answer.completeError(const ApiException('expired', 401));
    await tester.pumpAndSettle();
    expect(find.text(LocaleKeys.record_trail), findsNothing);
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('an entry deleted on another screen leaves the map', (
    tester,
  ) async {
    final places = StubPlacesRepository();
    await tester.pumpWidget(_shell(session: _session, places: places));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'fort');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fort VII', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.byType(DraggableScrollableSheet), findsOneWidget);

    await tester.tap(find.text('M'));
    await tester.pumpAndSettle();
    expect(find.text(LocaleKeys.my_objects), findsOneWidget);
    places.places = [];
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(LocaleKeys.my_objects), findsNothing);
    expect(find.byType(DraggableScrollableSheet), findsNothing);
  });

  testWidgets('search finds places and trails', (tester) async {
    await tester.pumpWidget(_shell());
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'fort');
    await tester.pumpAndSettle();
    expect(find.text('Fort VII', findRichText: true), findsOneWidget);
    expect(find.text('Szlak fortów', findRichText: true), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nothing like that');
    await tester.pumpAndSettle();
    expect(find.text(LocaleKeys.no_results), findsOneWidget);
  });

  testWidgets('the map controls stay in place while the sheet is open', (
    tester,
  ) async {
    await tester.pumpWidget(_shell());
    await tester.pumpAndSettle();
    final controls = tester.getRect(find.byType(MapControls));

    await tester.enterText(find.byType(TextField), 'fort');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fort VII', findRichText: true));
    await tester.pumpAndSettle();

    expect(find.byType(DraggableScrollableSheet), findsOneWidget);
    expect(find.text('Fort VII'), findsOneWidget);
    expect(find.text('WWII'), findsOneWidget);
    expect(tester.getRect(find.byType(MapControls)), controls);

    await tester.tap(find.byTooltip(LocaleKeys.close));
    await tester.pumpAndSettle();
    expect(find.byType(DraggableScrollableSheet), findsNothing);
    expect(tester.getRect(find.byType(MapControls)), controls);

    // Searching works again after a result was chosen.
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'szlak');
    await tester.pumpAndSettle();
    expect(find.text('Szlak fortów', findRichText: true), findsOneWidget);
  });

  testWidgets('the sheet of a trail hands its whole route to the map', (
    tester,
  ) async {
    List<LatLng>? route;
    await tester.pumpWidget(
      Provider<TrailsRepository>(
        create: (_) => StubTrailsRepository(),
        child: MaterialApp(
          home: MemorySheet(
            selection: SelectedTrail(_stubTrail),
            onClose: () {},
            onRoute: (points) => route = points,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(route, _fullRoute);
  });

  testWidgets('dragging the sheet down closes it', (tester) async {
    await tester.pumpWidget(_shell());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'fort');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fort VII', findRichText: true));
    await tester.pumpAndSettle();

    await tester.fling(find.text('Fort VII'), const Offset(0, 500), 1500);
    await tester.pumpAndSettle();
    expect(find.byType(DraggableScrollableSheet), findsNothing);
  });

  testWidgets('filters limit places and trails, and the badge counts them', (
    tester,
  ) async {
    await tester.pumpWidget(_shell());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(LocaleKeys.filters));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nieistniejące'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(LocaleKeys.show_on_map));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'fort');
    await tester.pumpAndSettle();
    expect(find.text('Szlak fortów', findRichText: true), findsOneWidget);
    expect(find.text('Fort VII', findRichText: true), findsNothing);
  });

  testWidgets('the introduction shows once and then gives way to the map', (
    tester,
  ) async {
    await tester.pumpWidget(_shell(showWelcome: true));
    await tester.pumpAndSettle();
    expect(find.byType(MapControls), findsNothing);
    expect(find.text(LocaleKeys.permissions_permanently_denied), findsNothing);

    await tester.tap(find.text(LocaleKeys.go_to_map));
    await tester.pumpAndSettle();
    expect(find.byType(MapControls), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('welcomePageDisplayed'), isTrue);
  });
}
