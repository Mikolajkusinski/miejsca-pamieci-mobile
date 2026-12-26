import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/forum.dart';
import 'package:memo_places_mobile/map/map_filters.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// One category of the forum: a period or a type, or neither.
@immutable
class ForumFilter {
  final int? period;
  final int? type;

  const ForumFilter() : period = null, type = null;
  const ForumFilter.period(int this.period) : type = null;
  const ForumFilter.type(int this.type) : period = null;

  bool get isEmpty => period == null && type == null;

  Category? category(Catalogs? catalogs) => [
    ...?catalogs?.periods.where((category) => category.id == period),
    ...?catalogs?.types.where((category) => category.id == type),
  ].firstOrNull;

  @override
  bool operator ==(Object other) =>
      other is ForumFilter && other.period == period && other.type == type;

  @override
  int get hashCode => Object.hash(period, type);
}

/// Categories with the number of places in each. Pops with the chosen one.
class CategorySheet extends StatelessWidget {
  final Catalogs catalogs;
  final ForumFilter selected;
  final Future<ForumCounts> counts;

  const CategorySheet({
    super.key,
    required this.catalogs,
    required this.selected,
    required this.counts,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    child: FutureBuilder<ForumCounts>(
      future: counts,
      // Without the numbers, also when they fail to load, the list still works.
      builder: (context, snapshot) => _list(context, snapshot.data),
    ),
  );

  Widget _list(BuildContext context, ForumCounts? counts) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final terra = TerraColors.of(context);
    final language = Localizations.localeOf(context).languageCode;

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      child: Text(
        text,
        style: textTheme.labelMedium!.copyWith(color: scheme.onSurfaceVariant),
      ),
    );

    Widget row(String label, int? count, ForumFilter filter) {
      final on = filter == selected;
      final color = on ? terra.onPrimaryTint : null;
      return Semantics(
        selected: on,
        child: Material(
          color: on ? TerraColors.primaryTint(scheme) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => Navigator.pop(context, filter),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: textTheme.bodyLarge!.copyWith(
                          color: color,
                          fontWeight: on ? FontWeight.w600 : null,
                        ),
                      ),
                    ),
                    if (count != null)
                      Text(
                        '$count',
                        style: textTheme.labelMedium!.copyWith(
                          color: color ?? scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  LocaleKeys.forum_categories.tr(),
                  style: textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: LocaleKeys.close.tr(),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            children: [
              row(
                LocaleKeys.forum_all_places.tr(),
                counts?.total,
                const ForumFilter(),
              ),
              heading(LocaleKeys.filter_period.tr()),
              for (final period in catalogs.periods)
                row(
                  period.label(language),
                  counts == null ? null : counts.periods[period.id] ?? 0,
                  ForumFilter.period(period.id),
                ),
              heading(LocaleKeys.filter_type.tr()),
              for (final type in catalogs.types)
                row(
                  type.label(language),
                  counts == null ? null : counts.types[type.id] ?? 0,
                  ForumFilter.type(type.id),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
