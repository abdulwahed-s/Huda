import 'dart:async';
import 'dart:convert';

import 'dart:io' show Process;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/services/windows_notification_registration.dart';
import 'package:huda/core/services/video/windows_real_path.dart';
import 'package:huda/core/services/windows_prayer_notification_gateway.dart';

import 'video_surface.dart';

/// A button on a video's notification or surface.
enum VideoOpenAction {
  /// The notification or surface itself.
  open,

  /// Share the video (Android, iOS, Windows, the Mac popover).
  share,

  /// Save it to the gallery (Android).
  save,

  /// Show it in File Explorer (Windows).
  folder,
}

/// The platform side of render jobs (`com.aw.huda/video_jobs`):
///
/// - **Android:** a `mediaProcessing` foreground service (Android 15+;
///   `shortService` on 14; untyped before) with an ongoing progress
///   notification and a Cancel action, on the "Video" channel. Native:
///   `android/.../video/VideoRenderService.kt`, `VideoJobsChannel.kt`.
/// - **iOS:** a background-task grace period while pausing, and local
///   notifications (`HudaVideoJobs.swift`).
/// - **macOS:** an App Nap exemption while rendering, and local
///   notifications (the same Swift file).
/// - **Windows:** no channel; the done toast goes through the prayer
///   notification worker (Dart only).
/// - **Linux:** nothing (video is hidden there).
///
/// Every call is best-effort: a missing channel or a platform error never
/// fails a render. Strings come from Dart so phase 4 can localise them.
///
/// Channel protocol (standard method codec):
/// - `begin {job, title, text, progress, cancel, channel}` → `bool`: starts
///   the Android service (must be called while Huda is in front) or the
///   macOS activity. `progress` is 0–1000, or −1 for indeterminate.
/// - `update {job, title, text, progress}` → null: refreshes the Android
///   notification.
/// - `end {job}` → null: stops the service/activity, removes the progress
///   notification.
/// - `notify {id, title, body, payload, channel}` → `"posted"`,
///   `"notAllowed"` or `"failed"`: a tappable notification whose tap opens
///   [payload] through `NotificationTaps`. Apple posts only when already
///   authorised; it never prompts.
/// - `dismiss {id}` → null.
/// - `backgroundTask {begin: bool}` → null (iOS grace period).
/// - `requestAuthorization {provisional: bool}` → `bool` (Apple; used by
///   the harness only, the app asks through `NotificationPermissions`).
/// Native → Dart: `cancelRequested {job}`, `timeout {job}` (Android service
/// allowance used up), `expiring` (iOS grace period ending).
///
/// System surfaces (phase 4c):
/// - `surface {job, stage, headline, subject, status, chip, progress,
///   segments, part, eta, cover, outputs, labels}` → null: one job as every
///   surface draws it ([VideoSurface.toMap]). Android: the ongoing
///   notification (Android 16 `ProgressStyle`, promoted to a Live Update
///   with a status-bar chip; the classic bar before). iOS: the Live
///   Activity (Lock Screen, Dynamic Island), or nothing while a
///   continued-processing task shows the system's own. macOS: the Dock
///   tile's bar and the menu-bar popover's row. Windows: the taskbar
///   button's progress (normal, paused, error).
/// - `dismissSurface {job}` → null: the result was shared or dismissed;
///   take down what still shows it (the ready Live Activity, popover row).
/// - `liveActivity {job}` → bool: iOS shows this job in a Live Activity
///   (so a paused or done banner would say it twice).
/// - `notify` also takes `cover` (a PNG path, shown where the platform
///   allows) and `actions` (`[{label, action}]`, Android buttons).
/// - Native → Dart: `open {job, action}` (a surface's Share or a tap),
///   `continued {running}` (iOS 26 continued processing started/ended).
class VideoBackground {
  VideoBackground({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(name);

  static const name = 'com.aw.huda/video_jobs';

  /// Notification ids: the progress notification, then done/failed ones
  /// (450 000 001…), clear of `NotificationIds`' ranges.
  static const progressId = 450000000;
  static int resultId(String job) =>
      450000001 + (job.hashCode & 0x7fffffff) % 9999;

  final MethodChannel _channel;

  void Function(String job)? onCancelRequested;
  void Function(String job)? onTimeout;
  void Function()? onExpiring;
  void Function(String job, VideoOpenAction? action)? onOpen;
  void Function(bool running)? onContinued;
  bool _listening = false;

  bool get _windows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Windows' runner has only the taskbar half of the channel (`begin`,
  /// `surface`, `end`); its notifications go through the toast worker.
  bool get _supported =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.macOS ||
        TargetPlatform.windows => true,
        _ => false,
      };

  /// The done notification offers Save (Android: the gallery is a tap
  /// away and needs no prompt on 10+).
  static bool get savesFromNotification =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// The done toast offers Open folder (Windows).
  static bool get opensFolderFromNotification =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  void listen() {
    if (_listening || !_supported) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      final args = call.arguments;
      final job = args is Map ? '${args['job']}' : '';
      switch (call.method) {
        case 'cancelRequested':
          onCancelRequested?.call(job);
        case 'timeout':
          onTimeout?.call(job);
        case 'expiring':
          onExpiring?.call();
        case 'open':
          onOpen?.call(job, actionNamed(args is Map ? args['action'] : null));
        case 'continued':
          onContinued?.call(args is Map && args['running'] == true);
      }
      return null;
    });
    // A Live Activity button that launched Huda before Dart listened.
    unawaited(() async {
      final pending = await _call<Object?>('pendingOpen');
      if (pending is Map && pending['job'] is String) {
        onOpen?.call(pending['job'] as String, actionNamed(pending['action']));
      }
    }());
  }

  static VideoOpenAction? actionNamed(Object? name) {
    for (final a in VideoOpenAction.values) {
      if (a.name == name) return a;
    }
    return null;
  }

  Future<T?> _call<T>(String method, [Map<String, Object?>? args]) async {
    if (!_supported) return null;
    try {
      return await _channel
          .invokeMethod<T>(method, args)
          .timeout(const Duration(seconds: 10));
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      debugPrint('Video jobs: $method failed: ${e.code} ${e.message}');
      return null;
    } on TimeoutException {
      debugPrint('Video jobs: $method timed out');
      return null;
    }
  }

  Future<bool> begin({
    required String job,
    required String title,
    required String text,
    required double? progress,
    required String cancelLabel,
    required String channelName,
  }) async =>
      await _call<bool>('begin', {
        'job': job,
        'title': title,
        'text': text,
        'progress': _permille(progress),
        'cancel': cancelLabel,
        'channel': channelName,
      }) ??
      false;

  Future<void> update({
    required String job,
    required String title,
    required String text,
    required double? progress,
  }) => _call<void>('update', {
    'job': job,
    'title': title,
    'text': text,
    'progress': _permille(progress),
  });

  Future<void> end(String job) => _call<void>('end', {'job': job});

  /// Posts a tappable notification. Returns whether it was posted.
  ///
  /// [cover] (a PNG) is shown where the platform allows: Android's large
  /// icon, an Apple attachment, the Windows toast's logo. [actions] are
  /// buttons (Android, Windows); each opens Huda with its action.
  Future<bool> notify({
    required int id,
    required String title,
    required String body,
    required String payload,
    required String channelName,
    String? cover,
    List<(String, VideoOpenAction)> actions = const [],
  }) async {
    if (_windows) {
      return _windowsToast(id, title, body, payload, cover, actions);
    }
    final job = jobOf(payload) ?? '';
    final outcome = await _call<String>('notify', {
      'id': id,
      'title': title,
      'body': body,
      'payload': payload,
      'channel': channelName,
      if (cover != null) 'cover': cover,
      'actions': [
        for (final (label, action) in actions)
          {
            'label': label,
            'action': action.name,
            'payload': VideoBackground.payload(job, action: action),
          },
      ],
    });
    return outcome == 'posted';
  }

  /// Shows [surface] on the platform's system surfaces (see the class
  /// comment). Throttling is the caller's.
  Future<void> surface(VideoSurface surface) =>
      _call<void>('surface', surface.toMap());

  /// Takes down what still shows [job] (the ready Live Activity, the
  /// popover row).
  Future<void> dismissSurface(String job) =>
      _call<void>('dismissSurface', {'job': job});

  /// Whether iOS shows [job] in a Live Activity right now.
  Future<bool> liveActivity(String job) async =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.iOS &&
      (await _call<bool>('liveActivity', {'job': job}) ?? false);

  /// Windows: File Explorer with [path] selected.
  Future<void> showInFolder(String path) async {
    if (!_windows) return;
    try {
      await Process.start('explorer.exe', [
        '/select,',
        await windowsRealPath(path),
      ]);
    } catch (e) {
      debugPrint('Video jobs: no Explorer: $e');
    }
  }

  Future<void> dismiss(int id) => _call<void>('dismiss', {'id': id});

  Future<void> backgroundTask({required bool begin}) =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
      ? _call<void>('backgroundTask', {'begin': begin})
      : Future.value();

  Future<bool> requestAuthorization({bool provisional = false}) async =>
      await _call<bool>('requestAuthorization', {'provisional': provisional}) ??
      false;

  static int _permille(double? progress) =>
      progress == null ? -1 : (progress.clamp(0.0, 1.0) * 1000).round();

  /// Windows: a toast two seconds from now on the prayer notification
  /// worker (which only schedules); its tap reaches `NotificationTaps`
  /// through the runner's toast activator.
  Future<bool> _windowsToast(
    int id,
    String title,
    String body,
    String payload,
    String? cover,
    List<(String, VideoOpenAction)> actions,
  ) async {
    final job = jobOf(payload) ?? '';
    try {
      await WindowsNotificationRegistration.shared.ensureRegistered();
      final gateway = WindowsPrayerNotificationGateway(protectNearDue: false);
      try {
        await gateway.initialize();
        await gateway.scheduleToast(
          id: id,
          instantUtc: DateTime.now().toUtc().add(const Duration(seconds: 2)),
          title: title,
          body: body,
          payload: payload,
          image: cover == null ? null : await windowsRealPath(cover),
          actions: [
            for (final (label, action) in actions)
              (label, VideoBackground.payload(job, action: action)),
          ],
        );
      } finally {
        // The snapshot holds the toast queue's lock. Kept, the prayer
        // companion could neither add toasts nor stop until Huda closes.
        await gateway.releasePendingSnapshot();
      }
      return true;
    } catch (e) {
      debugPrint('Video jobs: Windows toast failed: $e');
      return false;
    }
  }

  /// The payload a video notification carries; `NotificationTaps` hands it
  /// to [VideoRenderJobs.openFromNotification].
  static String payload(String job, {VideoOpenAction? action}) => jsonEncode({
    'type': 'video_ready',
    'job': job,
    if (action != null && action != VideoOpenAction.open) 'action': action.name,
  });

  /// The button in a video notification payload, or null for a plain tap.
  static VideoOpenAction? actionOf(String? payload) {
    if (payload == null || !payload.contains('video_ready')) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map && decoded['type'] == 'video_ready') {
        return actionNamed(decoded['action']);
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  /// The job id in a video notification payload, or null.
  static String? jobOf(String? payload) {
    if (payload == null || !payload.contains('video_ready')) return null;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map && decoded['type'] == 'video_ready') {
        return decoded['job']?.toString();
      }
    } on FormatException {
      return null;
    }
    return null;
  }
}
