import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/map/map_filters.dart';
import 'package:memo_places_mobile/map/map_selection.dart';
import 'package:memo_places_mobile/shared/glass.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Places and trails whose name contains the query.
class SearchResults extends StatelessWidget {
  final String query;
  final List<MapSelection> results;
  final Catalogs catalogs;
  final ValueChanged<MapSelection> onSelected;

  const SearchResults({
    super.key,
    required this.query,
    required this.results,
    required this.catalogs,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    if (results.isEmpty) {
      return Glass(
        alpha: 0.95,
        borderRadius: Glass.panel,
        padding: const EdgeInsets.all(20),
        child: Text(LocaleKeys.no_results.tr(), style: textTheme.bodyLarge),
      );
    }
    return Glass(
      alpha: 0.95,
      borderRadius: Glass.panel,
      child: ListView.builder(
        shrinkWrap: true,
        padding: const EdgeInsets.all(6),
        itemCount: results.length,
        itemBuilder: (context, index) {
          final item = results[index];
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelected(item),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 60),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(
                      item is SelectedPlace
                          ? Icons.place_outlined
                          : Icons.route,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            _highlighted(item.title),
                            style: textTheme.bodyLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            _subtitle(context, item),
                            style: textTheme.bodySmall!.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  TextSpan _highlighted(String name) {
    final needle = query.trim().toLowerCase();
    final start = name.toLowerCase().indexOf(needle);
    // Lower-casing can change the length in some scripts.
    if (start < 0 || start + needle.length > name.length) {
      return TextSpan(text: name);
    }
    final end = start + needle.length;
    return TextSpan(
      children: [
        TextSpan(text: name.substring(0, start)),
        TextSpan(
          text: name.substring(start, end),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        TextSpan(text: name.substring(end)),
      ],
    );
  }

  String _subtitle(BuildContext context, MapSelection item) {
    final language = Localizations.localeOf(context).languageCode;
    String? label(List<Category> categories, int id) {
      for (final category in categories) {
        if (category.id == id) return category.label(language);
      }
      return null;
    }

    return switch (item) {
      SelectedPlace(:final place) => [
        label(catalogs.sortofs, place.sortof),
        label(catalogs.periods, place.period),
      ],
      SelectedTrail(:final trail) => [
        LocaleKeys.trail.tr(),
        label(catalogs.periods, trail.period),
      ],
    }.nonNulls.join(' · ');
  }
}
