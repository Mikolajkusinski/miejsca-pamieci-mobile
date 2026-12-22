import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/map/map_projection.dart';
import 'package:memo_places_mobile/services/app_language.dart';

/// Google map in the Terra colours. The styles come from the web app's
/// docs/google-maps files, kept in the app because the map plugin can't pick
/// the dark style of a map ID and map IDs are billed.
class TerraMap extends StatefulWidget {
  final CameraPosition initialCameraPosition;
  final MapCreatedCallback? onMapCreated;
  final Set<Marker> markers;
  final Set<Polyline> polylines;

  /// Keeps the Google logo clear of the screen edge.
  final EdgeInsets padding;
  final ArgumentCallback<LatLng>? onTap;
  final CameraPositionCallback? onCameraMove;
  final VoidCallback? onCameraIdle;

  /// Android only: a still picture instead of a live map.
  final bool liteMode;

  const TerraMap({
    super.key,
    required this.initialCameraPosition,
    this.onMapCreated,
    this.markers = const {},
    this.polylines = const {},
    this.padding = EdgeInsets.zero,
    this.onTap,
    this.onCameraMove,
    this.onCameraIdle,
    this.liteMode = false,
  });

  @override
  State<TerraMap> createState() => _TerraMapState();
}

class _TerraMapState extends State<TerraMap> {
  static final Map<Brightness, String> _styles = {};

  Brightness? _brightness;

  /// Language of the names on the map; the map reads it when it is created.
  String? _language;
  late CameraPosition _camera = widget.initialCameraPosition;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncLanguage(Localizations.localeOf(context).languageCode);
    final brightness = Theme.of(context).brightness;
    if (brightness == _brightness) return;
    _brightness = brightness;
    if (!_styles.containsKey(brightness)) _load(brightness);
  }

  Future<void> _load(Brightness brightness) async {
    final style = await rootBundle.loadString(
      'lib/assets/map_styles/terra_${brightness.name}.json',
    );
    _styles[brightness] = style;
    if (mounted) setState(() {});
  }

  Future<void> _syncLanguage(String language) async {
    if (language == _language) return;
    await syncNativeLanguage(language);
    if (mounted) setState(() => _language = language);
  }

  @override
  Widget build(BuildContext context) {
    final style = _styles[_brightness];
    // Without the style the map would flash in Google's colours.
    if (_language == null || _styles.isEmpty) return const SizedBox.expand();
    return GoogleMap(
      key: ValueKey(_language),
      initialCameraPosition: _camera,
      onMapCreated: widget.onMapCreated,
      style: style ?? _styles.values.first,
      minMaxZoomPreference: const MinMaxZoomPreference(minMapZoom, null),
      // The app's own buttons do this, and names stay readable upright.
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      compassEnabled: false,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      buildingsEnabled: false,
      liteModeEnabled: widget.liteMode,
      markers: widget.markers,
      polylines: widget.polylines,
      padding: widget.padding,
      onTap: widget.onTap,
      onCameraMove: (camera) {
        _camera = camera;
        widget.onCameraMove?.call(camera);
      },
      onCameraIdle: widget.onCameraIdle,
    );
  }
}
