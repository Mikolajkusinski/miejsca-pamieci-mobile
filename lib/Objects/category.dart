/// One entry of a dictionary managed in the admin panel: a type, a sortof or
/// a period. All three have the same shape.
class Category {
  final int id;

  /// Polish name, always present.
  final String name;
  final String? nameEn;
  final String? nameDe;
  final String? nameRu;
  final int order;

  const Category({
    required this.id,
    required this.name,
    required this.order,
    this.nameEn,
    this.nameDe,
    this.nameRu,
  });

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: (json['id'] as num).toInt(),
    name: json['name'] as String,
    nameEn: json['nameEn'] as String?,
    nameDe: json['nameDe'] as String?,
    nameRu: json['nameRu'] as String?,
    order: (json['order'] as num).toInt(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'nameEn': nameEn,
    'nameDe': nameDe,
    'nameRu': nameRu,
    'order': order,
  };

  /// The name in [languageCode], or the Polish one when it isn't translated.
  String label(String languageCode) {
    final translated = switch (languageCode) {
      'en' => nameEn,
      'de' => nameDe,
      'ru' => nameRu,
      _ => null,
    };
    return translated == null || translated.isEmpty ? name : translated;
  }
}
