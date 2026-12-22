import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/MyPlacesAndTrailsWidgets/empty_list_state.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';
import 'package:memo_places_mobile/Objects/place.dart';
import 'package:memo_places_mobile/Objects/trail.dart';
import 'package:memo_places_mobile/forms/memory_form_page.dart';
import 'package:memo_places_mobile/map/map_selection.dart';
import 'package:memo_places_mobile/place_form.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:memo_places_mobile/services/trails_repository.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/busy_overlay.dart';
import 'package:memo_places_mobile/shared/format.dart';
import 'package:memo_places_mobile/shared/segmented.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/trail_form.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// What the signed-in user added, with the moderators' verdicts. Closes with a
/// [MapSelection] when the user wants to see an entry on the map.
class MyObjects extends StatefulWidget {
  const MyObjects({super.key});

  @override
  State<MyObjects> createState() => _MyObjectsState();
}

typedef _Lists = ({List<SelectedPlace> places, List<SelectedTrail> trails});

class _MyObjectsState extends State<MyObjects> {
  late Future<_Lists> _lists = _load();
  bool _showTrails = false;

  Future<_Lists> _load() async {
    final placesRepository = context.read<PlacesRepository>();
    final trailsRepository = context.read<TrailsRepository>();
    final me = await context.read<AccountRepository>().me();
    final places = await placesRepository.getByUser(me.id);
    final trails = await trailsRepository.getByUser(me.id);
    return (
      places: [for (final place in places) SelectedPlace(place)]..sort(_order),
      trails: [for (final trail in trails) SelectedTrail(trail)]..sort(_order),
    );
  }

  /// What needs the user first, then the newest.
  static int _order(MapSelection a, MapSelection b) {
    int rank(MapSelection item) => switch (item.moderation.status) {
      ModerationStatus.rejected => 0,
      ModerationStatus.pending => 1,
      ModerationStatus.verified => 2,
    };
    final byStatus = rank(a).compareTo(rank(b));
    return byStatus != 0 ? byStatus : b.creationDate.compareTo(a.creationDate);
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _lists = next;
    });
    try {
      await next;
    } on Object {
      // The page shows it.
    }
  }

  Future<void> _edit(MapSelection item) async {
    final Widget form = switch (item) {
      SelectedPlace(:final place) => FormLoader<Place>(
        title: LocaleKeys.edit_place.tr(),
        load: () => context.read<PlacesRepository>().getById(place.id),
        builder: (_, place) => PlaceForm.edit(place),
      ),
      SelectedTrail(:final trail) => FormLoader<Trail>(
        title: LocaleKeys.edit_trail.tr(),
        load: () => context.read<TrailsRepository>().getById(trail.id),
        builder: (_, trail) => TrailForm.edit(trail),
      ),
    };
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => form));
    if (mounted) await _refresh();
  }

  Future<void> _delete(MapSelection item) async {
    final isPlace = item is SelectedPlace;
    final confirmed = await confirmRemoval(
      context,
      title: isPlace
          ? LocaleKeys.delete_place_title.tr()
          : LocaleKeys.delete_trail_title.tr(),
      name: item.title,
      message: LocaleKeys.cannot_undo.tr(),
      action: LocaleKeys.delete.tr(),
    );
    if (!confirmed || !mounted) return;
    final places = context.read<PlacesRepository>();
    final trails = context.read<TrailsRepository>();
    try {
      await runWithBusyOverlay(
        context,
        () => switch (item) {
          SelectedPlace(:final place) => places.delete(place.id),
          SelectedTrail(:final trail) => trails.delete(trail.id),
        },
      );
      showSuccessToast(
        isPlace ? LocaleKeys.place_deleted.tr() : LocaleKeys.trail_deleted.tr(),
      );
      if (mounted) await _refresh();
    } on ApiException catch (error) {
      showErrorToast(error.message);
    }
  }

  Widget _card(MapSelection item) {
    final theme = Theme.of(context);
    final terra = TerraColors.of(context);
    final moderation = item.moderation;
    return AppCard(
      onTap: () => Navigator.pop(context, item),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: theme.textTheme.titleSmall!.copyWith(fontSize: 15.5),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      formatDate(context, item.creationDate),
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    StatusChip(
                      label: moderation.statusLabel,
                      color: switch (moderation.status) {
                        ModerationStatus.verified => terra.success,
                        ModerationStatus.pending => terra.warning,
                        ModerationStatus.rejected => theme.colorScheme.error,
                      },
                    ),
                  ],
                ),
                if (moderation.isRejected)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      LocaleKeys.reason.tr(
                        namedArgs: {'reason': moderation.reasonLabel},
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
          CardAction(
            icon: Icons.edit,
            tooltip: LocaleKeys.edit.tr(),
            onPressed: () => _edit(item),
          ),
          CardAction(
            icon: Icons.delete,
            tooltip: LocaleKeys.delete.tr(),
            onPressed: () => _delete(item),
          ),
        ],
      ),
    );
  }

  Widget _content(_Lists lists) {
    final List<MapSelection> items = _showTrails ? lists.trails : lists.places;
    final unverified = items.any((item) => !item.moderation.isVerified);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
          child: Segmented<bool>(
            selected: _showTrails,
            onChanged: (value) => setState(() => _showTrails = value),
            segments: [
              for (final (value, key, list) in [
                (false, LocaleKeys.places_tab, lists.places),
                (true, LocaleKeys.trails_tab, lists.trails),
              ])
                (
                  value: value,
                  child: Text(key.tr(namedArgs: {'count': '${list.length}'})),
                  label: key.tr(namedArgs: {'count': '${list.length}'}),
                ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? EmptyListState(
                  message: _showTrails
                      ? LocaleKeys.no_trails_added.tr()
                      : LocaleKeys.no_place_added.tr(),
                  ctaLabel: _showTrails
                      ? LocaleKeys.record_first_trail.tr()
                      : LocaleKeys.add_first_place.tr(),
                  icon: _showTrails
                      ? Icons.route_outlined
                      : Icons.place_outlined,
                  // Adding starts on the map.
                  onCta: () =>
                      Navigator.popUntil(context, (route) => route.isFirst),
                )
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: pagePadding,
                    itemCount: items.length + (unverified ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (!unverified) return _card(items[index]);
                      return index == 0
                          ? NoticeBox.info(
                              context,
                              LocaleKeys.unverified_info.tr(),
                            )
                          : _card(items[index - 1]);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: LocaleKeys.my_objects.tr(),
    body: FutureBuilder<_Lists>(
      future: _lists,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return LoadError(error: snapshot.error, onRetry: _refresh);
        }
        final lists = snapshot.data;
        return lists == null
            ? const Center(child: CircularProgressIndicator())
            : _content(lists);
      },
    ),
  );
}
