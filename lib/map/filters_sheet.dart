import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/map/map_filters.dart';
import 'package:memo_places_mobile/shared/segmented.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

enum _Page { filters, sortof, period }

/// Category filters. Every change shows on the map right away; the button
/// only closes the sheet.
class FiltersSheet extends StatefulWidget {
  final MapFilters initial;
  final Catalogs catalogs;
  final ValueChanged<MapFilters> onChanged;

  /// How many places and trails the filters leave on the map.
  final int Function(MapFilters filters) count;

  const FiltersSheet({
    super.key,
    required this.initial,
    required this.catalogs,
    required this.onChanged,
    required this.count,
  });

  @override
  State<FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends State<FiltersSheet> {
  late MapFilters _filters = widget.initial;
  _Page _page = _Page.filters;

  void _set(MapFilters filters) {
    setState(() {
      _filters = filters;
      _page = _Page.filters;
    });
    widget.onChanged(filters);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _page == _Page.filters,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => _page = _Page.filters);
    },
    child: SafeArea(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.topCenter,
        child: switch (_page) {
          _Page.filters => _form(context),
          _Page.sortof => _list(
            context,
            LocaleKeys.filter_sortof.tr(),
            widget.catalogs.sortofs,
            _filters.sortof,
            (id) => MapFilters(
              type: _filters.type,
              sortof: id,
              period: _filters.period,
            ),
          ),
          _Page.period => _list(
            context,
            LocaleKeys.filter_period.tr(),
            widget.catalogs.periods,
            _filters.period,
            (id) => MapFilters(
              type: _filters.type,
              sortof: _filters.sortof,
              period: id,
            ),
          ),
        },
      ),
    ),
  );

  Widget _form(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final language = Localizations.localeOf(context).languageCode;

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: textTheme.labelMedium!.copyWith(color: scheme.onSurfaceVariant),
      ),
    );

    Widget picker(List<Category> categories, int? selected, _Page page) {
      final current = categories.where((c) => c.id == selected).firstOrNull;
      return Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.onSurface.withValues(alpha: 0.25)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _page = page),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      current?.label(language) ?? LocaleKeys.filter_all.tr(),
                      style: textTheme.bodyLarge,
                    ),
                  ),
                  const Icon(Icons.expand_more),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  LocaleKeys.filters.tr(),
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
          const SizedBox(height: 10),
          heading(LocaleKeys.filter_type.tr()),
          Segmented<int?>(
            selected: _filters.type,
            onChanged: (id) => _set(
              MapFilters(
                type: id,
                sortof: _filters.sortof,
                period: _filters.period,
              ),
            ),
            segments: [
              (
                value: null,
                child: Text(LocaleKeys.filter_all.tr()),
                label: LocaleKeys.filter_all.tr(),
              ),
              for (final type in widget.catalogs.types)
                (
                  value: type.id,
                  child: Text(type.label(language)),
                  label: type.label(language),
                ),
            ],
          ),
          const SizedBox(height: 18),
          heading(LocaleKeys.filter_sortof.tr()),
          picker(widget.catalogs.sortofs, _filters.sortof, _Page.sortof),
          const SizedBox(height: 18),
          heading(LocaleKeys.filter_period.tr()),
          picker(widget.catalogs.periods, _filters.period, _Page.period),
          const SizedBox(height: 18),
          Row(
            children: [
              TextButton(
                onPressed: () => _set(const MapFilters()),
                child: Text(LocaleKeys.clear.tr()),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    LocaleKeys.show_on_map.tr(
                      namedArgs: {'count': '${widget.count(_filters)}'},
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _list(
    BuildContext context,
    String title,
    List<Category> categories,
    int? selected,
    MapFilters Function(int? id) withId,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final terra = TerraColors.of(context);
    final language = Localizations.localeOf(context).languageCode;

    Widget row(int? id, String label) {
      final on = id == selected;
      return Semantics(
        selected: on,
        child: Material(
          color: on ? TerraColors.primaryTint(scheme) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _set(withId(id)),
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
                          color: on ? terra.onPrimaryTint : null,
                          fontWeight: on ? FontWeight.w600 : null,
                        ),
                      ),
                    ),
                    if (on) Icon(Icons.check, color: terra.onPrimaryTint),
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
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                tooltip: LocaleKeys.back.tr(),
                onPressed: () => setState(() => _page = _Page.filters),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(child: Text(title, style: textTheme.titleLarge)),
            ],
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            children: [
              row(null, LocaleKeys.filter_all.tr()),
              for (final category in categories)
                row(category.id, category.label(language)),
            ],
          ),
        ),
      ],
    );
  }
}
