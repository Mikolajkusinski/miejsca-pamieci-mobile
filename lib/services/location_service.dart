import 'dart:io';

import 'package:geolocator/geolocator.dart';

/// Outcome of a location request — every case is explicit so screens can
/// render guidance instead of hanging on a Future.error.
sealed class LocationResult {
  const LocationResult();
}

class LocationOk extends LocationResult {
  final Position position;
  const LocationOk(this.position);
}

class LocationDenied extends LocationResult {
  const LocationDenied();
}

class LocationDeniedForever extends LocationResult {
  const LocationDeniedForever();
}

class LocationServicesOff extends LocationResult {
  const LocationServicesOff();
}

class LocationService {
  const LocationService();

  /// What keeps the app from reading the location, or null when nothing does.
  /// Asks for permission when it wasn't decided yet.
  Future<LocationResult?> problem() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const LocationServicesOff();
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return switch (permission) {
      LocationPermission.denied => const LocationDenied(),
      LocationPermission.deniedForever => const LocationDeniedForever(),
      _ => null,
    };
  }

  Future<LocationResult> getCurrent() async {
    if (await problem() case final problem?) return problem;
    try {
      return LocationOk(
        await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
          ),
        ),
      );
    } on LocationServiceDisabledException {
      // Android with Google's "Location Accuracy" refused: GPS still works.
      if (!Platform.isAndroid) return const LocationServicesOff();
      return LocationOk(
        await Geolocator.getCurrentPosition(
          locationSettings: AndroidSettings(
            accuracy: LocationAccuracy.high,
            forceLocationManager: true,
          ),
        ),
      );
    }
  }

  /// High-accuracy stream with a 5 m distance filter so GPS jitter while
  /// standing still doesn't spam updates.
  ///
  /// The plugin has one stream at a time: until the previous listener cancels,
  /// a new call gets the old stream and its [settings] are ignored.
  ///
  /// On Android the system's own source is used: Google's one asks to turn on
  /// "Location Accuracy" each time and gives nothing when the user refuses.
  Stream<Position> positionStream({LocationSettings? settings}) =>
      Geolocator.getPositionStream(
        locationSettings:
            settings ??
            (Platform.isAndroid
                ? AndroidSettings(
                    accuracy: LocationAccuracy.high,
                    distanceFilter: 5,
                    forceLocationManager: true,
                  )
                : const LocationSettings(
                    accuracy: LocationAccuracy.high,
                    distanceFilter: 5,
                  )),
      );

  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
