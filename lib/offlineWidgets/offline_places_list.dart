import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:memo_places_mobile/MyPlacesAndTrailsWidgets/memory_card.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/moderation.dart';
import 'package:memo_places_mobile/Objects/offline_place.dart';
import 'package:memo_places_mobile/services/data_service.dart';
import 'package:memo_places_mobile/services/offline_queue.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Places queued on the device by [owner], waiting for the next online sync.
class OfflinePlacesList extends StatefulWidget {
  final String owner;
  final OfflineQueue queue;

  const OfflinePlacesList(
      {super.key, required this.owner, this.queue = const OfflineQueue()});

  @override
  State<OfflinePlacesList> createState() => _OfflinePlacesListState();
}

class _OfflinePlacesListState extends State<OfflinePlacesList> {
  late Future<(List<OfflinePlace>, Map<int, Category>)> _future = _load();

  Future<(List<OfflinePlace>, Map<int, Category>)> _load() async {
    final places = await widget.queue.load();
    final periods = await loadPeriodsFromDevice();
    return (
      [
        for (final place in places)
          if (place.belongsTo(widget.owner)) place
      ],
      {for (final period in periods) period.id: period},
    );
  }

  Future<void> _deletePlace(OfflinePlace place) async {
    await widget.queue.remove(place);
    if (!mounted) return;
    setState(() {
      _future = _load();
    });
  }

  void _confirmDelete(OfflinePlace place) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(LocaleKeys.confirm.tr()),
        content: Text(
            LocaleKeys.delete_warning.tr(namedArgs: {'name': place.placeName})),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(LocaleKeys.cancel.tr()),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _deletePlace(place);
            },
            child: Text(LocaleKeys.delete.tr()),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    return FutureBuilder(
      future: _future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final (places, periods) = data;
        if (places.isEmpty) {
          return Center(
            child: Text(
              LocaleKeys.no_pending_uploads.tr(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          );
        }
        return ListView.builder(
          itemCount: places.length,
          itemBuilder: (context, index) {
            final place = places[index];
            return Slidable(
              key: ValueKey(place.localId),
              endActionPane: ActionPane(
                motion: const ScrollMotion(),
                children: [
                  SlidableAction(
                    onPressed: (_) => _confirmDelete(place),
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                    icon: Icons.delete_outlined,
                    label: LocaleKeys.delete.tr(),
                  ),
                ],
              ),
              child: MemoryCard(
                title: place.placeName,
                periodLabel: periods[place.period]?.label(language),
                moderation: const Moderation(ModerationStatus.pending),
                error: place.error,
                onTap: () {},
              ),
            );
          },
        );
      },
    );
  }
}
