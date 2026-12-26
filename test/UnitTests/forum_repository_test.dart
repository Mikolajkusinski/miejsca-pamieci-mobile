import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:memo_places_mobile/Objects/forum.dart';
import 'package:memo_places_mobile/services/api_client.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/auth_service.dart';
import 'package:memo_places_mobile/services/forum_repository.dart';

class StubAuthService implements AuthService {
  @override
  Future<String?> currentIdToken() async => 'token';

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

ForumRepository _repository(MockClientHandler handler) =>
    ForumRepository(ApiClient(StubAuthService(), inner: MockClient(handler)));

ForumRepository _answering(int status) =>
    _repository((_) async => http.Response('', status));

final _thread = ForumThread(
  id: 4,
  title: 'Title',
  content: 'Text',
  createdAt: DateTime(2026),
);

void main() {
  test(
    'asks for places with the filters and the time of the first page',
    () async {
      late Uri asked;
      final forum = _repository((request) async {
        asked = request.url;
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': 7,
                'placeName': 'Fort VII',
                'typeId': 1,
                'sortofId': 2,
                'periodId': 6,
                'lat': 52.4,
                'lng': 16.9,
                'thumbnailUrl': null,
                'threadCount': 3,
                'lastActivityAt': '2026-12-26T10:00:00.123456+00:00',
              },
            ],
            'total': 41,
            'asOf': '2026-12-26T11:00:00.5+00:00',
          }),
          200,
        );
      });

      final page = await forum.places(
        sort: PlaceSort.threads,
        period: 6,
        search: 'fort & co',
        skip: 20,
        asOf: '2026-12-26T11:00:00.5+00:00',
      );

      expect(asked.path, '/api/v1/forum/places');
      expect(asked.queryParameters, {
        'sort': 'threads',
        'periodId': '6',
        'search': 'fort & co',
        'skip': '20',
        'top': '20',
        // A bare "+" would reach the server as a space.
        'asOf': '2026-12-26T11:00:00.5+00:00',
      });
      expect(page.total, 41);
      expect(page.items.single.threads, 3);
      expect(page.items.single.photo, isNull);
      expect(page.items.single.lastActivity!.isUtc, isTrue);
    },
  );

  test('reads threads of a deleted account', () async {
    late Uri asked;
    final forum = _repository((request) async {
      asked = request.url;
      return http.Response.bytes(
        utf8.encode(
          jsonEncode([
            {
              'id': 1,
              'title': 'Old photo',
              'excerpt': 'I found…',
              'createdAt': '2026-12-01T10:00:00+00:00',
              'userId': null,
              'authorName': null,
              'likeCount': 2,
              'commentCount': 0,
              'lastReplyAt': null,
              'likedByMe': true,
            },
          ]),
        ),
        200,
      );
    });
    final thread = (await forum.threads(
      7,
      sort: ThreadSort.popular,
    )).items.single;
    expect(asked.queryParameters[r'$filter'], 'placeId eq 7');
    expect(asked.queryParameters[r'$orderby'], 'likeCount desc');
    expect(thread.content, 'I found…');
    expect(thread.authorName, isNull);
    expect(thread.lastReply, isNull);
    expect(thread.liked, isTrue);
    // A guest has no id either: that doesn't make them the author.
    expect(thread.isBy(null), isFalse);
  });

  test('a like that is already there counts as done', () async {
    await _answering(409).setLiked(_thread, true);
    await _answering(404).setLiked(_thread, false);
    // The thread itself is gone.
    await expectLater(
      _answering(404).setLiked(_thread, true),
      throwsA(isA<ApiException>()),
    );
  });

  test('counts only the changes that succeeded', () async {
    final forum = _answering(204);
    await forum.deleteThread(4);
    await forum.updateReply(9, 'Text');
    expect(forum.changes.value, 2);
    final failing = _answering(403);
    await expectLater(failing.deleteThread(4), throwsA(isA<ApiException>()));
    expect(failing.changes.value, 0);
  });
}
