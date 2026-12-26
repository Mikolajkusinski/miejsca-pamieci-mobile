import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:memo_places_mobile/shared/paged_list.dart';

PagedList<int> _list(
  Future<Batch<int>> Function(int skip, String? asOf) fetch,
) => PagedList(pageSize: 2, idOf: (item) => item, fetch: fetch);

/// Pages of [source] as it is at the time of asking.
PagedList<int> _over(List<int> source, [List<int>? asked]) =>
    _list((skip, _) async {
      asked?.add(skip);
      return Batch(source.skip(skip).take(2).toList());
    });

void main() {
  test('loads page after page until a short one', () async {
    final list = _over([1, 2, 3]);
    await list.reload();
    expect(list.items, [1, 2]);
    expect(list.hasMore, isTrue);
    await list.loadMore();
    expect(list.items, [1, 2, 3]);
    expect(list.hasMore, isFalse);
  });

  test('shows an item once when the pages have moved', () async {
    final source = [1, 2, 3, 4];
    final list = _over(source);
    await list.reload();
    source.insert(0, 0);
    await list.loadMore();
    expect(list.items, [1, 2, 3]);
  });

  test('asks from the right place after a removal', () async {
    final source = [1, 2, 3, 4];
    final list = _over(source);
    await list.reload();
    source.remove(2);
    list.remove(2);
    await list.loadMore();
    expect(list.items, [1, 3, 4]);
  });

  test('keeps its length when asked to', () async {
    final asked = <int>[];
    final list = _over([1, 2, 3, 4, 5, 6], asked);
    await list.reload();
    await list.loadMore();
    asked.clear();
    await list.reload(keepLength: true);
    expect(list.items, [1, 2, 3, 4]);
    expect(asked, [0, 2]);
  });

  test('a late answer to an earlier question is dropped', () async {
    final answers = [Completer<Batch<int>>(), Completer<Batch<int>>()];
    var question = 0;
    final list = _list((_, _) => answers[question++].future);
    final first = list.reload();
    final second = list.reload();
    answers[1].complete(const Batch([2]));
    await second;
    answers[0].complete(const Batch([1]));
    await first;
    expect(list.items, [2]);
    expect(list.loading, isFalse);
  });

  test('repeats what failed', () async {
    var fail = true;
    final list = _list((skip, _) async {
      if (fail) throw Exception('no network');
      return Batch(skip == 0 ? [1, 2] : [3]);
    });
    await list.reload();
    expect(list.error, isNotNull);
    fail = false;
    await list.retry();
    expect(list.items, [1, 2]);
    fail = true;
    await list.loadMore();
    expect(list.error, isNotNull);
    expect(list.items, [1, 2]);
    fail = false;
    await list.retry();
    expect(list.items, [1, 2, 3]);
    expect(list.error, isNull);
  });

  test('later pages use the time of the first', () async {
    final times = <String?>[];
    final list = _list((skip, asOf) async {
      times.add(asOf);
      return Batch([skip, skip + 1], asOf: 'time$skip');
    });
    await list.reload();
    await list.loadMore();
    await list.loadMore();
    expect(times, [null, 'time0', 'time0']);
  });

  test('a failed reload keeps the items unless the question changed', () async {
    var fails = false;
    final list = _list((_, _) async {
      if (fails) throw const FormatException();
      return const Batch([1], total: 1);
    });
    await list.reload();
    fails = true;
    await list.reload();
    expect(list.items, [1]);
    await list.reload(changed: true);
    expect(list.items, isEmpty);
    expect(list.total, isNull);
    fails = false;
    await list.retry();
    expect(list.items, [1]);
  });
}
