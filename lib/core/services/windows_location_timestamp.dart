import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';

Position normalizeWindowsLocationTimestamp(Position position) {
  final timestamp = position.timestamp.millisecondsSinceEpoch;
  if (timestamp < 946684800 || timestamp >= 4102444800) return position;
  return Position.fromMap({
    ...position.toJson(),
    'timestamp': timestamp * Duration.millisecondsPerSecond,
  });
}
