import 'dart:async';

import 'package:flutter/services.dart';

import 'package:huda/core/cache/cache_helper.dart';
import 'package:huda/core/errors/location_failures.dart';
import 'package:huda/core/services/geolocator.dart';
import 'package:huda/core/services/service_locator.dart';
import 'package:huda/core/utils/platform_utils.dart';

const recentLocationAge = Duration(minutes: 10);

const locationFixTimeLimit = Duration(seconds: 30);

bool get deviceLocationSupported => !PlatformUtils.isLinux;

const windowsLocationAccessGrantedKey = 'windows_location_access_granted';

bool _windowsAccessKnownGranted() {
  if (!PlatformUtils.isWindows) return true;
  try {
    return getIt<CacheHelper>().getData(key: windowsLocationAccessGrantedKey) == true;
  } catch (_) {
    return false;
  }
}

Future<void> _rememberWindowsAccessGranted() async {
  if (!PlatformUtils.isWindows) return;
  try {
    await getIt<CacheHelper>().saveData(key: windowsLocationAccessGrantedKey, value: true);
  } catch (_) {}
}

Future<bool> canLocateWithoutAsking() async {
  if (!deviceLocationSupported) return false;
  if (!_windowsAccessKnownGranted()) return false;
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    final permission = await Geolocator.checkPermission();
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  } catch (_) {
    return false;
  }
}

Future<bool> openLocationSettingsIfOff() async {
  try {
    if (await Geolocator.isLocationServiceEnabled()) return true;
  } catch (_) {
  }
  await Geolocator.openLocationSettings();
  return false;
}

Future<Position> getCurrentLocation({
  Duration timeLimit = locationFixTimeLimit,
  DateTime Function() now = DateTime.now,
}) async {
  if (!deviceLocationSupported) throw const LocationNotSupportedFailure();

  var permission = await Geolocator.checkPermission();

  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      throw const LocationPermissionDeniedFailure();
    }
  }

  if (permission == LocationPermission.deniedForever) {
    throw const LocationPermissionPermanentlyDeniedFailure();
  }

  if (permission != LocationPermission.always &&
      permission != LocationPermission.whileInUse) {
    throw const LocationPermissionDeniedFailure();
  }

  await _rememberWindowsAccessGranted();

  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const LocationServiceDisabledFailure();
  }

  final recent = await _lastKnownPosition();
  if (recent != null &&
      now().difference(recent.timestamp) <= recentLocationAge) {
    return recent;
  }
  Future<Position> lastKnownOrFail() async {
    final last = recent ?? await _lastKnownPosition();
    if (last != null) return last;
    throw const LocationUnavailableFailure();
  }

  try {
    return await Geolocator.getCurrentPosition().timeout(timeLimit);
  } on TimeoutException {
    return lastKnownOrFail();
  } on LocationUnavailableFailure {
    return lastKnownOrFail();
  } on PlatformException catch (error) {
    if (error.code == 'UNAVAILABLE' || error.code == 'TIMEOUT') {
      return lastKnownOrFail();
    }
    rethrow;
  } on PermissionDeniedException {
    throw const LocationPermissionDeniedFailure();
  } on LocationServiceDisabledException {
    throw const LocationServiceDisabledFailure();
  }
}

Future<Position?> _lastKnownPosition() async {
  try {
    return await Geolocator.getLastKnownPosition();
  } catch (_) {
    return null;
  }
}

Future<Position?> getCurrentLocationForTravelValidation() async {
  if (!deviceLocationSupported) return null;
  if (!_windowsAccessKnownGranted()) return null;
  if (!await Geolocator.isLocationServiceEnabled()) return null;
  final permission = await Geolocator.checkPermission();
  if (permission != LocationPermission.always &&
      permission != LocationPermission.whileInUse) {
    return null;
  }
  try {
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 15),
      ),
    );
  } on PermissionDeniedException {
    return null;
  } on LocationServiceDisabledException {
    return null;
  }
}
