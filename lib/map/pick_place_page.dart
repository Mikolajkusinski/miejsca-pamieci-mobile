import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/map/map_islands.dart';
import 'package:memo_places_mobile/map/map_pin.dart';
import 'package:memo_places_mobile/map/map_projection.dart';
import 'package:memo_places_mobile/map/marker_icons.dart';
import 'package:memo_places_mobile/map/terra_map.dart';
import 'package:memo_places_mobile/services/location_service.dart';
import 'package:memo_places_mobile/shared/glass.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Points at a place by moving the map under a pin that stands still, so the
/// finger never covers the spot. Closes with the chosen [LatLng].
class PickPlacePage extends StatefulWidget {
  /// Zoom from which the pin is exact enough to accept.
  static const minZoom = 11.0;

  final CameraPosition initialCamera;
  final LatLng? userPosition;
  final LocationService locationService;

  /// Tests substitute the platform-view map with a plain widget.
  final Widget? mapOverride;

  const PickPlacePage({
    super.key,
    required this.initialCamera,
    this.userPosition,
    this.locationService = const LocationService(),
    this.mapOverride,
  });

  @override
  State<PickPlacePage> createState() => _PickPlacePageState();
}

class _PickPlacePageState extends State<PickPlacePage> {
  GoogleMapController? _controller;
  MarkerIcons? _icons;
  late CameraPosition _camera = widget.initialCamera;
  late LatLng? _me = widget.userPosition;

  bool get _closeEnough => _camera.zoom >= PickPlacePage.minZoom;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_icons?.scheme.brightness == Theme.of(context).brightness) return;
    final icons = MarkerIcons(context);
    icons.loadDots().then((_) {
      if (mounted) setState(() => _icons = icons);
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _onCameraMove(CameraPosition camera) {
    final wasCloseEnough = _closeEnough;
    _camera = camera;
    if (_closeEnough != wasCloseEnough) setState(() {});
  }

  Future<void> _locate() async {
    if (_me == null) {
      final result = await widget.locationService.getCurrent();
      if (!mounted || result is! LocationOk) return;
      setState(() {
        _me = LatLng(result.position.latitude, result.position.longitude);
      });
    }
    _controller?.animateCamera(
      CameraUpdate.newLatLngZoom(_me!, math.max(_camera.zoom, pickZoom)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    // The map keeps its middle, and so the pin, clear of this space.
    final mapPadding = EdgeInsets.only(bottom: bottom + actionBottom + 60);
    final me = _icons?.me;
    final position = _me;
    return MapScaffold(
      children: [
        Positioned.fill(
          child:
              widget.mapOverride ??
              TerraMap(
                initialCameraPosition: widget.initialCamera,
                onMapCreated: (controller) => _controller = controller,
                onCameraMove: _onCameraMove,
                padding: mapPadding,
                markers: {
                  if (me != null && position != null)
                    Marker(
                      markerId: const MarkerId('user_location'),
                      position: position,
                      icon: me,
                      anchor: const Offset(0.5, 0.5),
                    ),
                },
              ),
        ),
        Positioned.fill(
          child: Padding(padding: mapPadding, child: const MapPin()),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                islandInset,
                8,
                islandInset,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: BrandIsland(),
                  ),
                  const SizedBox(height: 12),
                  Glass(
                    alpha: 0.95,
                    borderRadius: Glass.panel,
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          LocaleKeys.pick_title.tr(),
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _closeEnough
                              ? LocaleKeys.pick_hint.tr()
                              : LocaleKeys.pick_zoom_hint.tr(),
                          style: textTheme.bodyMedium!.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: islandInset,
          bottom: bottom + controlsBottom,
          child: MapControls(
            onZoomIn: () => _controller?.animateCamera(CameraUpdate.zoomIn()),
            onZoomOut: () => _controller?.animateCamera(CameraUpdate.zoomOut()),
            onLocate: _locate,
          ),
        ),
        Positioned(
          left: islandInset,
          right: islandInset,
          bottom: bottom + actionBottom,
          child: Glass(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onSurface,
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: Text(LocaleKeys.cancel.tr()),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _closeEnough
                        ? () => Navigator.pop(context, _camera.target)
                        : null,
                    icon: const Icon(Icons.check),
                    label: Text(LocaleKeys.next.tr()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
