import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/map/map_pin.dart';
import 'package:memo_places_mobile/map/map_projection.dart';
import 'package:memo_places_mobile/map/pick_place_page.dart';
import 'package:memo_places_mobile/map/terra_map.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Where the place is: a still map, the coordinates and a way to change them.
class LocationField extends StatelessWidget {
  final LatLng position;

  /// Null offline: without map tiles there is nothing to point at.
  final ValueChanged<LatLng>? onChanged;

  const LocationField({super.key, required this.position, this.onChanged});

  Future<void> _change(BuildContext context) async {
    final picked = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (_) => PickPlacePage(
          initialCamera: CameraPosition(target: position, zoom: pickZoom),
        ),
      ),
    );
    if (picked != null) onChanged!(picked);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final coordinates = Text(
      '${position.latitude.toStringAsFixed(5)}, '
      '${position.longitude.toStringAsFixed(5)}',
      style: Theme.of(
        context,
      ).textTheme.bodyMedium!.copyWith(color: scheme.onSurfaceVariant),
    );
    if (onChanged == null) return coordinates;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 150,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: TerraMap(
                  key: ValueKey(position),
                  initialCameraPosition: CameraPosition(
                    target: position,
                    zoom: 15,
                  ),
                  liteMode: defaultTargetPlatform == TargetPlatform.android,
                ),
              ),
              const MapPin(),
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            coordinates,
            TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () => _change(context),
              icon: const Icon(Icons.place),
              label: Text(LocaleKeys.change_location.tr()),
            ),
          ],
        ),
      ],
    );
  }
}
