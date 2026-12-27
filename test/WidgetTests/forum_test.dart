import 'dart:async';
import 'dart:convert';

// The tests read real texts, plurals included.
// ignore: implementation_imports
import 'package:easy_localization/src/localization.dart';
// ignore: implementation_imports
import 'package:easy_localization/src/translations.dart';
import 'package:flutter/material.dart' hide TextDirection;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:memo_places_mobile/forum/forum_page.dart';
import 'package:memo_places_mobile/forum/forum_place_page.dart';
import 'package:memo_places_mobile/forum/forum_member.dart';
import 'package:memo_places_mobile/forum/forum_widgets.dart';
import 'package:memo_places_mobile/forum/thread_page.dart';
import 'package:memo_places_mobile/internet_checker.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_client.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/forum_repository.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:memo_places_mobile/services/session_store.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/format.dart';
import 'package:memo_places_mobile/sign_in_or_sign_up_page.dart';
import 'package:memo_places_mobile/translations/codegen_loader.g.dart';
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

const _marta = Session(
  user: User(id: 3, username: 'Marta', email: 'm@example.com'),
);

String _ago(Duration time) =>
    DateTime.now().toUtc().subtract(time).toIso8601String();

/// A small forum that remembers what is done to it.
class FakeServer {
  int nextId = 100;

  /// Answer to every change, when it should fail.
  int? failWith;
  Duration? delay;

  /// Requests it is true for wait for [release]: changes before they are made,
  /// reads with their answer ready.
  bool Function(http.Request request)? holds;
  Completer<void> _held = Completer();
  final List<http.Request> requests = [];

  void release() {
    holds = null;
    _held.complete();
    _held = Completer();
  }

  /// An edit of the place waits for a moderator.
  bool placeHidden = false;

  /// Reads whose path ends with this fail.
  String? broken;
  final List<Uri> asked = [];
  final List<Map<String, dynamic>> threads = [
    {
      'id': 1,
      'title': 'Kamienna płyta',
      'content': 'Czy ktoś wie, co to?',
      'createdAt': _ago(const Duration(hours: 3)),
      'userId': 5,
      'authorName': 'Anna Malinowska',
      'likeCount': 4,
      'likedByMe': false,
    },
    {
      'id': 2,
      'title': 'Mój wątek',
      'content': 'Treść wątku',
      'createdAt': _ago(const Duration(days: 3)),
      'userId': 3,
      'authorName': 'Marta',
      'likeCount': 0,
      'likedByMe': false,
    },
  ];
  final List<Map<String, dynamic>> replies = [
    {
      'id': 11,
      'postId': 1,
      'content': 'To płyta z cmentarza.',
      'createdAt': _ago(const Duration(hours: 2)),
      'userId': 6,
      'authorName': 'Piotr Zieliński',
      'authorIsModerator': true,
      'likeCount': 3,
      'likedByMe': false,
    },
    {
      'id': 12,
      'postId': 1,
      'content': 'Byłam tam w niedzielę.',
      'createdAt': _ago(const Duration(hours: 1)),
      'userId': 3,
      'authorName': 'Marta',
      'likeCount': 0,
      'likedByMe': false,
    },
  ];

  Map<String, dynamic> _thread(Map<String, dynamic> thread) {
    final own = replies.where((reply) => reply['postId'] == thread['id']);
    return {
      ...thread,
      'excerpt': thread['content'],
      'commentCount': own.length,
      'lastReplyAt': own.isEmpty ? null : own.last['createdAt'],
    };
  }

  http.Response _json(Object? body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  Future<http.Response> call(http.Request request) async {
    requests.add(request);
    final held = holds?.call(request) ?? false ? _held.future : null;
    if (request.method != 'GET') {
      await held;
      return _answer(request);
    }
    final answer = await _answer(request);
    await held;
    return answer;
  }

  Future<http.Response> _answer(http.Request request) async {
    final path = request.url.pathSegments.skip(2).toList();
    final body = request.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;
    asked.add(request.url);
    if (delay != null) await Future<void>.delayed(delay!);
    if (request.method != 'GET' && failWith != null) {
      return http.Response('', failWith!);
    }
    if (request.method == 'GET' &&
        broken != null &&
        request.url.path.endsWith(broken!)) {
      return http.Response('', 500);
    }
    Map<String, dynamic> entry(List<Map<String, dynamic>> list) =>
        list.firstWhere((item) => '${item['id']}' == path[1]);

    switch ((request.method, path)) {
      case ('GET', ['users', 'me']):
        return _json({'id': 3, 'displayName': 'Marta'});
      case ('GET', ['posts', final id])
          when !threads.any((thread) => '${thread['id']}' == id):
        return http.Response('', 404);
      case ('GET', ['types'] || ['sortofs'] || ['periods']):
        return _json([
          {'id': 1, 'name': '${path.single} 1', 'order': 1},
        ]);
      case ('GET', ['places', _]) when placeHidden:
        return http.Response('', 404);
      case ('GET', ['places', _]):
        return _json({
          'id': 7,
          'placeName': 'Kapliczka',
          'description': 'Murowana.',
          'lat': 52.4,
          'lng': 16.9,
          'typeId': 1,
          'sortofId': 1,
          'periodId': 1,
          'verified': true,
          'creationDate': '2026-10-22',
        });
      case ('GET', ['forum', 'places']):
        final search = request.url.queryParameters['search'] ?? '';
        final found = 'Kapliczka'.toLowerCase().contains(search);
        return _json({
          'total': found ? 1 : 0,
          'asOf': _ago(Duration.zero),
          'items': [
            if (found)
              {
                'id': 7,
                'placeName': placeHidden ? null : 'Kapliczka',
                'typeId': placeHidden ? null : 1,
                'sortofId': placeHidden ? null : 1,
                'periodId': placeHidden ? null : 1,
                'threadCount': threads.length,
                'lastActivityAt': _ago(const Duration(minutes: 12)),
              },
          ],
        });
      case ('GET', ['forum', 'categories']):
        return _json({
          'total': 48,
          'periods': [
            {'id': 1, 'count': 12},
          ],
          'types': [
            {'id': 1, 'count': 39},
          ],
        });
      case ('GET', ['posts']):
        return _json([for (final thread in threads) _thread(thread)]);
      case ('GET', ['posts', _]):
        return _json(_thread(entry(threads)));
      case ('GET', ['posts', final id, 'comments']):
        final skip = int.parse(request.url.queryParameters[r'$skip']!);
        final own = replies.where((reply) => '${reply['postId']}' == id);
        final newest = request.url.queryParameters[r'$orderby']!.contains(
          'desc',
        );
        final ordered = newest ? own.toList().reversed : own;
        return _json(ordered.skip(skip).take(20).toList());
      case ('POST', ['posts', '']):
        threads.insert(0, {
          ...body,
          'id': nextId++,
          'createdAt': _ago(Duration.zero),
          'userId': 3,
          'authorName': 'Marta',
        });
        return _json({'id': nextId}, 201);
      case ('POST', ['posts', final id, 'comments']):
        replies.add({
          ...body,
          'id': nextId++,
          'postId': int.parse(id),
          'createdAt': _ago(Duration.zero),
          'userId': 3,
          'authorName': 'Marta',
        });
        return _json({'id': nextId}, 201);
      case ('POST' || 'DELETE', [final kind, _, 'likes']):
        final liked = request.method == 'POST';
        final item = entry(kind == 'posts' ? threads : replies);
        item['likedByMe'] = liked;
        item['likeCount'] = (item['likeCount'] as int) + (liked ? 1 : -1);
        return http.Response('', 204);
      case ('PUT', [final kind, _]):
        entry(kind == 'posts' ? threads : replies).addAll(body);
        return http.Response('', 204);
      case ('DELETE', [final kind, _]):
        final list = kind == 'posts' ? threads : replies;
        list.remove(entry(list));
        return http.Response('', 204);
    }
    return http.Response('', 404);
  }
}

Widget _app(FakeServer server, Widget page, {Session? session}) {
  final store = StubSessionStore(session);
  final api = ApiClient(
    StubAuthService(),
    inner: MockClient(server.call),
    onUnauthorized: store.clear,
  );
  final catalog = CatalogRepository(api);
  return MultiProvider(
    providers: [
      Provider<SessionStore>.value(value: store),
      Provider<AuthService>.value(value: StubAuthService()),
      Provider<AccountRepository>.value(value: AccountRepository(api)),
      Provider<CatalogRepository>.value(value: catalog),
      Provider<PlacesRepository>.value(value: PlacesRepository(api, catalog)),
      Provider<ForumRepository>.value(value: ForumRepository(api)),
    ],
    child: MaterialApp(
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () async {
              final result = await Navigator.push(
                context,
                forumRoute<Object>(page),
              );
              _popped.add(result);
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
}

final _popped = <Object?>[];
final _toasts = <String>[];

const _threadPage = ThreadPage(threadId: 1, placeName: 'Kapliczka');

Future<FakeServer> _open(
  WidgetTester tester,
  Widget page, {
  Session? session,
  FakeServer? server,
}) async {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final forum = server ?? FakeServer();
  await tester.pumpWidget(_app(forum, page, session: session));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return forum;
}

/// Toasts have their own timer.
Future<void> _endToasts(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 10));

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    Localization.load(
      const Locale('pl'),
      translations: Translations(CodegenLoader.mapLocales['pl']!),
      ignorePluralRules: false,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('PonnamKarthik/fluttertoast'),
          (call) async {
            _toasts.add(call.method);
            return true;
          },
        );
  });

  setUp(_popped.clear);

  testWidgets('times read as people say them', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final context = tester.element(find.byType(SizedBox));
    final now = DateTime(2026, 12, 26, 13);
    String at(DateTime moment) => formatAgo(context, moment, now: now);
    expect(at(now.add(const Duration(minutes: 5))), 'teraz');
    expect(at(DateTime(2026, 12, 26, 12, 59)), 'minutę temu');
    expect(at(DateTime(2026, 12, 26, 12, 57)), '3 minuty temu');
    expect(at(DateTime(2026, 12, 26, 12, 48)), '12 minut temu');
    expect(at(DateTime(2026, 12, 26, 12, 0, 20)), 'godzinę temu');
    expect(at(DateTime(2026, 12, 25, 15)), '22 godziny temu');
    expect(at(DateTime(2026, 12, 25, 12)), 'wczoraj');
    expect(
      formatAgo(
        context,
        DateTime(2026, 12, 26, 0, 5),
        now: DateTime(2026, 12, 26, 23, 50),
      ),
      '23 godziny temu',
    );
    expect(at(DateTime(2026, 12, 24, 23)), '2 dni temu');
    expect(at(DateTime(2026, 12, 19, 13)), 'tydzień temu');
    expect(at(DateTime(2026, 12, 5, 13)), '3 tygodnie temu');
    expect(at(DateTime(2026, 11, 20)), contains('2026'));
  });

  testWidgets('initials of a name', (tester) async {
    expect(UserAvatar.initials('Anna Maria Malinowska'), 'AM');
    expect(UserAvatar.initials(' krystyna '), 'K');
    expect(UserAvatar.initials(''), '');
  });

  testWidgets('lists places, searches and filters them', (tester) async {
    final server = await _open(tester, const ForumPage());
    expect(find.text('1 miejsce'), findsOneWidget);
    expect(find.text('Kapliczka'), findsOneWidget);
    expect(find.text('2 wątki'), findsOneWidget);
    expect(tester.getTopRight(find.text('12 minut temu')).dx, 393 - 20 - 14);

    await tester.enterText(find.byType(TextField), 'x');
    await tester.enterText(find.byType(TextField), 'xy');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Brak wyników'), findsOneWidget);
    // One question for the whole word.
    expect(
      server.asked.where((uri) => uri.queryParameters.containsKey('search')),
      hasLength(1),
    );
    await tester.enterText(find.byType(TextField), '');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
    expect(find.text('48'), findsOneWidget);
    await tester.tap(find.text('periods 1').last);
    await tester.pumpAndSettle();
    expect(server.asked.last.queryParameters['periodId'], '1');
    // The label above the list takes the filter off.
    await tester.tap(find.byTooltip('Wyczyść'));
    await tester.pumpAndSettle();
    expect(server.asked.last.queryParameters.containsKey('periodId'), isFalse);
  });

  testWidgets('a place with an edit waiting for a moderator stays listed', (
    tester,
  ) async {
    await _open(
      tester,
      const ForumPage(),
      server: FakeServer()..placeHidden = true,
    );
    expect(find.text('2 wątki'), findsOneWidget);
    await tester.tap(find.text('Miejsce czeka na zatwierdzenie'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Szczegóły tego miejsca są niedostępne'),
      findsOneWidget,
    );
  });

  testWidgets('leads from the list to a place and back to the map', (
    tester,
  ) async {
    await _open(tester, const ForumPage());
    await tester.tap(find.text('Kapliczka'));
    await tester.pumpAndSettle();
    expect(find.text('Kamienna płyta'), findsOneWidget);
    expect(find.text('Nowe'), findsOneWidget);
    expect(find.text('odpowiedź godzinę temu'), findsOneWidget);
    expect(find.text('brak odpowiedzi'), findsOneWidget);
    await tester.tap(find.text('Pokaż na mapie'));
    await tester.pumpAndSettle();
    expect(_popped, [7]);
  });

  testWidgets('a place without threads invites to start one', (tester) async {
    final server = FakeServer();
    server.threads.clear();
    await _open(
      tester,
      const ForumPlacePage(7),
      session: _marta,
      server: server,
    );
    expect(find.textContaining('Nikt jeszcze nie pisał'), findsOneWidget);

    await tester.tap(find.text('Nowy wątek'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Opublikuj'));
    await tester.pumpAndSettle();
    expect(find.text('Pole jest wymagane'), findsNWidgets(2));
    await tester.enterText(find.byType(TextFormField).first, ' Pytanie ');
    await tester.enterText(find.byType(TextFormField).last, 'Kto pamięta?');
    await tester.tap(find.text('Opublikuj'));
    await tester.pumpAndSettle();
    expect(server.threads.single['title'], 'Pytanie');
    expect(server.threads.single['placeId'], 7);
    expect(find.text('Pytanie'), findsOneWidget);
    expect(find.text('1 wątek'), findsOneWidget);
    await _endToasts(tester);
  });

  testWidgets('a failed save keeps the text', (tester) async {
    final server = FakeServer()..failWith = 500;
    await _open(
      tester,
      const ForumPlacePage(7),
      session: _marta,
      server: server,
    );
    await tester.tap(find.text('Nowy wątek'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Pytanie');
    await tester.enterText(find.byType(TextFormField).last, 'Kto pamięta?');
    await tester.tap(find.text('Opublikuj'));
    await tester.pumpAndSettle();
    expect(find.text('Kto pamięta?'), findsOneWidget);
    await _endToasts(tester);
  });

  testWidgets('guests read, and are asked to sign in to write', (tester) async {
    final server = await _open(tester, _threadPage);
    expect(find.text('To płyta z cmentarza.'), findsOneWidget);
    expect(find.text('Moderator'), findsOneWidget);
    expect(find.byType(EntryMenu), findsNothing);
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text('Lubię · 4'));
    await tester.pumpAndSettle();
    expect(find.byType(SignInOrSingUpPage), findsOneWidget);
    expect(server.threads.first['likedByMe'], isFalse);
  });

  testWidgets('signing in leads back to the thread', (tester) async {
    await _open(tester, _threadPage);
    await tester.tap(find.text('Zaloguj się, aby odpowiedzieć'));
    await tester.pumpAndSettle();
    final signIn = tester.element(find.byType(SignInOrSingUpPage));
    (signIn.read<SessionStore>() as StubSessionStore).session = _marta;
    continueSignedIn(signIn);
    await tester.pumpAndSettle();
    expect(find.byType(ThreadPage), findsOneWidget);
    expect(find.text('Napisz odpowiedź…'), findsOneWidget);
    // Their own reply can be changed now.
    expect(find.byType(EntryMenu), findsOneWidget);
  });

  testWidgets('likes at once, and takes it back when refused', (tester) async {
    final server = await _open(tester, _threadPage, session: _marta);
    await tester.tap(find.text('Lubię · 4'));
    await tester.pumpAndSettle();
    expect(find.text('Lubię · 5'), findsOneWidget);
    expect(server.threads.first['likedByMe'], isTrue);

    server
      ..failWith = 500
      ..delay = const Duration(milliseconds: 10);
    await tester.tap(find.text('3'));
    await tester.pump();
    expect(find.text('4'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    await _endToasts(tester);
  });

  testWidgets('answers a person and shows the reply', (tester) async {
    final server = await _open(tester, _threadPage, session: _marta);
    expect(find.text('2 odpowiedzi'), findsOneWidget);
    // As wide as the card, so that the order stands at its right edge.
    expect(tester.getSize(find.byType(SortHeader<ReplySort>)).width, 393 - 40);
    await tester.tap(find.text('Odpowiedz').first);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '@Piotr Zieliński ');
    await tester.enterText(find.byType(TextField), '@Piotr Zieliński Dzięki');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(server.replies.last['content'], '@Piotr Zieliński Dzięki');
    expect(find.text('@Piotr Zieliński Dzięki'), findsOneWidget);
    expect(find.text('3 odpowiedzi'), findsOneWidget);
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('a reply after unread pages shows the newest first', (
    tester,
  ) async {
    final server = FakeServer();
    server.replies.addAll([
      for (var i = 0; i < 60; i++)
        {...server.replies.first, 'id': 200 + i, 'content': 'Odpowiedź $i'},
    ]);
    await _open(tester, _threadPage, session: _marta, server: server);
    // Only the first page, until the user scrolls.
    int pages() =>
        server.asked.where((uri) => uri.path.endsWith('/comments')).length;
    expect(pages(), 1);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2300));
    await tester.pumpAndSettle();
    expect(pages(), 2);
    await tester.enterText(find.byType(TextField), 'Ostatnia');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.text('Najnowsze'), findsOneWidget);
    expect(find.text('Ostatnia'), findsOneWidget);
  });

  testWidgets('edits a reply and gives the draft back', (tester) async {
    final server = await _open(tester, _threadPage, session: _marta);
    await tester.enterText(find.byType(TextField), 'Szkic');
    await tester.tap(find.byType(EntryMenu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edytuj'));
    await tester.pumpAndSettle();
    expect(find.text('Edycja odpowiedzi'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Byłam w sobotę.');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();
    expect(server.replies.last['content'], 'Byłam w sobotę.');
    expect(find.text('Byłam w sobotę.'), findsOneWidget);
    expect(find.text('Edycja odpowiedzi'), findsNothing);
    expect(find.text('Szkic'), findsOneWidget);
  });

  testWidgets('deletes a reply after asking', (tester) async {
    final server = await _open(tester, _threadPage, session: _marta);
    await tester.tap(find.byType(EntryMenu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usuń'));
    await tester.pumpAndSettle();
    expect(server.replies, hasLength(2));
    await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
    await tester.pumpAndSettle();
    expect(server.replies, hasLength(1));
    expect(find.text('Byłam tam w niedzielę.'), findsNothing);
    expect(find.text('1 odpowiedź'), findsOneWidget);
    await _endToasts(tester);
  });

  testWidgets('edits and deletes an own thread', (tester) async {
    final server = await _open(
      tester,
      const ForumPlacePage(7),
      session: _marta,
    );
    await tester.tap(find.text('Mój wątek'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(EntryMenu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edytuj'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Nowy tytuł');
    await tester.tap(find.text('Zapisz'));
    await tester.pumpAndSettle();
    expect(find.text('Nowy tytuł'), findsOneWidget);

    await tester.tap(find.byType(EntryMenu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usuń'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
    await tester.pumpAndSettle();
    expect(server.threads, hasLength(1));
    // Back at the place, without the thread.
    expect(find.text('Kamienna płyta'), findsOneWidget);
    expect(find.text('Nowy tytuł'), findsNothing);
    await _endToasts(tester);
  });

  testWidgets('an ended sign-in keeps the reply and asks to sign in', (
    tester,
  ) async {
    final server = await _open(tester, _threadPage, session: _marta);
    server.failWith = 401;
    await tester.enterText(find.byType(TextField), 'Odpowiedź');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.text('Zaloguj się, aby odpowiedzieć'), findsOneWidget);
    expect(server.replies, hasLength(2));
    await _endToasts(tester);
  });

  bool isLike(http.Request request) => request.url.path.endsWith('/likes');
  bool isSent(http.Request request) => request.method == 'POST';
  String field(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;
  Future<void> back(WidgetTester tester) async {
    Navigator.pop(tester.element(find.byType(ThreadPage)));
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send));
  }

  testWidgets('the id of the user comes from the server', (tester) async {
    // What signing in stores.
    const fresh = Session(
      user: User(id: 0, username: 'Marta', email: 'm@example.com'),
    );
    await _open(tester, _threadPage, session: fresh);
    expect(find.byType(EntryMenu), findsOneWidget);
    final store = tester.element(find.byType(ThreadPage)).read<SessionStore>();
    expect((store as StubSessionStore).session!.user.id, 3);
  });

  testWidgets('a reply on its way is not mixed with another', (tester) async {
    final server = await _open(tester, _threadPage, session: _marta);
    server.holds = isSent;
    await send(tester, 'Hej');
    await tester.pump();
    await tester.tap(find.text('Odpowiedz').first);
    await tester.tap(find.byType(EntryMenu));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Edytuj'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(field(tester), 'Hej');
    server.release();
    await tester.pumpAndSettle();
    expect(find.text('Edycja odpowiedzi'), findsNothing);
    expect(field(tester), isEmpty);
    expect(server.replies.last['content'], 'Hej');
  });

  testWidgets('a refused like takes back only the like', (tester) async {
    final server = await _open(tester, _threadPage, session: _marta);
    server.holds = isLike;
    await tester.tap(find.text('Lubię · 4'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(EntryMenu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Usuń'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Usuń'));
    await tester.pumpAndSettle();
    expect(find.text('1 odpowiedź'), findsOneWidget);
    // The first tap has no answer yet.
    await tester.tap(find.text('Lubię · 5'));
    await tester.pumpAndSettle();
    expect(server.requests.where(isLike), hasLength(1));

    server
      ..failWith = 500
      ..release();
    await tester.pumpAndSettle();
    expect(find.text('Lubię · 4'), findsOneWidget);
    expect(find.text('1 odpowiedź'), findsOneWidget);
    await _endToasts(tester);
  });

  testWidgets('a failed search does not show the old places', (tester) async {
    final server = await _open(tester, const ForumPage());
    server.broken = '/forum/places';
    await tester.enterText(find.byType(TextField), 'zamek');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Kapliczka'), findsNothing);
    expect(find.text('1 miejsce'), findsNothing);
    expect(find.byType(LoadError), findsOneWidget);
  });

  testWidgets('signing in on a thread loads the likes of the list', (
    tester,
  ) async {
    final server = await _open(tester, const ForumPlacePage(7));
    await tester.tap(find.text('Kamienna płyta'));
    await tester.pumpAndSettle();
    final thread = tester.element(find.byType(ThreadPage));
    await tester.tap(find.text('Zaloguj się, aby odpowiedzieć'));
    await tester.pumpAndSettle();
    (thread.read<SessionStore>() as StubSessionStore).session = _marta;
    continueSignedIn(tester.element(find.byType(SignInOrSingUpPage)));
    await tester.pumpAndSettle();
    int lists() =>
        server.asked.where((uri) => uri.path.endsWith('/posts')).length;
    expect(lists(), 1);
    await back(tester);
    expect(lists(), 2);
  });

  testWidgets('a like confirmed after going back reaches the list', (
    tester,
  ) async {
    final server = await _open(
      tester,
      const ForumPlacePage(7),
      session: _marta,
    );
    await tester.tap(find.text('Kamienna płyta'));
    await tester.pumpAndSettle();
    server.holds = isLike;
    await tester.tap(find.text('Lubię · 4'));
    await tester.pump();
    await back(tester);
    expect(find.text('4'), findsOneWidget);
    server.release();
    await tester.pumpAndSettle();
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('a sent reply shows when others were deleted', (tester) async {
    final server = await _open(tester, _threadPage, session: _marta);
    server.replies.removeAt(0);
    await send(tester, 'Nowa');
    await tester.pumpAndSettle();
    expect(find.text('Nowa'), findsOneWidget);
    expect(find.text('To płyta z cmentarza.'), findsNothing);
  });

  testWidgets('a reply sent during a refresh shows', (tester) async {
    final server = await _open(tester, _threadPage, session: _marta);
    server.holds = (request) =>
        request.url.path.endsWith('/comments') && request.method == 'GET';
    tester
        .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
        .show()
        .ignore();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    server.holds = null;
    await send(tester, 'Nowa');
    await tester.pump(const Duration(seconds: 1));
    server.release();
    await tester.pumpAndSettle();
    expect(find.text('Nowa'), findsOneWidget);
  });

  testWidgets('refreshing a deleted thread says that it is gone', (
    tester,
  ) async {
    final server = await _open(tester, _threadPage, session: _marta);
    server.threads.removeAt(0);
    tester
        .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
        .show()
        .ignore();
    await tester.pumpAndSettle();
    expect(find.text('Ten wątek nie jest już dostępny.'), findsOneWidget);
    expect(find.text('Kamienna płyta'), findsNothing);
  });

  testWidgets('a failed refresh keeps the page and tells about it', (
    tester,
  ) async {
    for (final (page, path) in [
      (_threadPage, '/posts/1'),
      (const ForumPlacePage(7), '/places/7'),
    ]) {
      final server = await _open(tester, page, session: _marta);
      _toasts.clear();
      server.broken = path;
      tester
          .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
          .show()
          .ignore();
      await tester.pumpAndSettle();
      expect(find.text('Kamienna płyta'), findsOneWidget);
      expect(_toasts, hasLength(1));
      await _endToasts(tester);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a mention that does not fit is left out', (tester) async {
    await _open(tester, _threadPage, session: _marta);
    final draft = 'a' * 1995;
    await tester.enterText(find.byType(TextField), draft);
    await tester.tap(find.text('Odpowiedz').first);
    await tester.pumpAndSettle();
    expect(field(tester), draft);
  });

  testWidgets('counts emoji as the server does', (tester) async {
    await _open(tester, _threadPage, session: _marta);
    await tester.enterText(find.byType(TextField), '😀' * 1001);
    await tester.pumpAndSettle();
    expect(field(tester).length, 2000);
    expect(find.text('2000 / 2000'), findsOneWidget);
  });

  testWidgets('fits a small screen with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final page in const [ForumPage(), ForumPlacePage(7), _threadPage]) {
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      await tester.pumpWidget(_app(FakeServer(), page, session: _marta));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
    addTearDown(tester.view.reset);
  });
}
