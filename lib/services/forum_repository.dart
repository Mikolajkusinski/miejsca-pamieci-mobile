import 'package:flutter/foundation.dart';
import 'package:memo_places_mobile/Objects/forum.dart';
import 'package:memo_places_mobile/services/api_client.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/shared/paged_list.dart';

enum PlaceSort { active, threads, name }

enum ThreadSort {
  active('lastActivityAt desc'),
  newest('createdAt desc'),
  popular('likeCount desc');

  final String order;
  const ThreadSort(this.order);
}

enum ReplySort {
  oldest('createdAt asc'),
  newest('createdAt desc'),
  popular('likeCount desc');

  final String order;
  const ReplySort(this.order);
}

class ForumRepository {
  static const pageSize = 20;
  static const maxTitle = 255;
  static const maxContent = 10000;
  static const maxReply = 2000;

  final ApiClient _api;

  final ValueNotifier<int> _changes = ValueNotifier(0);

  ForumRepository(this._api);

  /// Grows with every change made here, so a list can tell that it is out of
  /// date.
  ValueListenable<int> get changes => _changes;

  /// [asOf] comes from the first page: later pages then keep its order while
  /// people post.
  Future<Batch<ForumPlace>> places({
    PlaceSort sort = PlaceSort.active,
    int? type,
    int? period,
    String search = '',
    int skip = 0,
    String? asOf,
  }) async {
    final json =
        await _api.get(
              _path('/api/v1/forum/places', {
                'sort': sort.name,
                if (type != null) 'typeId': '$type',
                if (period != null) 'periodId': '$period',
                if (search.isNotEmpty) 'search': search,
                'skip': '$skip',
                'top': '$pageSize',
                'asOf': ?asOf,
              }),
            )
            as Map<String, dynamic>;
    return Batch(
      _list(json['items'], ForumPlace.fromJson),
      total: (json['total'] as num).toInt(),
      asOf: json['asOf'] as String,
    );
  }

  Future<ForumCounts> counts() async => ForumCounts.fromJson(
    await _api.get('/api/v1/forum/categories') as Map<String, dynamic>,
  );

  Future<Batch<ForumThread>> threads(
    int placeId, {
    ThreadSort sort = ThreadSort.active,
    int skip = 0,
  }) async => Batch(
    _list(
      await _api.get(
        _path('/api/v1/posts', {
          r'$filter': 'placeId eq $placeId',
          r'$orderby': sort.order,
          r'$top': '$pageSize',
          r'$skip': '$skip',
        }),
      ),
      ForumThread.fromJson,
    ),
  );

  Future<ForumThread> thread(int id) async => ForumThread.fromJson(
    await _api.get('/api/v1/posts/$id') as Map<String, dynamic>,
  );

  Future<Batch<ForumReply>> replies(
    int threadId, {
    ReplySort sort = ReplySort.oldest,
    int skip = 0,
  }) async => Batch(
    _list(
      await _api.get(
        _path('/api/v1/posts/$threadId/comments', {
          r'$orderby': sort.order,
          r'$top': '$pageSize',
          r'$skip': '$skip',
        }),
      ),
      ForumReply.fromJson,
    ),
  );

  Future<void> addThread(int placeId, String title, String content) => _change(
    () => _api.post(
      '/api/v1/posts/',
      body: {'placeId': placeId, 'title': title, 'content': content},
    ),
  );

  Future<void> updateThread(int id, String title, String content) => _change(
    () => _api.put(
      '/api/v1/posts/$id',
      body: {'title': title, 'content': content},
    ),
  );

  Future<void> deleteThread(int id) =>
      _change(() => _api.delete('/api/v1/posts/$id'));

  Future<void> addReply(int threadId, String content) => _change(
    () => _api.post(
      '/api/v1/posts/$threadId/comments',
      body: {'content': content},
    ),
  );

  Future<void> updateReply(int id, String content) => _change(
    () => _api.put('/api/v1/comments/$id', body: {'content': content}),
  );

  Future<void> deleteReply(int id) =>
      _change(() => _api.delete('/api/v1/comments/$id'));

  Future<void> setLiked(ForumEntry entry, bool liked) => _change(() async {
    final path = switch (entry) {
      ForumThread(:final id) => '/api/v1/posts/$id/likes',
      ForumReply(:final id) => '/api/v1/comments/$id/likes',
    };
    try {
      await (liked ? _api.post(path) : _api.delete(path));
    } on ApiException catch (error) {
      // Already liked, or already not: that is what the user wanted.
      if (error.statusCode != (liked ? 409 : 404)) rethrow;
    }
  });

  Future<void> _change(Future<void> Function() send) async {
    await send();
    _changes.value++;
  }

  static String _path(String path, Map<String, String> query) =>
      '$path?${query.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&')}';

  static List<T> _list<T>(
    Object? json,
    T Function(Map<String, dynamic> json) read,
  ) => [for (final item in json as List) read(item as Map<String, dynamic>)];
}
