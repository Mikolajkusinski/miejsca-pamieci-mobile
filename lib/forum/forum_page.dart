import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/forum.dart';
import 'package:memo_places_mobile/forum/category_sheet.dart';
import 'package:memo_places_mobile/forum/forum_member.dart';
import 'package:memo_places_mobile/forum/forum_place_page.dart';
import 'package:memo_places_mobile/forum/forum_widgets.dart';
import 'package:memo_places_mobile/map/map_filters.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/forum_repository.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/paged_list.dart';
import 'package:memo_places_mobile/shared/search_row.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Start of the forum: places to talk about. Pops with the id of a place to
/// show on the map.
class ForumPage extends StatefulWidget {
  const ForumPage({super.key});

  @override
  State<ForumPage> createState() => _ForumPageState();
}

class _ForumPageState extends State<ForumPage> with FollowsForum<ForumPage> {
  late final ForumRepository _forum = context.read<ForumRepository>();
  late final PagedList<ForumPlace> _places = PagedList(
    pageSize: ForumRepository.pageSize,
    idOf: (place) => place.id,
    fetch: (skip, asOf) => _forum.places(
      sort: _sort,
      type: _filter.type,
      period: _filter.period,
      search: _query,
      skip: skip,
      asOf: asOf,
    ),
  );
  final TextEditingController _search = TextEditingController();
  Timer? _typing;

  Catalogs? _catalogs;
  PlaceSort _sort = PlaceSort.active;
  ForumFilter _filter = const ForumFilter();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _search.addListener(_onTyped);
    _places.reload();
    _loadCatalogs().ignore();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    _places.dispose();
    super.dispose();
  }

  /// One request per pause in typing, not one per letter.
  void _onTyped() {
    _typing?.cancel();
    if (_search.text.trim() == _query) return;
    _typing = Timer(const Duration(milliseconds: 300), () {
      _query = _search.text.trim();
      _places.reload(changed: true);
    });
  }

  Future<Catalogs> _loadCatalogs() async {
    if (_catalogs case final catalogs?) return catalogs;
    final repository = context.read<CatalogRepository>();
    final catalogs = Catalogs(
      types: await repository.getTypes(),
      sortofs: await repository.getSortofs(),
      periods: await repository.getPeriods(),
    );
    if (mounted) setState(() => _catalogs = catalogs);
    return catalogs;
  }

  Future<void> _openCategories() async {
    FocusScope.of(context).unfocus();
    try {
      final catalogs = await _loadCatalogs();
      if (!mounted) return;
      final filter = await showModalBottomSheet<ForumFilter>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => CategorySheet(
          catalogs: catalogs,
          selected: _filter,
          counts: _forum.counts(),
        ),
      );
      if (filter != null) _setFilter(filter);
    } on ApiException catch (error) {
      showErrorToast(error.message);
    }
  }

  void _setFilter(ForumFilter filter) {
    if (!mounted || filter == _filter) return;
    setState(() => _filter = filter);
    _places.reload(changed: true);
  }

  @override
  void onForumChanged() => _places.reload(keepLength: true);

  Future<void> _openPlace(ForumPlace place) async {
    FocusScope.of(context).unfocus();
    final shown = await Navigator.push(
      context,
      forumRoute<int>(ForumPlacePage(place.id)),
    );
    if (!mounted) return;
    if (shown != null) {
      Navigator.pop(context, shown);
    } else {
      catchUp();
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: LocaleKeys.forum.tr(),
    body: RefreshIndicator(
      onRefresh: _places.reload,
      child: ListenableBuilder(
        listenable: _places,
        builder: (context, _) => CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              sliver: SliverToBoxAdapter(child: _header(context)),
            ),
            ..._results(context),
          ],
        ),
      ),
    ),
  );

  Widget _header(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = _places.total;
    final category = _filter.category(_catalogs);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: scheme.surface,
          shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
          child: SearchRow(
            controller: _search,
            hint: LocaleKeys.forum_search.tr(),
            activeFilters: _filter.isEmpty ? 0 : 1,
            onFilters: _openCategories,
          ),
        ),
        if (category != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                label: Text(
                  category.label(Localizations.localeOf(context).languageCode),
                ),
                labelStyle: Theme.of(context).textTheme.labelMedium!.copyWith(
                  color: TerraColors.of(context).onPrimaryTint,
                ),
                backgroundColor: TerraColors.primaryTint(scheme),
                side: BorderSide.none,
                shape: const StadiumBorder(),
                deleteIconColor: TerraColors.of(context).onPrimaryTint,
                deleteButtonTooltipMessage: LocaleKeys.clear.tr(),
                onDeleted: () => _setFilter(const ForumFilter()),
              ),
            ),
          ),
        const SizedBox(height: 8),
        SortHeader<PlaceSort>(
          title: total == null ? '' : LocaleKeys.forum_places.plural(total),
          selected: _sort,
          options: {
            PlaceSort.active: LocaleKeys.sort_active.tr(),
            PlaceSort.threads: LocaleKeys.sort_threads.tr(),
            PlaceSort.name: LocaleKeys.sort_name.tr(),
          },
          onChanged: (sort) {
            setState(() => _sort = sort);
            _places.reload(changed: true);
          },
        ),
      ],
    );
  }

  List<Widget> _results(BuildContext context) {
    final places = _places.items;
    if (places.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _places.error != null
              ? LoadError(error: _places.error, onRetry: _places.retry)
              : Center(
                  child: _places.loading
                      ? const CircularProgressIndicator()
                      : Text(LocaleKeys.no_results.tr()),
                ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        sliver: SliverOpacity(
          opacity: _places.reloading ? 0.55 : 1,
          sliver: SliverList.separated(
            itemCount: places.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (_, index) => _PlaceCard(
              place: places[index],
              catalogs: _catalogs,
              onTap: () => _openPlace(places[index]),
            ),
          ),
        ),
      ),
      SliverSafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 24),
        sliver: SliverPagedFooter(_places),
      ),
    ];
  }
}

class _PlaceCard extends StatelessWidget {
  final ForumPlace place;
  final Catalogs? catalogs;
  final VoidCallback onTap;

  const _PlaceCard({
    required this.place,
    required this.catalogs,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final language = Localizations.localeOf(context).languageCode;
    final last = place.lastActivity;
    Category? find(List<Category>? categories, int? id) =>
        categories?.where((category) => category.id == id).firstOrNull;
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlaceImage(url: place.photo, height: 110),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  place.name ?? LocaleKeys.forum_place_pending.tr(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium!.copyWith(fontSize: 16),
                ),
                if (place.name != null) const SizedBox(height: 6),
                CategoryChips([
                  for (final category in [
                    find(catalogs?.sortofs, place.sortof),
                    find(catalogs?.periods, place.period),
                  ].nonNulls)
                    category.label(language),
                ]),
                const Divider(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        place.threads == 0
                            ? LocaleKeys.forum_no_threads.tr()
                            : LocaleKeys.forum_threads.plural(place.threads),
                        style: textTheme.labelMedium!.copyWith(
                          color: place.threads == 0
                              ? scheme.onSurfaceVariant
                              : null,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: place.threads == 0
                            ? Text(
                                LocaleKeys.forum_start.tr(),
                                textAlign: TextAlign.end,
                                style: metaStyle(context),
                              )
                            : last == null
                            ? null
                            : AgoText(last),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
