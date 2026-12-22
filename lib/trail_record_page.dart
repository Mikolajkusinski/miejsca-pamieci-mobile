import 'dart:async';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/map/map_islands.dart';
import 'package:memo_places_mobile/map/map_projection.dart';
import 'package:memo_places_mobile/map/marker_icons.dart';
import 'package:memo_places_mobile/map/terra_map.dart';
import 'package:memo_places_mobile/shared/format.dart';
import 'package:memo_places_mobile/shared/glass.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/services/location_service.dart';
import 'package:memo_places_mobile/services/trail_math.dart';
import 'package:memo_places_mobile/trail_form.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class TrailRecordPage extends StatefulWidget {
  /// Null when the position isn't known yet.
  final LatLng? startLocation;

  /// Tests substitute the platform-view map with a plain widget.
  final Widget? mapOverride;
  final LocationService locationService;

  const TrailRecordPage({
    super.key,
    required this.startLocation,
    this.mapOverride,
    this.locationService = const LocationService(),
  });

  @override
  State<StatefulWidget> createState() => _TrailRecordState();
}

class _TrailRecordState extends State<TrailRecordPage> {
  static const _recordZoom = 16.0;

  GoogleMapController? _mapController;
  MarkerIcons? _icons;
  LatLng? _currentPosition;

  /// The map keeps the user in the middle until they move it themselves.
  bool _following = true;
  final List<LatLng> _trailsPoints = [];
  bool _isRecording = false;
  StreamSubscription<Position>? _positionStreamSubscription;
  TrailAccumulator _accumulator = TrailAccumulator();
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _currentPosition = widget.startLocation;
    _startLocationUpdates();
  }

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
    _positionStreamSubscription?.cancel();
    _ticker?.cancel();
    WakelockPlus.disable();
    _mapController?.dispose();
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  /// A foreground-service notification keeps Android streaming while the app
  /// stays visible; full background recording is intentionally out of scope.
  LocationSettings _recordingSettings() {
    if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: LocaleKeys.recording_notification_title.tr(),
          notificationText: LocaleKeys.recording_notification_text.tr(),
          enableWakeLock: true,
        ),
      );
    }
    if (Platform.isIOS || Platform.isMacOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        activityType: ActivityType.fitness,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5,
    );
  }

  void _startLocationUpdates() {
    _positionStreamSubscription = widget.locationService
        .positionStream(settings: _recordingSettings())
        .listen((Position position) {
          if (!mounted) return;
          final point = LatLng(position.latitude, position.longitude);
          setState(() {
            _currentPosition = point;
            if (_isRecording && _accumulator.add(position)) {
              _trailsPoints.add(point);
            }
          });
          if (_following) _follow();
        });
  }

  void _follow() {
    final position = _currentPosition;
    if (position == null) return;
    _mapController?.animateCamera(CameraUpdate.newLatLng(position));
  }

  void _locate() {
    _following = true;
    final position = _currentPosition;
    if (position == null) return;
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(position, _recordZoom),
    );
  }

  Set<Marker> _markers() {
    final icons = _icons;
    final me = icons?.me;
    final start = icons?.start;
    final position = _currentPosition;
    return {
      if (start != null && _trailsPoints.isNotEmpty)
        Marker(
          markerId: const MarkerId('start'),
          position: _trailsPoints.first,
          icon: start,
          anchor: const Offset(0.5, 0.5),
        ),
      if (me != null && position != null)
        Marker(
          markerId: const MarkerId('user_location'),
          position: position,
          icon: me,
          anchor: const Offset(0.5, 0.5),
          zIndexInt: 1,
        ),
    };
  }

  String _formatTime(int time) {
    return time.toString().padLeft(2, '0');
  }

  /// Wall-clock recording time from the stopwatch — immune to ticker drift.
  String get _formattedTime {
    final elapsed = _stopwatch.elapsed;
    return '${_formatTime(elapsed.inHours)}:'
        '${_formatTime(elapsed.inMinutes % 60)}:'
        '${_formatTime(elapsed.inSeconds % 60)}';
  }

  void _startRecording() {
    _accumulator = TrailAccumulator();
    _trailsPoints.clear();
    _stopwatch
      ..reset()
      ..start();
    // Refresh the clock display once a second; time comes from the stopwatch.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    WakelockPlus.enable();
    setState(() {
      _isRecording = true;
    });
  }

  void _endRecording() {
    _stopwatch.stop();
    _ticker?.cancel();
    WakelockPlus.disable();
    setState(() {
      _isRecording = false;
    });
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => TrailForm(
          trailCoordinates: _trailsPoints,
          distance: _accumulator.totalKm.toStringAsFixed(3),
          time: _formattedTime,
        ),
      ),
    );
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(LocaleKeys.record_discard_title.tr()),
        content: Text(LocaleKeys.record_discard_info.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(LocaleKeys.cancel.tr()),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(LocaleKeys.record_discard.tr()),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.pop(context);
  }

  Widget _status(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final quiet = textTheme.bodySmall!.copyWith(color: scheme.onSurfaceVariant);
    if (!_isRecording) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(LocaleKeys.record_trail.tr(), style: textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            '${LocaleKeys.record_hint.tr()} '
            '${LocaleKeys.keep_app_open_info.tr()}',
            style: textTheme.bodyMedium!.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      );
    }
    Widget value(String text, String label) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: textTheme.headlineSmall!.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(label, style: quiet),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.circle, size: 10, color: scheme.primary),
            const SizedBox(width: 8),
            Text(LocaleKeys.recording.tr(), style: textTheme.labelMedium),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            value(_formattedTime, LocaleKeys.time.tr()),
            value(
              '${formatKm(context, _accumulator.totalKm)} km',
              LocaleKeys.distance_label.tr(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _actions() => Row(
    children: [
      TextButton(
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.onSurface,
        ),
        onPressed: _isRecording
            ? _confirmDiscard
            : () => Navigator.pop(context),
        child: Text(
          _isRecording
              ? LocaleKeys.record_discard.tr()
              : LocaleKeys.cancel.tr(),
        ),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: _isRecording
            ? FilledButton.icon(
                onPressed: _accumulator.totalMeters > 0 ? _endRecording : null,
                icon: const Icon(Icons.stop),
                label: Text(LocaleKeys.record_finish.tr()),
              )
            : FilledButton.icon(
                onPressed: _startRecording,
                icon: const Icon(Icons.play_arrow),
                label: Text(LocaleKeys.record_start.tr()),
              ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    final start = _currentPosition;
    return PopScope(
      canPop: !_isRecording,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: MapScaffold(
        children: [
          Positioned.fill(
            child: Listener(
              onPointerMove: (_) => _following = false,
              child:
                  widget.mapOverride ??
                  TerraMap(
                    onMapCreated: _onMapCreated,
                    markers: _markers(),
                    polylines: {
                      if (_trailsPoints.length > 1)
                        Polyline(
                          polylineId: const PolylineId('recorded_trail'),
                          // A copy: the map compares it with the last one.
                          points: List.of(_trailsPoints),
                          width: 5,
                          color: TerraColors.of(context).draft,
                          jointType: JointType.round,
                          startCap: Cap.roundCap,
                          endCap: Cap.roundCap,
                        ),
                    },
                    padding: EdgeInsets.only(
                      // Google's logo has to stay visible above the buttons.
                      bottom: bottom + actionBottom + 60,
                    ),
                    initialCameraPosition: CameraPosition(
                      target: start ?? defaultCenter,
                      zoom: start == null ? defaultZoom : _recordZoom,
                    ),
                  ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                islandInset,
                8,
                islandInset,
                0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                    child: _status(context),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: islandInset,
            bottom: bottom + controlsBottom,
            child: MapControls(
              onZoomIn: () =>
                  _mapController?.animateCamera(CameraUpdate.zoomIn()),
              onZoomOut: () =>
                  _mapController?.animateCamera(CameraUpdate.zoomOut()),
              onLocate: _locate,
            ),
          ),
          Positioned(
            left: islandInset,
            right: islandInset,
            bottom: bottom + actionBottom,
            child: Glass(padding: const EdgeInsets.all(4), child: _actions()),
          ),
        ],
      ),
    );
  }
}
