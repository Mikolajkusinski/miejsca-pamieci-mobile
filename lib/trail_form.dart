import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/trail.dart';
import 'package:memo_places_mobile/forms/route_field.dart';
import 'package:memo_places_mobile/services/trail_math.dart';
import 'package:memo_places_mobile/services/trail_recording.dart';
import 'package:memo_places_mobile/forms/memory_form_page.dart';
import 'package:memo_places_mobile/forms/place_form_fields.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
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

  /// The trail as the server has it; null when it isn't there yet.
  final Trail? trail;

  /// Null when an existing trail is changed.
  final TrailRecording? recording;

  /// [sent] is the trail an earlier try to save [recording] left on the server.
  TrailForm(TrailRecording this.recording, {super.key, Trail? sent})
    : points = recording.points,
      km = recording.km,
      time = recording.elapsed,
      trail = sent;

  TrailForm.edit(Trail this.trail, {super.key})
    : points = trail.coordinates,
      km = lengthKm(trail.coordinates),
      time = null,
      recording = null;

  /// The form for [recording]. When the trail was already sent but some photos
  /// weren't, the form goes on with that trail instead of adding it again.
  static Widget forRecording(TrailRecording recording) {
    final id = recording.trailId;
    if (id == null) return TrailForm(recording);
    return Builder(
      builder: (context) {
        final repository = context.read<TrailsRepository>();
        return FormLoader<({Trail? sent})>(
          title: LocaleKeys.add_trail.tr(),
          load: () async {
            try {
              return (sent: await repository.getById(id));
            } on ApiException catch (error) {
              // Deleted meanwhile: it can be added again.
              if (error.statusCode != 404) rethrow;
              return (sent: null);
            }
          },
          builder: (_, entry) => TrailForm(recording, sent: entry.sent),
        );
      },
    );
  }

  @override
  State<TrailForm> createState() => _TrailFormState();
}

class _TrailFormState extends State<TrailForm> {
  final _data = PlaceFormData();

  /// Set as soon as the entry exists on the server, so saving again after a
  /// failed photo changes it instead of adding another one.
  late int? _id = widget.trail?.id;

  /// The loaded entry, to tell whether anything changed.
  String? _loaded;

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
    _loaded = _encoded(_draft());
  }

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  TrailDraft _draft() => TrailDraft(
    pathName: _data.name,
    description: _data.description,
    coordinates: thinOut(widget.points),
    typeId: _data.typeId!,
    periodId: _data.periodId!,
    wikiLink: _data.wikiLinkOrNull,
    topicLink: _data.topicLinkOrNull,
  );

  static String _encoded(TrailDraft draft) => jsonEncode(draft.toJson());

  Future<int> _save() async {
    final repository = context.read<TrailsRepository>();
    final draft = _draft();
    var id = _id;
    if (id == null) {
      _id = id = await repository.create(draft);
      widget.recording?.markSent(id);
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
      widget.recording != null
          ? LocaleKeys.succes_trail_added.tr()
          : LocaleKeys.succes_added_trail.tr(),
    );
    return id;
  }

  @override
  Widget build(BuildContext context) => MemoryFormPage(
    title: widget.recording != null
        ? LocaleKeys.add_trail.tr()
        : LocaleKeys.edit_trail.tr(),
    data: _data,
    moderation: widget.recording == null ? widget.trail?.moderation : null,
    loadCatalogs: () => FormCatalogs.fromRepository(
      context.read<CatalogRepository>(),
      withSortofs: false,
    ),
    positionTitle: LocaleKeys.section_route.tr(),
    position: RouteField(points: widget.points, km: widget.km, time: widget.time),
    showSortof: false,
    onSave: _save,
    fieldsChanged: () => _encoded(_draft()) != _loaded,
  );
}
