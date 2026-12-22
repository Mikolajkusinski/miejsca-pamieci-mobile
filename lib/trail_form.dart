import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/trail.dart';
import 'package:memo_places_mobile/forms/route_field.dart';
import 'package:memo_places_mobile/services/trail_math.dart';
import 'package:memo_places_mobile/services/trail_recording.dart';
import 'package:memo_places_mobile/forms/memory_form_page.dart';
import 'package:memo_places_mobile/forms/place_form_fields.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/trails_repository.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Describes a recorded trail or changes an existing one. Closes with the id of
/// the trail.
class TrailForm extends StatefulWidget {
  final List<LatLng> points;
  final double km;

  /// How long the recording took; not stored with the trail.
  final Duration? time;

  /// Null for a new trail.
  final Trail? trail;

  TrailForm(TrailRecording recording, {super.key})
    : points = recording.points,
      km = recording.km,
      time = recording.elapsed,
      trail = null;

  TrailForm.edit(Trail this.trail, {super.key})
    : points = trail.coordinates,
      km = lengthKm(trail.coordinates),
      time = null;

  @override
  State<TrailForm> createState() => _TrailFormState();
}

class _TrailFormState extends State<TrailForm> {
  final _data = PlaceFormData();

  /// Set as soon as the entry exists on the server, so saving again after a
  /// failed photo changes it instead of adding another one.
  late int? _id = widget.trail?.id;

  @override
  void initState() {
    super.initState();
    final trail = widget.trail;
    if (trail == null) return;
    _data.prefill(
      name: trail.trailName,
      description: trail.description,
      wikiLink: trail.wikiLink,
      topicLink: trail.topicLink,
      typeId: trail.type,
      periodId: trail.period,
      images: trail.images,
    );
  }

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  Future<int> _save() async {
    final repository = context.read<TrailsRepository>();
    final draft = TrailDraft(
      pathName: _data.name,
      description: _data.description,
      coordinates: thinOut(widget.points),
      typeId: _data.typeId!,
      periodId: _data.periodId!,
      wikiLink: _data.wikiLinkOrNull,
      topicLink: _data.topicLinkOrNull,
    );
    var id = _id;
    if (id == null) {
      _id = id = await repository.create(draft);
    } else {
      await repository.update(id, draft);
    }
    await sendPhotos(
      _data,
      delete: (imageId) => repository.deleteImage(id!, imageId),
      uploadFirst: () => repository.uploadImages(id!, [_data.images.first]),
    );
    showSuccessToast(
      widget.trail == null
          ? LocaleKeys.succes_trail_added.tr()
          : LocaleKeys.succes_added_trail.tr(),
    );
    return id;
  }

  @override
  Widget build(BuildContext context) => MemoryFormPage(
    title: widget.trail == null
        ? LocaleKeys.add_trail.tr()
        : LocaleKeys.edit_trail.tr(),
    data: _data,
    moderation: widget.trail?.moderation,
    loadCatalogs: () => FormCatalogs.fromRepository(
      context.read<CatalogRepository>(),
      withSortofs: false,
    ),
    positionTitle: LocaleKeys.section_route.tr(),
    position: RouteField(points: widget.points, km: widget.km, time: widget.time),
    showSortof: false,
    onSave: _save,
  );
}
