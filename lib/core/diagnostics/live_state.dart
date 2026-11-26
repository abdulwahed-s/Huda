import 'breadcrumbs.dart';

/// Where a launch came from (plan section 4.1 `runtime.launch_source`).
abstract final class LaunchSource {
  static const String launcher = 'launcher';
  static const String notificationTap = 'notification_tap';
  static const String widget = 'widget';
  static const String quickAction = 'quick_action';
  static const String deepLink = 'deep_link';
  static const String backgroundTask = 'background_task';
  static const String loginItem = 'login_item';
  static const String unknown = 'unknown';

  static const Set<String> all = {
    launcher,
    notificationTap,
    widget,
    quickAction,
    deepLink,
    backgroundTask,
    loginItem,
    unknown,
  };
}

/// Process-wide, in-memory facts the session file and the envelope's
/// `runtime` / `app_state` blocks are built from. Nothing here touches disk or
/// a platform channel, and everything is an enum, bool or int (or a route
/// name): that is what keeps `app_state` free of text a person typed.
abstract final class LiveState {
  static final Stopwatch _uptime = Stopwatch()..start();

  /// A launch source set later than this after process start is a breadcrumb
  /// only: it is a warm start (the app was already running).
  static const Duration launchWindow = Duration(seconds: 15);

  /// A session younger than this counts as the cold-start phase.
  static const Duration coldStartWindow = Duration(seconds: 15);

  static int get uptimeMs => _uptime.elapsedMilliseconds;

  static String? lifecycle;
  static bool lowMemory = false;
  static int memoryPressureCount = 0;
  static String? network;
  static String launchSource = LaunchSource.unknown;
  static bool _launchSourceSet = false;

  /// Names of the bootstrap `_guard` steps that are running now, in start
  /// order. Empty after boot.
  static final List<String> _bootPhases = <String>[];
  static final Map<String, Stopwatch> _bootClocks = <String, Stopwatch>{};

  /// Mushaf pack id -> last status name (`idle`, `downloading`, ...).
  static final Map<String, String> mushafPackStatus = <String, String>{};

  /// The root navigator's route stack (names only, never arguments).
  static final List<String> routeStack = <String>[];

  /// The topmost *page* name (dialogs and sheets don't replace it).
  static String? route;

  static void Function()? onRouteOrLifecycleChanged;

  static String? get bootPhase =>
      _bootPhases.isEmpty ? null : _bootPhases.join(',');

  static void bootPhaseStarted(String name) {
    _bootPhases.add(name);
    _bootClocks[name] = Stopwatch()..start();
    if (_bootPhases.length > 8) _bootPhases.removeAt(0);
  }

  /// Ends [name]'s phase; returns how long it ran in milliseconds.
  static int bootPhaseEnded(String name) {
    _bootPhases.remove(name);
    return _bootClocks.remove(name)?.elapsedMilliseconds ?? 0;
  }

  /// First writer wins, and only during the first seconds after process
  /// start. Later calls leave a breadcrumb at the call site and change
  /// nothing here.
  static bool noteLaunchSource(String source, {Duration? uptime}) {
    if (_launchSourceSet) return false;
    if (!LaunchSource.all.contains(source)) return false;
    if ((uptime ?? _uptime.elapsed) > launchWindow) return false;
    _launchSourceSet = true;
    launchSource = source;
    return true;
  }

  static void noteLifecycle(String state) {
    lifecycle = state;
    Breadcrumbs.add('lifecycle', state);
    try {
      onRouteOrLifecycleChanged?.call();
    } catch (_) {}
  }

  static void noteMemoryPressure() {
    lowMemory = true;
    memoryPressureCount += 1;
    Breadcrumbs.add('memory', 'memory pressure');
    try {
      onRouteOrLifecycleChanged?.call();
    } catch (_) {}
  }

  static void noteNetwork(String value) {
    if (network == value) return;
    network = value;
    Breadcrumbs.add('network', value);
  }

  static void noteMushafPack(String packId, String status) {
    if (mushafPackStatus[packId] == status) return;
    mushafPackStatus[packId] = status;
    Breadcrumbs.add('mushaf', '$packId $status');
  }

  static void setRoute(String? top, List<String> stack) {
    route = top;
    routeStack
      ..clear()
      ..addAll(stack.length > 10 ? stack.sublist(stack.length - 10) : stack);
    try {
      onRouteOrLifecycleChanged?.call();
    } catch (_) {}
  }

  static void resetForTest() {
    lifecycle = null;
    lowMemory = false;
    memoryPressureCount = 0;
    network = null;
    launchSource = LaunchSource.unknown;
    _launchSourceSet = false;
    _bootPhases.clear();
    _bootClocks.clear();
    mushafPackStatus.clear();
    routeStack.clear();
    route = null;
    onRouteOrLifecycleChanged = null;
  }
}

/// `scheme://host/path` of [uri]: query, fragment, user info and port are
/// dropped, so a token or an id in them never reaches a breadcrumb.
String linkLabel(Uri? uri) {
  if (uri == null) return '(none)';
  final scheme = uri.scheme.isEmpty ? '(no scheme)' : uri.scheme.toLowerCase();
  final host = uri.host;
  var path = uri.path;
  if (path.length > 60) path = path.substring(0, 60);
  return '$scheme://$host$path';
}

/// `boot_<name>` in snake_case: `JustAudioBackground` -> `boot_just_audio_background`,
/// `Mushaf pack` -> `boot_mushaf_pack`.
String bootReason(String stepName) {
  final spaced = stepName.replaceAllMapped(
    RegExp(r'([a-z0-9])([A-Z])'),
    (m) => '${m[1]}_${m[2]}',
  );
  final snake = spaced
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return 'boot_$snake';
}
