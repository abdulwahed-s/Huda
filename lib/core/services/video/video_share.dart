import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:huda/core/services/video/windows_real_path.dart';

enum VideoSaveResult {
  saved,

  denied,

  unavailable,

  failed,

  unconfirmed,
}

abstract final class VideoShare {
  static const MethodChannel channel = MethodChannel('com.aw.huda/gallery');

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

  static String? _cover(List<String> paths) {
    if (paths.isEmpty) return null;
    final cover = File(p.join(p.dirname(paths.first), 'cover.png'));
    return cover.existsSync() ? cover.path : null;
  }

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
