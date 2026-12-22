import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/offline_place.dart';
import 'package:memo_places_mobile/forms/place_form_fields.dart';
import 'package:memo_places_mobile/internet_checker.dart';
import 'package:memo_places_mobile/services/data_service.dart';
import 'package:memo_places_mobile/services/offline_queue.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Offline capture: same shared fields, but catalogs come from the device
/// cache and the place is queued in SharedPreferences for the next sync.
class OfflinePlaceForm extends StatefulWidget {
  const OfflinePlaceForm(this.position, {super.key});
  final LatLng position;

  @override
  State<OfflinePlaceForm> createState() => _OfflinePlaceFormState();
}

class _OfflinePlaceFormState extends State<OfflinePlaceForm> {
  final _formKey = GlobalKey<FormState>();
  final _data = PlaceFormData();

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  Future<FormCatalogs> _loadCachedCatalogs() async {
    return FormCatalogs(
      types: await loadTypesFromDevice(),
      sortofs: await loadSortofsFromDevice(),
      periods: await loadPeriodsFromDevice(),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    const queue = OfflineQueue();
    final localId = DateTime.now().microsecondsSinceEpoch.toString();
    final owner = (await loadUserData())?.email;
    final images = [
      for (final image in _data.images) await queue.storeImage(image, localId)
    ];
    await queue.add(OfflinePlace(
      localId: localId,
      owner: owner,
      placeName: _data.name,
      description: _data.description,
      lat: widget.position.latitude,
      lng: widget.position.longitude,
      sortof: _data.sortofId!,
      type: _data.typeId!,
      period: _data.periodId!,
      images: images,
    ));

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const InternetChecker()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(LocaleKeys.place_form.tr())),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // No mini-map here: offline means no tiles to show.
                PlaceFormFields(
                  data: _data,
                  loadCatalogs: _loadCachedCatalogs,
                  showLinks: false,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _submit,
                  child: Text(LocaleKeys.save.tr()),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
