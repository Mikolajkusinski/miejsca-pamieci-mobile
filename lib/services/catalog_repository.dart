import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/services/api_client.dart';

/// Types / sortofs / periods from the Categories endpoints, cached in memory
/// for the app session (they change only via the admin panel).
class CatalogRepository {
  final ApiClient _api;

  List<Category>? _types;
  List<Category>? _sortofs;
  List<Category>? _periods;

  CatalogRepository(this._api);

  Future<List<Category>> getTypes() async =>
      _types ??= await _fetch('/api/v1/types');

  Future<List<Category>> getSortofs() async =>
      _sortofs ??= await _fetch('/api/v1/sortofs');

  Future<List<Category>> getPeriods() async =>
      _periods ??= await _fetch('/api/v1/periods');

  Future<Map<int, Category>> typesById() async => _byId(await getTypes());

  Future<Map<int, Category>> sortofsById() async => _byId(await getSortofs());

  Future<Map<int, Category>> periodsById() async => _byId(await getPeriods());

  Future<List<Category>> _fetch(String path) async => [
        for (final json in await _api.get(path) as List)
          Category.fromJson(json as Map<String, dynamic>)
      ]..sort((a, b) => a.order.compareTo(b.order));

  static Map<int, Category> _byId(List<Category> items) =>
      {for (final item in items) item.id: item};
}
