import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/Objects/category.dart';
import 'package:memo_places_mobile/Objects/short_place.dart';
import 'package:memo_places_mobile/Objects/short_trail.dart';
import 'package:memo_places_mobile/Objects/user.dart';
import 'package:memo_places_mobile/contact_us_form.dart';
import 'package:memo_places_mobile/faq_page.dart';
import 'package:memo_places_mobile/forum/forum_page.dart';
import 'package:memo_places_mobile/forum/forum_place_page.dart';
import 'package:memo_places_mobile/internet_checker.dart';
import 'package:memo_places_mobile/map/clusters.dart';
import 'package:memo_places_mobile/map/filters_sheet.dart';
import 'package:memo_places_mobile/map/map_filters.dart';
import 'package:memo_places_mobile/map/map_islands.dart';
import 'package:memo_places_mobile/map/map_menus.dart';
import 'package:memo_places_mobile/map/map_projection.dart';
import 'package:memo_places_mobile/map/map_selection.dart';
import 'package:memo_places_mobile/map/marker_icons.dart';
import 'package:memo_places_mobile/map/memory_sheet.dart';
import 'package:memo_places_mobile/map/pick_place_page.dart';
import 'package:memo_places_mobile/map/recovery_dialog.dart';
import 'package:memo_places_mobile/map/search_results.dart';
import 'package:memo_places_mobile/map/terra_map.dart';
import 'package:memo_places_mobile/map/welcome_card.dart';
import 'package:memo_places_mobile/place_form.dart';
import 'package:memo_places_mobile/profile.dart';
import 'package:memo_places_mobile/services/account_repository.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/app_language.dart';
import 'package:memo_places_mobile/services/catalog_repository.dart';
import 'package:memo_places_mobile/services/data_service.dart';
import 'package:memo_places_mobile/services/location_service.dart';
import 'package:memo_places_mobile/services/log.dart';
import 'package:memo_places_mobile/services/offline_sync_service.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:memo_places_mobile/services/session_store.dart';
import 'package:memo_places_mobile/services/trail_recording.dart';
import 'package:memo_places_mobile/services/trails_repository.dart';
import 'package:memo_places_mobile/shared/glass.dart';
import 'package:memo_places_mobile/shared/sync_toast.dart';
import 'package:memo_places_mobile/sign_in_or_sign_up_page.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/trail_form.dart';
import 'package:memo_places_mobile/trail_record_page.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The home experience: a full-bleed map with floating controls. Every other
/// surface (search, profile, details) is an overlay or sheet on top of it.
class MapShell extends StatefulWidget {
  final LocationService locationService;
  final RecordingStore recordingStore;

  /// First launch: an introduction covers the map.
  final bool showWelcome;

  /// Tests substitute the platform-view map with a plain widget.
  final Widget? mapOverride;

  const MapShell({
    super.key,
    this.locationService = const LocationService(),
    this.recordingStore = const RecordingStore(),
    this.showWelcome = false,
    this.mapOverride,
  });

  @override
  State<MapShell> createState() => _MapShellState();
}

enum _Menu { settings, add }

class _MapShellState extends State<MapShell> {
  GoogleMapController? _mapController;
  CameraPosition _camera = const CameraPosition(
    target: defaultCenter,
    zoom: defaultZoom,
  );

  Session? _session;
  List<ShortPlace> _places = [];
  List<ShortTrail> _trails = [];
  Catalogs _catalogs = const Catalogs();
  MapFilters _filters = const MapFilters();
  MapSelection? _selection;

  /// The selected trail in full, once its details are loaded.
  ({int trail, List<LatLng> points})? _route;
  bool _loadFailed = false;

  late bool _welcome = widget.showWelcome;
  _Menu? _menu;

  MarkerIcons? _icons;
  Set<Marker> _placeMarkers = {};
  int _markersVersion = 0;

  LatLng? _position;
  LocationResult? _locationResult;
  StreamSubscription<Position>? _positionSubscription;

  /// The recorder has the plugin's only position stream now.
  bool _recorderOpen = false;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final GlobalKey _topKey = GlobalKey();

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
    _startSession();
    // The system permission dialog would cover the introduction.
    if (!_welcome) _resolveLocation();
    _loadMapData();
    _watchConnectivity();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_icons?.scheme.brightness == Theme.of(context).brightness) return;
    _icons = MarkerIcons(context);
    _updateMarkers();
  }

  /// Offline is a banner on the map now, not a separate page — the app
  /// stays usable and data reloads once the connection returns.
  void _watchConnectivity() {
    const onlineKinds = {
      ConnectivityResult.wifi,
      ConnectivityResult.mobile,
      ConnectivityResult.ethernet,
      ConnectivityResult.vpn,
    };
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      results,
    ) {
      if (!mounted) return;
      final nowOffline = !results.any(onlineKinds.contains);
      if (nowOffline == _offline) return;
      setState(() => _offline = nowOffline);
      if (nowOffline) return;
      _syncOfflinePlaces();
      if (_loadFailed || _places.isEmpty) _loadMapData();
    });
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _connectivitySubscription?.cancel();
    _mapController?.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _startSession() async {
    await _loadSession();
    if (!mounted || _session == null) return;
    _syncCatalogData();
    _syncOfflinePlaces();
    // The server can answer late, when the user is already recording again.
    if (_welcome || ModalRoute.of(context)?.isCurrent == false) return;
    _offerRecovery();
  }

  Future<void> _loadSession() async {
    final store = context.read<SessionStore>();
    final accounts = context.read<AccountRepository>();
    final session = await store.load();
    if (!mounted) return;
    setState(() => _session = session);
    if (session == null) return;
    try {
      // The stored user can outlive the sign-in, e.g. after a reinstall on an
      // iPhone. The server knows, and also has the current name.
      final account = await accounts.me();
      final user = session.user;
      final username = account.username.isEmpty
          ? user.username
          : account.username;
      if (username == user.username && account.id == user.id) return;
      // Signed out while the server was answering: don't bring the user back.
      final current = await store.load();
      if (!mounted || current?.user.email != user.email) return;
      final updated = Session(
        user: User(id: account.id, username: username, email: user.email),
      );
      await store.save(updated);
      if (mounted) setState(() => _session = updated);
    } on ApiException catch (error) {
      if (error.statusCode != 401) return;
      showInfoToast(error.message);
      if (!mounted) return;
      setState(() {
        _session = null;
        if (_menu == _Menu.add) _menu = null;
      });
    }
  }

  Future<void> _syncOfflinePlaces() async {
    final session = _session;
    if (session == null) return;
    final report = await context.read<OfflineSyncService>().syncPlaces(
      session.user.email,
    );
    showSyncToast(report);
    if (mounted && report.succeeded > 0) _loadMapData();
  }

  /// Caches types/sortofs/periods for offline forms; failures are non-fatal
  /// (the previously cached catalogs stay in place).
  Future<void> _syncCatalogData() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      if (!mounted) return;
      final List<Category> types = await fetchTypes(context);
      await prefs.setString(
        'types',
        jsonEncode([for (final t in types) t.toJson()]),
      );
      if (!mounted) return;
      final List<Category> periods = await fetchPeriods(context);
      await prefs.setString(
        'periods',
        jsonEncode([for (final p in periods) p.toJson()]),
      );
      if (!mounted) return;
      final List<Category> sortofs = await fetchSortof(context);
      await prefs.setString(
        'sortofs',
        jsonEncode([for (final s in sortofs) s.toJson()]),
      );
    } on ApiException {
      // Offline or backend unavailable — keep the cached catalogs.
    }
  }

  Future<void> _loadMapData() async {
    setState(() => _loadFailed = false);
    final placesRepository = context.read<PlacesRepository>();
    final trailsRepository = context.read<TrailsRepository>();
    final catalog = context.read<CatalogRepository>();
    try {
      final (places, trails, types, sortofs, periods) = await (
        placesRepository.getAll(),
        trailsRepository.getAll(),
        catalog.getTypes(),
        catalog.getSortofs(),
        catalog.getPeriods(),
      ).wait;
      if (!mounted) return;
      setState(() {
        _places = places;
        _trails = trails;
        _catalogs = Catalogs(types: types, sortofs: sortofs, periods: periods);
        _selection = _current(_selection);
      });
      _updateMarkers();
    } on Object catch (error) {
      // `.wait` throws a ParallelWaitError, which is an Error.
      logError('Map data failed to load', error: error, name: 'map');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  /// [selection] as just loaded, or null when the entry is gone. A new object,
  /// so that an open sheet loads its details again.
  MapSelection? _current(MapSelection? selection) {
    switch (selection) {
      case null:
        return null;
      case SelectedPlace(:final place):
        final now = _places.where((other) => other.id == place.id).firstOrNull;
        return now == null ? null : SelectedPlace(now);
      case SelectedTrail(:final trail):
        final now = _trails.where((other) => other.id == trail.id).firstOrNull;
        return now == null ? null : SelectedTrail(now);
    }
  }

  Future<void> _resolveLocation() async {
    final result = await widget.locationService.getCurrent();
    if (!mounted) return;
    setState(() {
      _locationResult = result;
      if (result is LocationOk) {
        _position = LatLng(result.position.latitude, result.position.longitude);
      }
    });
    if (result is LocationOk) _followPosition();
  }

  void _followPosition() {
    // The first fix can arrive when the recorder is already open.
    if (_recorderOpen) return;
    _positionSubscription ??= widget.locationService.positionStream().listen(
      (position) {
        if (!mounted) return;
        setState(() {
          _position = LatLng(position.latitude, position.longitude);
        });
      },
      // Location switched off meanwhile: the dot stays where it was.
      onError: (Object error) =>
          logError('Position stream failed', error: error, name: 'map'),
    );
  }

  Future<void> _locate() async {
    if (_position == null) await _resolveLocation();
    final position = _position;
    if (position == null) return;
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(position, math.max(_camera.zoom, pointZoom)),
    );
  }

  int? get _selectedPlaceId => switch (_selection) {
    SelectedPlace(:final place) => place.id,
    _ => null,
  };

  int? get _selectedTrailId => switch (_selection) {
    SelectedTrail(:final trail) => trail.id,
    _ => null,
  };

  /// Rebuilds pins and clusters. Their bitmaps are drawn on demand, so the old
  /// markers stay until the new ones are ready.
  Future<void> _updateMarkers() async {
    final version = ++_markersVersion;
    final icons = _icons;
    if (icons == null) return;
    final selectedId = _selectedPlaceId;
    final zoom = _camera.zoom.floor();
    final items = clusterPlaces([
      for (final place in _places)
        if (place.id != selectedId && _filters.matchesPlace(place)) place,
    ], zoom);

    await icons.loadPins();
    await icons.loadDots();
    for (final item in items) {
      if (item is ClusterItem) {
        await icons.loadCluster(item.count, verified: item.hasVerified);
      }
    }
    if (!mounted || version != _markersVersion) return;

    Marker pin(ShortPlace place, {bool selected = false}) => Marker(
      markerId: MarkerId('place_${place.id}'),
      position: LatLng(place.lat, place.lng),
      icon: icons.pin(
        verified: place.moderation.isVerified,
        selected: selected,
      )!,
      anchor: const Offset(0.5, 1),
      zIndexInt: selected ? 3 : 1,
      consumeTapEvents: true,
      onTap: () => _select(SelectedPlace(place)),
    );
    setState(() {
      _placeMarkers = {
        for (final item in items)
          switch (item) {
            PlaceItem(:final place) => pin(place),
            ClusterItem() => Marker(
              markerId: MarkerId(
                'cluster_${item.places.first.id}_${item.count}',
              ),
              position: item.position,
              icon: icons.cluster(item.count, verified: item.hasVerified)!,
              anchor: const Offset(0.5, 0.5),
              zIndexInt: 2,
              consumeTapEvents: true,
              onTap: () => _mapController?.animateCamera(
                CameraUpdate.newLatLngZoom(
                  item.position,
                  item.expansionZoom(zoom).toDouble(),
                ),
              ),
            ),
          },
        // Stays visible even when the filters would hide it.
        if (_selection case SelectedPlace(:final place))
          pin(place, selected: true),
      };
    });
  }

  Set<Marker> _markers() {
    final me = _icons?.me;
    final position = _position;
    return {
      ..._placeMarkers,
      if (me != null && position != null)
        Marker(
          markerId: const MarkerId('user_location'),
          position: position,
          icon: me,
          anchor: const Offset(0.5, 0.5),
        ),
    };
  }

  Set<Polyline> _polylines(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final terra = TerraColors.of(context);
    return {
      for (final trail in _trails)
        if (trail.coordinates.isNotEmpty &&
            (trail.id == _selectedTrailId || _filters.matchesTrail(trail)))
          _polyline(
            trail,
            trail.moderation.isVerified ? scheme.primary : terra.unverified,
            selected: trail.id == _selectedTrailId,
          ),
    };
  }

  Polyline _polyline(ShortTrail trail, Color color, {required bool selected}) =>
      Polyline(
        polylineId: PolylineId('trail_${trail.id}'),
        points: _route?.trail == trail.id ? _route!.points : trail.coordinates,
        width: selected ? 7 : 4,
        color: color.withValues(alpha: selected ? 0.75 : 0.55),
        zIndex: selected ? 1 : 0,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
        consumeTapEvents: true,
        onTap: () => _select(SelectedTrail(trail)),
      );

  void _onCameraMove(CameraPosition camera) {
    final regroup = camera.zoom.floor() != _camera.zoom.floor();
    _camera = camera;
    if (regroup) _updateMarkers();
  }

  /// Bottom edge of the search island.
  double get _topBottom {
    final box = _topKey.currentContext?.findRenderObject() as RenderBox?;
    return box == null
        ? 0
        : box.localToGlobal(Offset.zero).dy + box.size.height;
  }

  /// [zoomIn] brings a place found by name close; one tapped on the map stays
  /// at the current zoom.
  void _select(MapSelection selection, {bool zoomIn = false}) {
    _searchFocus.unfocus();
    _searchController.clear();
    setState(() {
      _selection = selection;
      _route = null;
      _menu = null;
    });
    _updateMarkers();
    if (selection.points.isEmpty) return;

    final size = MediaQuery.sizeOf(context);
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom;
    final top = _topBottom;
    final sheetTop = size.height - (size.height - top) * MemorySheet.openSize;
    final isPlace = selection is SelectedPlace;
    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        cameraShowing(
          selection.points,
          // The tip of a pin marks the place, so the pin itself needs room above.
          free: Rect.fromLTRB(
            40,
            top + (isPlace ? 60 : 24),
            size.width - 40,
            sheetTop - 24,
          ),
          anchor: Offset(size.width / 2, (size.height - bottomPadding) / 2),
          maxZoom: !isPlace
              ? 16
              : zoomIn
              ? math.max(_camera.zoom, pointZoom)
              : _camera.zoom,
        ),
      ),
    );
  }

  void _clearSelection() {
    if (_selection == null) return;
    setState(() {
      _selection = null;
      _route = null;
    });
    _updateMarkers();
  }

  void _onMapTap(LatLng _) {
    _searchFocus.unfocus();
    _clearSelection();
  }

  List<MapSelection> get _searchResults {
    final query = _searchController.text;
    return [
      for (final place in _places)
        if (_filters.matchesPlace(place, query)) SelectedPlace(place),
      for (final trail in _trails)
        if (_filters.matchesTrail(trail, query)) SelectedTrail(trail),
    ];
  }

  void _openFilters() {
    _searchFocus.unfocus();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FiltersSheet(
        initial: _filters,
        catalogs: _catalogs,
        count: (filters) =>
            _places.where(filters.matchesPlace).length +
            _trails.where(filters.matchesTrail).length,
        onChanged: (filters) {
          setState(() => _filters = filters);
          _updateMarkers();
        },
      ),
    );
  }

  void _toggleMenu(_Menu menu) {
    _searchFocus.unfocus();
    setState(() => _menu = _menu == menu ? null : menu);
  }

  Future<T?> _open<T>(Widget page, {RouteSettings? settings}) {
    setState(() => _menu = null);
    return Navigator.push<T>(
      context,
      MaterialPageRoute(settings: settings, builder: (_) => page),
    );
  }

  /// Shows what changed on another screen, and one entry when asked to.
  Future<void> _reload([MapSelection? Function()? select]) async {
    if (!mounted) return;
    await _loadMapData();
    final selection = select?.call();
    if (mounted && selection != null) _select(selection, zoomIn: true);
  }

  Future<void> _openAccount() async {
    final session = _session;
    if (session == null) {
      await _open<void>(const SignInOrSingUpPage());
      return;
    }
    final selection = await _open<MapSelection>(Profile(session.user));
    if (!mounted) return;
    _loadSession();
    await _reload(() => selection);
  }

  /// The forum, or the conversations about one place. They can end with a
  /// place to show on the map.
  Future<void> _openForum([int? placeId]) async {
    final guest = _session == null;
    final id = await _open<int>(
      placeId == null ? const ForumPage() : ForumPlacePage(placeId),
      settings: const RouteSettings(name: keptAfterSignIn),
    );
    if (!mounted) return;
    if (!guest) {
      _loadSession();
      if (id != null) await _selectPlace(id);
      return;
    }
    // Signed in meanwhile: their own places appear on the map.
    await _startSession();
    if (mounted && _session != null) await _loadMapData();
    if (mounted && id != null) await _selectPlace(id);
  }

  Future<void> _selectPlace(int id) async {
    MapSelection? find() {
      final place = _places.where((place) => place.id == id).firstOrNull;
      return place == null ? null : SelectedPlace(place);
    }

    final known = find();
    if (known != null) return _select(known, zoomIn: true);
    await _reload(find);
    if (!mounted || _loadFailed || find() != null) return;
    // The list leaves out places whose edit waits for a moderator. Their
    // author and moderators can still open them; for others it isn't there.
    try {
      final place = ShortPlace.of(
        await context.read<PlacesRepository>().getById(id),
      );
      if (!mounted) return;
      setState(() => _places = [..._places, place]);
      _select(SelectedPlace(place), zoomIn: true);
    } on ApiException catch (error) {
      showErrorToast(
        error.statusCode == 404
            ? LocaleKeys.place_not_on_map.tr()
            : error.message,
      );
    }
  }

  void _add() => _session == null ? _openAccount() : _toggleMenu(_Menu.add);

  Future<void> _addPlace() async {
    final position = _position;
    final camera = _camera.zoom >= pointZoom || position == null
        ? _camera
        : CameraPosition(target: position, zoom: pickZoom);
    final picked = await _open<LatLng>(
      PickPlacePage(
        initialCamera: camera,
        userPosition: position,
        locationService: widget.locationService,
      ),
    );
    if (picked == null || !mounted) return;
    final id = await _open<int>(PlaceForm(picked));
    if (id == null) return;
    await _reload(() {
      final added = _places.where((place) => place.id == id).firstOrNull;
      return added == null ? null : SelectedPlace(added);
    });
  }

  Future<void> _showTrail(int? id) async {
    if (id == null) return;
    await _reload(() {
      final added = _trails.where((trail) => trail.id == id).firstOrNull;
      return added == null ? null : SelectedTrail(added);
    });
  }

  Future<void> _recordTrail([TrailRecording? unfinished]) async {
    final owner = _session?.user.email;
    // The sign-in can end while a menu or a dialog is open.
    if (owner == null) return _openAccount();
    if (unfinished == null && await _offerRecovery()) return;
    if (!mounted) return;
    // The location plugin has one stream at a time; the recorder needs its own.
    _recorderOpen = true;
    final following = _positionSubscription;
    _positionSubscription = null;
    await following?.cancel();
    if (!mounted) return;
    final id = await _open<int>(
      TrailRecordPage(
        owner: owner,
        startLocation: _position,
        unfinished: unfinished,
        locationService: widget.locationService,
        store: widget.recordingStore,
      ),
    );
    if (!mounted) return;
    _recorderOpen = false;
    if (following != null || _locationResult is LocationOk) _followPosition();
    await _showTrail(id);
  }

  /// Asks what to do with a recording the user didn't finish. Returns true when
  /// there was one.
  Future<bool> _offerRecovery() async {
    final owner = _session?.user.email;
    if (owner == null) return false;
    final recording = await widget.recordingStore.load(owner);
    if (recording == null || !mounted) return false;
    setState(() => _menu = null);
    final choice = await showRecoveryDialog(context, recording);
    switch (choice) {
      case Recovery.resume:
        if (mounted) await _recordTrail(recording);
      case Recovery.finish:
        if (!mounted) break;
        if (_session == null) {
          await _openAccount();
          break;
        }
        final id = await _open<int>(TrailForm.forRecording(recording));
        if (id == null) break;
        recording.delete();
        await _showTrail(id);
      case Recovery.discard:
        recording.delete();
      case null:
        break;
    }
    return true;
  }

  Future<void> _closeWelcome() async {
    setState(() => _welcome = false);
    _resolveLocation();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('welcomePageDisplayed', true);
  }

  Future<void> _signInFromWelcome() async {
    await _closeWelcome();
    if (mounted) _openAccount();
  }

  Widget? _locationExplainer() {
    final String message;
    VoidCallback? settingsAction;
    switch (_locationResult) {
      case LocationDenied():
        message = LocaleKeys.permissions_denied.tr();
      case LocationDeniedForever():
        message = LocaleKeys.permissions_permanently_denied.tr();
        settingsAction = () => widget.locationService.openAppSettings();
      case LocationServicesOff():
        message = LocaleKeys.location_services_off.tr();
        settingsAction = () => widget.locationService.openLocationSettings();
      case LocationOk():
      case null:
        return null;
    }
    return _notice(
      icon: Icons.location_off_outlined,
      message: message,
      onClose: () => setState(() => _locationResult = null),
      actions: [
        TextButton(
          onPressed: _resolveLocation,
          child: Text(LocaleKeys.refresh.tr()),
        ),
        if (settingsAction != null)
          TextButton(
            onPressed: settingsAction,
            child: Text(LocaleKeys.open_settings.tr()),
          ),
      ],
    );
  }

  Widget _notice({
    required IconData icon,
    required String message,
    required List<Widget> actions,
    VoidCallback? onClose,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Glass(
      alpha: 0.95,
      borderRadius: Glass.panel,
      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(message),
                ),
              ),
              if (onClose != null)
                IconButton(
                  tooltip: LocaleKeys.close.tr(),
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          Wrap(alignment: WrapAlignment.end, children: actions),
        ],
      ),
    ),
  );

  List<Widget> _notices() => [
    if (_offline)
      _notice(
        icon: Icons.wifi_off,
        message: LocaleKeys.no_connection_error.tr(),
        actions: [
          TextButton(
            onPressed: _loadMapData,
            child: Text(LocaleKeys.refresh.tr()),
          ),
        ],
      )
    else if (_loadFailed)
      _notice(
        icon: Icons.cloud_off,
        message: LocaleKeys.map_load_failed.tr(),
        actions: [
          TextButton(
            onPressed: _loadMapData,
            child: Text(LocaleKeys.refresh.tr()),
          ),
        ],
      ),
    ?_locationExplainer(),
  ];

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    final safeTop = MediaQuery.viewPaddingOf(context).top;
    final selection = _selection;
    final searching = _searchController.text.trim().isNotEmpty;
    final username = _session?.user.username ?? '';

    return PopScope(
      canPop: _menu == null && selection == null && !searching,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_menu != null) {
          setState(() => _menu = null);
        } else if (searching) {
          _searchController.clear();
        } else {
          _clearSelection();
        }
      },
      child: MapScaffold(
        children: [
          Positioned.fill(
            child:
                widget.mapOverride ??
                TerraMap(
                  onMapCreated: (controller) => _mapController = controller,
                  initialCameraPosition: _camera,
                  markers: _markers(),
                  polylines: _polylines(context),
                  padding: EdgeInsets.only(bottom: bottom),
                  onTap: _onMapTap,
                  onCameraMove: _onCameraMove,
                ),
          ),
          if (_welcome)
            Positioned.fill(
              child: WelcomeCard(
                onMap: _closeWelcome,
                onSignIn: _signInFromWelcome,
              ),
            )
          else ...[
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
              child: Center(child: AddPill(onPressed: _add)),
            ),
            if (selection != null)
              Positioned.fill(
                top: safeTop + 8 + 2 * islandHeight + 2 * 12,
                child: MemorySheet(
                  key: ObjectKey(selection),
                  selection: selection,
                  userPosition: _position,
                  onClose: _clearSelection,
                  onRoute: (points) {
                    if (selection case SelectedTrail(:final trail)) {
                      setState(
                        () => _route = (trail: trail.id, points: points),
                      );
                    }
                  },
                  onForum: switch (selection) {
                    SelectedPlace(:final place) => () => _openForum(place.id),
                    SelectedTrail() => null,
                  },
                ),
              ),
            Positioned.fill(
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    islandInset,
                    8,
                    islandInset,
                    math.max(bottom, MediaQuery.viewInsetsOf(context).bottom) +
                        12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        key: _topKey,
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const BrandIsland(),
                              const SizedBox(width: 8),
                              Flexible(
                                child: NavIsland(
                                  userInitial: username.isEmpty
                                      ? null
                                      : username[0],
                                  onMenu: () => _toggleMenu(_Menu.settings),
                                  onForum: _openForum,
                                  onAccount: _openAccount,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SearchIsland(
                            controller: _searchController,
                            focusNode: _searchFocus,
                            activeFilters: _filters.activeCount,
                            onFilters: _openFilters,
                          ),
                        ],
                      ),
                      if (searching)
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: SearchResults(
                              query: _searchController.text,
                              results: _searchResults,
                              catalogs: _catalogs,
                              onSelected: (item) => _select(item, zoomIn: true),
                            ),
                          ),
                        )
                      else if (selection == null)
                        ..._notices(),
                    ],
                  ),
                ),
              ),
            ),
            if (_menu != null)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _menu = null),
                ),
              ),
            if (_menu == _Menu.settings)
              Positioned(
                top: safeTop + 8 + islandHeight + 8,
                right: islandInset,
                width: 264,
                bottom: bottom + 12,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: SettingsMenu(
                    onLanguage: (locale) => changeAppLanguage(context, locale),
                    onFaq: () => _open<void>(const FaqPage()),
                    onContact: () => _open<void>(const ContactUsForm()),
                  ),
                ),
              ),
            if (_menu == _Menu.add)
              Positioned(
                left: islandInset,
                right: islandInset,
                bottom: bottom + actionBottom + AddPill.height + 8,
                child: Center(
                  child: AddMenu(onPlace: _addPlace, onTrail: _recordTrail),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
