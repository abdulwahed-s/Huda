import 'dart:async';
import 'dart:convert';

import 'dart:io' show Process;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:huda/core/services/windows_notification_registration.dart';
import 'package:huda/core/services/video/windows_real_path.dart';
import 'package:huda/core/services/windows_prayer_notification_gateway.dart';

import 'video_surface.dart';

enum VideoOpenAction {
  open,

  share,

  save,

  folder,
}

class VideoBackground {
  VideoBackground({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(name);

  static const name = 'com.aw.huda/video_jobs';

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

  bool get _supported =>
      !kIsWeb &&
      switch (defaultTargetPlatform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.macOS ||
        TargetPlatform.windows => true,
        _ => false,
      };

  static bool get savesFromNotification =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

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

  Future<void> surface(VideoSurface surface) =>
      _call<void>('surface', surface.toMap());

  Future<void> dismissSurface(String job) =>
      _call<void>('dismissSurface', {'job': job});

  Future<bool> liveActivity(String job) async =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.iOS &&
      (await _call<bool>('liveActivity', {'job': job}) ?? false);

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
        await gateway.releasePendingSnapshot();
      }
      return true;
    } catch (e) {
      debugPrint('Video jobs: Windows toast failed: $e');
      return false;
    }
  }

  static String payload(String job, {VideoOpenAction? action}) => jsonEncode({
    'type': 'video_ready',
    'job': job,
    if (action != null && action != VideoOpenAction.open) 'action': action.name,
  });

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
