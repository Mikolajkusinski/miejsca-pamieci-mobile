import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/offline_place.dart';
import 'package:memo_places_mobile/forms/location_field.dart';
import 'package:memo_places_mobile/forms/memory_form_page.dart';
import 'package:memo_places_mobile/forms/place_form_fields.dart';
import 'package:memo_places_mobile/services/data_service.dart';
import 'package:memo_places_mobile/services/offline_queue.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:path/path.dart' as p;

/// Adds a place without internet, or corrects one the server refused. The
/// categories come from the device and the place waits in the queue. Closes with
/// true when saved.
class OfflinePlaceForm extends StatefulWidget {
  final LatLng position;
  final String owner;

  /// Null for a new place.
  final OfflinePlace? place;

  /// Photos of [place], in the order of its [OfflinePlace.images].
  final List<File> photos;
  final OfflineQueue queue;

  const OfflinePlaceForm(
    this.position, {
    super.key,
    required this.owner,
    this.queue = const OfflineQueue(),
  }) : place = null,
       photos = const [];

  OfflinePlaceForm.edit(
    OfflinePlace this.place, {
    super.key,
    required this.owner,
    required this.photos,
    this.queue = const OfflineQueue(),
  }) : position = LatLng(place.lat, place.lng);

  @override
  State<OfflinePlaceForm> createState() => _OfflinePlaceFormState();
}

class _OfflinePlaceFormState extends State<OfflinePlaceForm> {
  final _data = PlaceFormData();

  @override
  void initState() {
    super.initState();
    final place = widget.place;
    if (place == null) return;
    _data
      ..prefill(
        name: place.placeName,
        description: place.description,
        typeId: place.type,
        sortofId: place.sortof,
        periodId: place.period,
      )
      ..images.addAll(widget.photos);
  }

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  Future<FormCatalogs> _loadCatalogs() async => FormCatalogs(
    types: await loadTypesFromDevice(),
    sortofs: await loadSortofsFromDevice(),
    periods: await loadPeriodsFromDevice(),
  );

  Future<bool> _save() async {
    final old = widget.place;
    final queue = widget.queue;
    final localId =
        old?.localId ?? DateTime.now().microsecondsSinceEpoch.toString();
    final kept = {for (final photo in widget.photos) photo.path};
    final place = OfflinePlace(
      localId: localId,
      owner: widget.owner,
      placeName: _data.name,
      description: _data.description,
      lat: widget.position.latitude,
      lng: widget.position.longitude,
      sortof: _data.sortofId!,
      type: _data.typeId!,
      period: _data.periodId!,
      images: [
        for (final image in _data.images)
          kept.contains(image.path)
              ? p.basename(image.path)
              : await queue.storeImage(image, localId),
      ],
    );
    if (old == null) {
      await queue.add(place);
    } else {
      await queue.replace(place);
      for (final name in old.images) {
        if (!place.images.contains(name)) await queue.deleteImage(name);
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => MemoryFormPage(
    title: widget.place == null
        ? LocaleKeys.add_place.tr()
        : LocaleKeys.edit_place.tr(),
    data: _data,
    loadCatalogs: _loadCatalogs,
    positionTitle: LocaleKeys.section_location.tr(),
    position: LocationField(position: widget.position),
    showLinks: false,
    onSave: _save,
  );
}
