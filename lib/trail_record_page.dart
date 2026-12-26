import 'dart:async';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'package:memo_places_mobile/services/log.dart';
import 'package:memo_places_mobile/services/trail_recording.dart';
import 'package:memo_places_mobile/trail_form.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';

/// Records a trail while the user walks it. Closes with the id of the saved
/// trail, or null when it was thrown away or kept for later.
class TrailRecordPage extends StatefulWidget {
  /// Null when the position isn't known yet.
  final LatLng? startLocation;

  /// Tests substitute the platform-view map with a plain widget.
  final Widget? mapOverride;
  final LocationService locationService;

  /// Account the recording belongs to.
  final String owner;

  /// An unfinished recording to continue at once.
  final TrailRecording? unfinished;
  final RecordingStore store;

  const TrailRecordPage({
    super.key,
    required this.owner,
    required this.startLocation,
    this.unfinished,
    this.store = const RecordingStore(),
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
  late TrailRecording? _recording = widget.unfinished;
  StreamSubscription<Position>? _positions;
  Future<void> _switching = Future.value();
  bool _closing = false;
  Timer? _ticker;

  bool get _isRunning => !(_recording?.isPaused ?? true);

  @override
  void initState() {
    super.initState();
    _currentPosition = widget.startLocation ?? _recording?.points.last;
    _recording == null ? _listen() : _run();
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
    _positions?.cancel();
    _ticker?.cancel();
    // Only when the page is closed from outside, e.g. by an ended session.
    _recording?.pause();
    _mapController?.dispose();
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  /// Lets the position come in with the screen off: Android shows a
  /// notification for it, the iPhone a blue mark in the status bar.
  LocationSettings _recordingSettings() {
    if (Platform.isAndroid) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
        intervalDuration: const Duration(seconds: 2),
        // See LocationService.positionStream.
        forceLocationManager: true,
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: LocaleKeys.recording_notification_title.tr(),
          notificationText: LocaleKeys.recording_notification_text.tr(),
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    return AppleSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5,
      activityType: ActivityType.fitness,
      showBackgroundLocationIndicator: true,
    );
  }

  /// Follows the position; [recording] also works in the background. One
  /// switch at a time: the plugin ignores new settings until the old stream is
  /// closed.
  void _listen({bool recording = false}) =>
      _switching = _switching.then((_) => _switchStream(recording));

  Future<void> _switchStream(bool recording) async {
    await _positions?.cancel();
    _positions = null;
    if (!mounted || _closing || recording != _isRunning) return;
    final service = widget.locationService;
    final stream = recording
        ? service.positionStream(settings: _recordingSettings())
        : service.positionStream();
    _positions = stream.listen(_onPosition, onError: _onLocationError);
  }

  void _onPosition(Position position) {
    // Before setState: the route is saved even when nothing is drawn.
    _recording?.add(position);
    if (!mounted) return;
    setState(() {
      _currentPosition = LatLng(position.latitude, position.longitude);
    });
    if (_following) _follow();
  }

  void _onLocationError(Object error) {
    logError('Position stream failed', error: error, name: 'recording');
    // Before the start a missing permission is explained by the button.
    if (!_isRunning || !mounted) return;
    showErrorToast(LocaleKeys.record_failed.tr());
    _pause();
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

  Set<Marker> _markers(List<LatLng> route) {
    final icons = _icons;
    final me = icons?.me;
    final start = icons?.start;
    final position = _currentPosition;
    return {
      if (start != null && route.isNotEmpty)
        Marker(
          markerId: const MarkerId('start'),
          position: route.first,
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

  /// The map takes over the position stream as soon as this page closes, so it
  /// has to be free by then.
  Future<void> _close([int? id]) async {
    if (_closing) return;
    _closing = true;
    await _switching;
    await _positions?.cancel();
    _positions = null;
    if (mounted) Navigator.pop(context, id);
  }

  Future<void> _start() async {
    final problem = await widget.locationService.problem();
    if (!mounted) return;
    if (problem != null) {
      showErrorToast(switch (problem) {
        LocationServicesOff() => LocaleKeys.location_services_off.tr(),
        LocationDeniedForever() =>
          LocaleKeys.permissions_permanently_denied.tr(),
        _ => LocaleKeys.permissions_denied.tr(),
      });
      return;
    }
    if (Platform.isAndroid) {
      const MethodChannel(
        'memo_places/notifications',
      ).invokeMethod<void>('request').ignore();
    }
    final recording = await widget.store.start(widget.owner);
    if (!mounted) return;
    _recording = recording;
    _run();
  }

  /// Records from now on, after a start or a pause.
  void _run() {
    _recording!.resume();
    // Only refreshes the clock on the screen.
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    if (mounted) setState(() {});
    _listen(recording: true);
  }

  void _pause() {
    _recording!.pause();
    _ticker?.cancel();
    _ticker = null;
    setState(() {});
    _listen();
  }

  /// Going back from the form leaves the recording paused, so it can go on.
  Future<void> _finish() async {
    final recording = _recording!;
    if (_isRunning) _pause();
    final id = await Navigator.push<int>(
      context,
      MaterialPageRoute(builder: (_) => TrailForm.forRecording(recording)),
    );
    if (id == null || !mounted) return;
    recording.delete();
    await _close(id);
  }

  Future<void> _confirmDiscard() async {
    final scheme = Theme.of(context).colorScheme;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(LocaleKeys.record_discard_title.tr()),
        content: Text(LocaleKeys.record_discard_info.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(LocaleKeys.cancel.tr()),
          ),
          if (_recording?.canFinish ?? false)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(LocaleKeys.record_later.tr()),
            ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(LocaleKeys.record_discard.tr()),
          ),
        ],
      ),
    );
    if (discard == null || !mounted) return;
    discard ? _recording!.delete() : _recording!.pause();
    await _close();
  }

  Widget _status(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final quiet = textTheme.bodySmall!.copyWith(color: scheme.onSurfaceVariant);
    final recording = _recording;
    if (recording == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(LocaleKeys.record_trail.tr(), style: textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            LocaleKeys.record_hint.tr(),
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
            Icon(
              Icons.circle,
              size: 10,
              color: recording.isPaused
                  ? TerraColors.of(context).warning
                  : scheme.primary,
            ),
            const SizedBox(width: 8),
            Text(
              recording.isPaused
                  ? LocaleKeys.record_paused.tr()
                  : LocaleKeys.recording.tr(),
              style: textTheme.labelMedium,
            ),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            value(formatDuration(recording.elapsed), LocaleKeys.time.tr()),
            value(
              '${formatKm(context, recording.km)} km',
              LocaleKeys.distance_label.tr(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _actions() {
    final recording = _recording;
    Widget plain(String label, VoidCallback onPressed) => TextButton(
      style: TextButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      onPressed: onPressed,
      child: Text(label),
    );
    // Three buttons side by side need every pixel of a narrow phone.
    final tight = FilledButton.styleFrom(
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
    Widget half(IconData icon, String label, VoidCallback onPressed) =>
        Expanded(
          child: OutlinedButton.icon(
            style: tight,
            onPressed: onPressed,
            icon: Icon(icon),
            label: _fitted(label),
          ),
        );

    if (recording == null) {
      return Row(
        children: [
          plain(LocaleKeys.cancel.tr(), _close),
          const SizedBox(width: 4),
          Expanded(
            child: FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.play_arrow),
              label: Text(LocaleKeys.record_start.tr()),
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        if (recording.isPaused) ...[
          plain(LocaleKeys.record_discard.tr(), _confirmDiscard),
          const SizedBox(width: 4),
          half(Icons.play_arrow, LocaleKeys.record_resume.tr(), _run),
        ] else
          half(Icons.pause, LocaleKeys.record_pause.tr(), _pause),
        const SizedBox(width: 6),
        Expanded(
          child: FilledButton.icon(
            style: tight,
            onPressed: recording.canFinish ? _finish : null,
            icon: const Icon(Icons.stop),
            label: _fitted(LocaleKeys.record_finish.tr()),
          ),
        ),
      ],
    );
  }

  Widget _fitted(String label) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(label, maxLines: 1),
  );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    final start = _currentPosition;
    final route = _recording?.points ?? const <LatLng>[];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _recording == null ? _close() : _confirmDiscard();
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
                    markers: _markers(route),
                    polylines: {
                      if (route.length > 1)
                        Polyline(
                          polylineId: const PolylineId('recorded_trail'),
                          points: route,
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
