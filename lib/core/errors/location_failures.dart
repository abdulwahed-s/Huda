import 'package:flutter/services.dart';

abstract class LocationFailure implements Exception {
  final String message;
  const LocationFailure(this.message);
}

class LocationServiceDisabledFailure extends LocationFailure {
  const LocationServiceDisabledFailure()
    : super('Location services are disabled.');
}

class LocationPermissionDeniedFailure extends LocationFailure {
  const LocationPermissionDeniedFailure()
    : super('Location permissions are denied.');
}

class LocationPermissionPermanentlyDeniedFailure extends LocationFailure {
  const LocationPermissionPermanentlyDeniedFailure()
    : super('Location permissions are permanently denied.');
}

class LocationUnavailableFailure extends LocationFailure {
  const LocationUnavailableFailure()
    : super(
        'Your location could not be determined. '
        'Try again, or search for your city.',
      );

  @override
  String toString() => message;
}

class LocationNotSupportedFailure extends LocationFailure {
  const LocationNotSupportedFailure()
    : super('This device cannot share its location.');
}

enum PrayerLocationProblem {
  denied,

  blocked,

  servicesOff,

  noDeviceLocation,

  noFix,

  timeZone,

  placeInvalid,

  saveFailed,

  calculation,

  unknown;

  bool get canAsk => this == denied;

  bool get needsSettings => this == blocked || this == servicesOff;
}

PrayerLocationProblem prayerLocationProblemOf(Object error) {
  if (error is LocationServiceDisabledFailure) {
    return PrayerLocationProblem.servicesOff;
  }
  if (error is LocationPermissionDeniedFailure) {
    return PrayerLocationProblem.denied;
  }
  if (error is LocationPermissionPermanentlyDeniedFailure) {
    return PrayerLocationProblem.blocked;
  }
  if (error is LocationUnavailableFailure) return PrayerLocationProblem.noFix;
  if (error is LocationNotSupportedFailure) {
    return PrayerLocationProblem.noDeviceLocation;
  }
  if (error is MissingPluginException) {
    return PrayerLocationProblem.noDeviceLocation;
  }
  if (error is PlatformException) {
    return switch (error.code) {
      'UNAVAILABLE' || 'TIMEOUT' => PrayerLocationProblem.noFix,
      'PERMISSION_DENIED' => PrayerLocationProblem.denied,
      'LOCATION_SERVICES_DISABLED' => PrayerLocationProblem.servicesOff,
      _ => PrayerLocationProblem.unknown,
    };
  }
  return switch (error.toString()) {
    'Exception: Location services are disabled.' =>
      PrayerLocationProblem.servicesOff,
    'Exception: Location permissions are denied.' ||
    'Exception: Location permissions are denied' =>
      PrayerLocationProblem.denied,
    'Exception: Location permissions are permanently denied.' =>
      PrayerLocationProblem.blocked,
    _ => PrayerLocationProblem.unknown,
  };
}
