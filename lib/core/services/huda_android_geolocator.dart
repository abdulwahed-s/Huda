import 'package:flutter/services.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:huda/core/errors/location_failures.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

class HudaAndroidGeolocator extends GeolocatorPlatform {
  static const MethodChannel _channel = MethodChannel('com.aw.huda/location');
  static const EventChannel _updatesChannel = EventChannel(
    'com.aw.huda/location_updates',
  );

  @override
  Future<bool> isLocationServiceEnabled() async {
    final enabled = await _channel.invokeMethod<bool>(
      'isLocationServiceEnabled',
    );
    return enabled ?? false;
  }

  /// Android answered the last request without showing its dialog. Its status
  /// alone never says so (it stays "denied"), so the answer is kept until the
  /// user goes to the settings, where they can change it.
  bool _blocked = false;

  @override
  Future<LocationPermission> checkPermission() async {
    final permission = _mapPermission(
      await ph.Permission.locationWhenInUse.status,
    );
    return _blocked && permission == LocationPermission.denied
        ? LocationPermission.deniedForever
        : permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    final permission = _mapPermission(
      await ph.Permission.locationWhenInUse.request(),
    );
    _blocked = permission == LocationPermission.deniedForever;
    return permission;
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async {
    final map = await _channel.invokeMapMethod<String, dynamic>(
      'getLastKnownPosition',
    );
    return map == null ? null : _positionFromMap(map);
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    final map = await _channel.invokeMapMethod<String, dynamic>(
      'getCurrentPosition',
    );
    // No fix and no earlier one; services were already checked as on.
    if (map == null) throw const LocationUnavailableFailure();
    return _positionFromMap(map);
  }

  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) {
    final settings = locationSettings ?? const LocationSettings();
    return _updatesChannel
        .receiveBroadcastStream(<String, Object?>{
          'distanceFilter': settings.distanceFilter,
        })
        .map((event) {
          if (event is! Map) {
            throw const FormatException('Invalid Android location update');
          }
          return _positionFromMap(Map<String, dynamic>.from(event));
        });
  }

  @override
  Future<bool> openAppSettings() {
    _blocked = false;
    return ph.openAppSettings();
  }

  @override
  Future<bool> openLocationSettings() async {
    final opened = await _channel.invokeMethod<bool>('openLocationSettings');
    return opened ?? false;
  }

  LocationPermission _mapPermission(ph.PermissionStatus status) {
    switch (status) {
      case ph.PermissionStatus.granted:
      case ph.PermissionStatus.limited:
      case ph.PermissionStatus.provisional:
        return LocationPermission.whileInUse;
      case ph.PermissionStatus.permanentlyDenied:
      case ph.PermissionStatus.restricted:
        return LocationPermission.deniedForever;
      case ph.PermissionStatus.denied:
        return LocationPermission.denied;
    }
  }

  Position _positionFromMap(Map<String, dynamic> map) {
    double d(String key) => (map[key] as num?)?.toDouble() ?? 0.0;
    return Position(
      latitude: d('latitude'),
      longitude: d('longitude'),
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (map['timestamp'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
      accuracy: d('accuracy'),
      altitude: d('altitude'),
      altitudeAccuracy: d('altitudeAccuracy'),
      heading: d('heading'),
      headingAccuracy: d('headingAccuracy'),
      speed: d('speed'),
      speedAccuracy: d('speedAccuracy'),
    );
  }
}
