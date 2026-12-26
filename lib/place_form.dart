import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/place.dart';
import 'package:memo_places_mobile/forms/location_field.dart';
import 'package:memo_places_mobile/forms/memory_form_page.dart';
import 'package:memo_places_mobile/forms/place_form_fields.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Adds a place or changes an existing one. Closes with the id of the place.
class PlaceForm extends StatefulWidget {
  final LatLng position;

  /// Null for a new place.
  final Place? place;

  const PlaceForm(this.position, {super.key}) : place = null;

  PlaceForm.edit(Place this.place, {super.key})
    : position = LatLng(place.lat, place.lng);

  @override
  State<PlaceForm> createState() => _PlaceFormState();
}

class _PlaceFormState extends State<PlaceForm> {
  final _data = PlaceFormData();
  late LatLng _position = widget.position;

  /// Set as soon as the entry exists on the server, so saving again after a
  /// failed photo changes it instead of adding another one.
  late int? _id = widget.place?.id;

  /// The loaded entry, to tell whether anything changed.
  String? _loaded;

  @override
  void initState() {
    super.initState();
    final place = widget.place;
    if (place == null) return;
    _data.prefill(
      name: place.placeName,
      description: place.description,
      wikiLink: place.wikiLink,
      topicLink: place.topicLink,
      typeId: place.type,
      sortofId: place.sortof,
      periodId: place.period,
      images: place.images,
    );
    _loaded = _encoded(_draft());
  }

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  PlaceDraft _draft() => PlaceDraft(
    placeName: _data.name,
    description: _data.description,
    lng: _position.longitude,
    lat: _position.latitude,
    typeId: _data.typeId!,
    sortofId: _data.sortofId!,
    periodId: _data.periodId!,
    wikiLink: _data.wikiLinkOrNull,
    topicLink: _data.topicLinkOrNull,
  );

  static String _encoded(PlaceDraft draft) => jsonEncode(draft.toJson());

  Future<int> _save() async {
    final repository = context.read<PlacesRepository>();
    final draft = _draft();
    var id = _id;
    if (id == null) {
      _id = id = await repository.create(draft);
    } else {
      await repository.update(id, draft);
      if (_encoded(draft) != _loaded) _data.changeSent = true;
    }
    await sendPhotos(
      _data,
      delete: (imageId) => repository.deleteImage(id!, imageId),
      upload: (image) => repository.uploadImage(id!, image),
    );
    showSuccessToast(
      widget.place == null
          ? LocaleKeys.place_added_succes.tr()
          : LocaleKeys.succes_place_edited.tr(),
    );
    return id;
  }

  @override
  Widget build(BuildContext context) => MemoryFormPage(
    title: widget.place == null
        ? LocaleKeys.add_place.tr()
        : LocaleKeys.edit_place.tr(),
    data: _data,
    moderation: widget.place?.moderation,
    loadCatalogs: () => FormCatalogs.fromRepository(context.read<CatalogRepository>()),
    positionTitle: LocaleKeys.section_location.tr(),
    position: LocationField(
      position: _position,
      onChanged: (position) => setState(() => _position = position),
    ),
    onSave: _save,
    fieldsChanged: () => _encoded(_draft()) != _loaded,
  );
}
