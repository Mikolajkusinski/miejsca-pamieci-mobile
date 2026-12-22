import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/offline_place.dart';
import 'package:memo_places_mobile/offline_place_form.dart';
import 'package:memo_places_mobile/services/offline_queue.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Places queued on the device by [owner], waiting for the next online sync.
class OfflinePlacesList extends StatefulWidget {
  final String owner;
  final OfflineQueue queue;

  const OfflinePlacesList({
    super.key,
    required this.owner,
    this.queue = const OfflineQueue(),
  });

  @override
  State<OfflinePlacesList> createState() => _OfflinePlacesListState();
}

class _OfflinePlacesListState extends State<OfflinePlacesList> {
  late Future<List<OfflinePlace>> _places = _load();

  Future<List<OfflinePlace>> _load() async => [
    for (final place in await widget.queue.load())
      if (place.belongsTo(widget.owner)) place,
  ];

  void _reload() => setState(() {
    _places = _load();
  });

  Future<void> _delete(OfflinePlace place) async {
    final confirmed = await confirmRemoval(
      context,
      title: LocaleKeys.delete_place_title.tr(),
      name: place.placeName,
      message: LocaleKeys.cannot_undo.tr(),
      action: LocaleKeys.delete.tr(),
    );
    if (!confirmed) return;
    await widget.queue.remove(place);
    if (mounted) _reload();
  }

  Future<void> _edit(OfflinePlace place) async {
    final photos = [
      for (final name in place.images) await widget.queue.imageFile(name),
    ];
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => OfflinePlaceForm.edit(
          place,
          owner: widget.owner,
          photos: photos,
          queue: widget.queue,
        ),
      ),
    );
    if (mounted) _reload();
  }

  Widget _card(OfflinePlace place) {
    final theme = Theme.of(context);
    final error = place.error;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  place.placeName,
                  style: theme.textTheme.titleSmall!.copyWith(fontSize: 15.5),
                ),
                StatusChip(
                  label: error == null
                      ? LocaleKeys.waiting_for_internet.tr()
                      : LocaleKeys.could_not_add.tr(),
                  color: error == null
                      ? TerraColors.of(context).warning
                      : theme.colorScheme.error,
                ),
                if (error != null)
                  Text(error, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          // Once it is on the server only its photos are still waiting here.
          if (error != null && place.remoteId == null)
            CardAction(
              icon: Icons.edit,
              tooltip: LocaleKeys.edit.tr(),
              onPressed: () => _edit(place),
            ),
          CardAction(
            icon: Icons.delete,
            tooltip: LocaleKeys.delete.tr(),
            onPressed: () => _delete(place),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _places,
    builder: (context, snapshot) {
      final places = snapshot.data;
      if (places == null) {
        return const Center(child: CircularProgressIndicator());
      }
      if (places.isEmpty) {
        return Center(
          child: Text(
            LocaleKeys.no_pending_uploads.tr(),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        );
      }
      return ListView.separated(
        padding: pagePadding,
        itemCount: places.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, index) => _card(places[index]),
      );
    },
  );
}
