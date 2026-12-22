import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memo_places_mobile/Objects/short_place.dart';
import 'package:memo_places_mobile/Objects/short_trail.dart';
import 'package:memo_places_mobile/map/map_selection.dart';
import 'package:memo_places_mobile/my_objects.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_client.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:memo_places_mobile/services/trails_repository.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

class StubAuthService implements AuthService {
  @override
  Future<String?> currentIdToken() async => null;

  @override
  bool get isConfigured => false;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

ApiClient _api() => ApiClient(
  StubAuthService(),
  inner: MockClient((_) async => http.Response('{"id": 7}', 200)),
);

class StubPlaces extends PlacesRepository {
  final List<ShortPlace> places;

  StubPlaces(this.places) : super(_api(), CatalogRepository(_api()));

  @override
  Future<List<ShortPlace>> getByUser(int userId) async {
    expect(userId, 7);
    return places;
  }

  @override
  Future<void> delete(int id) async =>
      places.removeWhere((place) => place.id == id);
}

class StubTrails extends TrailsRepository {
  final List<ShortTrail> trails;

  StubTrails(this.trails) : super(_api(), CatalogRepository(_api()));

  @override
  Future<List<ShortTrail>> getByUser(int userId) async => trails;
}

ShortPlace _place(int id, String name, [Map<String, dynamic> more = const {}]) =>
    ShortPlace.fromJson({
      'id': id,
      'placeName': name,
      'lng': 16.9,
      'lat': 52.4,
      'typeId': 1,
      'sortofId': 1,
      'periodId': 1,
      'creationDate': '2026-12-0$id',
      ...more,
    });

void main() {
  setUpAll(initializeDateFormatting);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('PonnamKarthik/fluttertoast'),
          (_) async => true,
        );
  });

  Object? result;

  Future<void> open(
    WidgetTester tester, {
    List<ShortPlace> places = const [],
    List<ShortTrail> trails = const [],
  }) async {
    result = null;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider(create: (_) => AccountRepository(_api())),
          Provider<PlacesRepository>(create: (_) => StubPlaces([...places])),
          Provider<TrailsRepository>(create: (_) => StubTrails([...trails])),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await Navigator.push<Object>(
                context,
                MaterialPageRoute(builder: (_) => const MyObjects()),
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

  final places = [
    _place(1, 'Fort VII', {'verified': true}),
    _place(2, 'Mogiła'),
    _place(3, 'Kopiec', {
      'rejectedAt': '2026-12-05T10:00:00Z',
      'rejectionReason': 'no_sources',
    }),
  ];

  testWidgets('an empty list leads back to the map', (tester) async {
    await open(tester);
    await tester.tap(find.text(LocaleKeys.add_first_place));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('shows the states, with what needs fixing first', (tester) async {
    await open(tester, places: places);
    for (final status in [
      LocaleKeys.status_verified,
      LocaleKeys.status_pending,
      LocaleKeys.status_rejected,
      LocaleKeys.unverified_info,
      LocaleKeys.reason,
    ]) {
      expect(find.text(status), findsOneWidget);
    }
    double y(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(y('Kopiec'), lessThan(y('Mogiła')));
    expect(y('Mogiła'), lessThan(y('Fort VII')));
  });

  testWidgets('trails have their own tab', (tester) async {
    await open(
      tester,
      places: places,
      trails: [
        ShortTrail.fromJson(const {
          'id': 5,
          'pathName': 'Szlak fortów',
          'typeId': 1,
          'periodId': 1,
          'verified': true,
        }),
      ],
    );
    expect(find.text('Szlak fortów'), findsNothing);
    await tester.tap(find.text(LocaleKeys.trails_tab));
    await tester.pumpAndSettle();
    expect(find.text('Szlak fortów'), findsOneWidget);
    expect(find.text('Fort VII'), findsNothing);
    expect(find.text(LocaleKeys.unverified_info), findsNothing);
  });

  testWidgets('tapping an entry asks to show it on the map', (tester) async {
    await open(tester, places: places);
    await tester.tap(find.text('Mogiła'));
    await tester.pumpAndSettle();
    expect((result! as SelectedPlace).place.id, 2);
  });

  testWidgets('deletes only after a confirmation', (tester) async {
    await open(tester, places: places);
    final delete = find.byTooltip(LocaleKeys.delete).first;
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text(LocaleKeys.cancel));
    await tester.pumpAndSettle();
    expect(find.text('Kopiec'), findsOneWidget);

    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text(LocaleKeys.delete));
    await tester.pumpAndSettle();
    expect(find.text('Kopiec'), findsNothing);
    expect(find.text('Mogiła'), findsOneWidget);
    // The toast has its own timer.
    await tester.pump(const Duration(seconds: 10));
  });
}
