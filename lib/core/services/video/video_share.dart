import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:huda/core/services/video/windows_real_path.dart';

/// What saving a video to the gallery did. Only [saved] means the platform
/// confirmed it.
enum VideoSaveResult {
  saved,

  /// The user refused Photos (iOS) or storage (Android 7–9) access.
  denied,

  /// No gallery on this platform (Linux; Windows until its runner adds
  /// `saveVideo`).
  unavailable,

  /// The platform reported a failure (no space, MediaStore refused).
  failed,

  /// No answer from the platform: the file may or may not be there.
  unconfirmed,
}

/// Saving and sharing finished videos.
///
/// `saveVideo {path, name}` on the gallery channel (`com.aw.huda/gallery`,
/// the one "Save image" uses) copies the MP4 into:
/// - Android: MediaStore Video, `Movies/Huda` (Android 10+, no
///   permission; 7–9 asks for storage like images);
/// - iOS: Photos, with add-only access;
/// - macOS: Downloads, like images (`name 2.mp4` beside an existing one).
/// It returns `true` only once the platform confirmed the write.
abstract final class VideoShare {
  static const MethodChannel channel = MethodChannel('com.aw.huda/gallery');

  /// Saves every file in [paths] (parts in order). [name] is the base
  /// name without extension; parts get ` 1-3`, ` 2-3`… Stops at the first
  /// failure and reports it; [onSaved] gets each confirmed count.
  static Future<VideoSaveResult> save(
    List<String> paths, {
    required String name,
    void Function(int saved)? onSaved,
  }) async {
    for (var i = 0; i < paths.length; i++) {
      final partName = paths.length == 1
          ? name
          : '$name ${i + 1}-${paths.length}';
      final result = await _saveOne(paths[i], partName);
      if (result != VideoSaveResult.saved) return result;
      onSaved?.call(i + 1);
    }
    return VideoSaveResult.saved;
  }

  static Future<VideoSaveResult> _saveOne(String path, String name) async {
    if (!await File(path).exists()) return VideoSaveResult.failed;
    try {
      final ok = await channel
          .invokeMethod<bool>('saveVideo', {'path': path, 'name': name})
          // A whole-surah 1080p file is a few hundred MB to copy.
          .timeout(const Duration(minutes: 3));
      return ok == true ? VideoSaveResult.saved : VideoSaveResult.unconfirmed;
    } on MissingPluginException {
      return VideoSaveResult.unavailable;
    } on PlatformException catch (e) {
      return switch (e.code.toLowerCase()) {
        'permission_denied' => VideoSaveResult.denied,
        'not_implemented' || 'unsupported' => VideoSaveResult.unavailable,
        _ => VideoSaveResult.failed,
      };
    } on TimeoutException {
      return VideoSaveResult.unconfirmed;
    }
  }

  /// Plays one finished video in the system's player: AVKit's over Huda on
  /// iOS, the device's video app on Android (read access to this file
  /// only), the default app on the desktop. False when nothing could.
  static Future<bool> play(String path) async {
    if (!await File(path).exists()) return false;
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        return await channel.invokeMethod<bool>('playVideo', {'path': path}) ??
            false;
      }
      return await launchUrl(Uri.file(await windowsRealPath(path)));
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// The poster the render left beside its files.
  static String? _cover(List<String> paths) {
    if (paths.isEmpty) return null;
    final cover = File(p.join(p.dirname(paths.first), 'cover.png'));
    return cover.existsSync() ? cover.path : null;
  }

  /// Opens the system share sheet with every part together (WhatsApp and
  /// the others take several videos at once). [origin] anchors the iPad
  /// and macOS popover. On iOS and macOS it shows [subject] and the poster.
  static Future<ShareResult> share(
    List<String> paths, {
    String? subject,
    required Rect origin,
  }) async {
    if (Platform.isAndroid) {
      await channel.invokeMethod<void>('shareVideos', {
        'paths': paths,
        'subject': subject,
      });
      // Opening a chooser does not confirm delivery.
      return const ShareResult('', ShareResultStatus.unavailable);
    }
    if (Platform.isIOS || Platform.isMacOS) {
      final status = await channel.invokeMethod<String>('shareVideos', {
        'paths': paths,
        'subject': subject,
        'cover': _cover(paths),
        'origin': [origin.left, origin.top, origin.width, origin.height],
      });
      return ShareResult(
        '',
        status == 'success'
            ? ShareResultStatus.success
            : ShareResultStatus.dismissed,
      );
    }
    return SharePlus.instance.share(
      ShareParams(
        files: [for (final path in paths) XFile(path, mimeType: 'video/mp4')],
        subject: subject,
        sharePositionOrigin: origin,
      ),
    );
  }
}
