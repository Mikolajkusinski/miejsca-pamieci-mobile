import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// One page from the server.
class Batch<T> {
  final List<T> items;
  final int? total;

  /// The moment the first page was counted at, when the server gives one.
  final String? asOf;

  const Batch(this.items, {this.total, this.asOf});
}

/// A list loaded page by page.
class PagedList<T> extends ChangeNotifier {
  final int pageSize;
  final Object Function(T item) idOf;
  final Future<Batch<T>> Function(int skip, String? asOf) fetch;

  List<T> _items = [];
  int _skip = 0;
  String? _asOf;
  int? _total;
  bool _loading = false;
  bool _reloading = false;
  bool _loaded = false;
  bool _hasMore = false;
  Object? _error;
  int _version = 0;
  bool _disposed = false;
  bool _reloadFailed = false;

  /// The items answer an earlier question than the current one.
  bool _outdated = false;

  PagedList({required this.pageSize, required this.idOf, required this.fetch});

  List<T> get items => _items;
  int? get total => _total;
  bool get loading => _loading;

  /// The items shown are about to be replaced.
  bool get reloading => _reloading;

  /// At least one page has arrived.
  bool get loaded => _loaded;
  bool get hasMore => _hasMore;
  Object? get error => _error;

  /// Starts over. With [keepLength] it loads as many items as there were, so
  /// the user stays at the same place of the list. [changed] says that the
  /// order or the filter is another one: when that fails, the old items go,
  /// because they would pass for the answer.
  Future<void> reload({bool keepLength = false, bool changed = false}) async {
    final version = ++_version;
    if (changed) _outdated = true;
    final wanted = keepLength ? _items.length : 0;
    _loading = _reloading = true;
    _error = null;
    _notify();
    try {
      final items = <T>[];
      var skip = 0;
      var hasMore = true;
      Batch<T>? first;
      while (first == null || (hasMore && items.length < wanted)) {
        final batch = await fetch(skip, first?.asOf);
        if (version != _version) return;
        first ??= batch;
        skip += batch.items.length;
        hasMore = batch.items.length >= pageSize;
        _append(items, batch.items);
      }
      _items = items;
      _skip = skip;
      _hasMore = hasMore;
      _asOf = first.asOf;
      _total = first.total;
      _loaded = true;
      _reloadFailed = false;
      _outdated = false;
    } on Exception catch (error) {
      if (version != _version) return;
      _error = error;
      _reloadFailed = true;
      if (_outdated) {
        _items = [];
        _skip = 0;
        _total = null;
        _hasMore = false;
      }
    }
    _loading = _reloading = false;
    _notify();
  }

  /// [force] asks for items added after the last page.
  Future<void> loadMore({bool force = false}) async {
    if (_loading || !(_hasMore || force)) return;
    final version = _version;
    _loading = true;
    _error = null;
    _notify();
    try {
      final batch = await fetch(_skip, _asOf);
      if (version != _version) return;
      _skip += batch.items.length;
      _hasMore = batch.items.length >= pageSize;
      _items = _append([..._items], batch.items);
    } on Exception catch (error) {
      if (version != _version) return;
      _error = error;
      _hasMore = true;
    }
    _loading = false;
    _notify();
  }

  /// Repeats what ended with [error].
  Future<void> retry() => _reloadFailed ? reload() : loadMore(force: true);

  /// Something added or removed between two pages moves the rest, and an item
  /// can come twice. It stays where it came first.
  List<T> _append(List<T> items, List<T> more) {
    final known = {for (final item in items) idOf(item)};
    for (final item in more) {
      if (known.add(idOf(item))) items.add(item);
    }
    return items;
  }

  void replace(T item) {
    _items = [
      for (final other in _items) idOf(other) == idOf(item) ? item : other,
    ];
    _notify();
  }

  void remove(T item) {
    _items = [
      for (final other in _items)
        if (idOf(other) != idOf(item)) other,
    ];
    _skip--;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _version++;
    super.dispose();
  }
}

/// The end of a [PagedList]: asks for the next page when it comes near the
/// screen, and offers another try when that failed.
class SliverPagedFooter extends StatelessWidget {
  final PagedList<Object?> list;

  const SliverPagedFooter(this.list, {super.key});

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    // A box in a sliver is built however far it is, and would load page after
    // page right away.
    builder: (context, constraints) => SliverToBoxAdapter(
      child: constraints.remainingCacheExtent > 0
          ? _content()
          : const SizedBox(height: 68),
    ),
  );

  Widget _content() {
    final error = list.error;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          children: [
            Text(
              error is ApiException
                  ? error.message
                  : LocaleKeys.alert_error.tr(),
              textAlign: TextAlign.center,
            ),
            TextButton(
              onPressed: list.retry,
              child: Text(LocaleKeys.refresh.tr()),
            ),
          ],
        ),
      );
    }
    if (!list.hasMore || list.reloading) return const SizedBox.shrink();
    WidgetsBinding.instance.addPostFrameCallback((_) => list.loadMore());
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}
