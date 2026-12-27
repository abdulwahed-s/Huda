import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract final class ShareImageSaver {
  static const MethodChannel channel = MethodChannel('com.aw.huda/gallery');

  static Future<({bool copy, bool wallpaper})> capabilities() async {
    try {
      final flags = await channel.invokeMapMethod<String, bool>('capabilities');
      return (
        copy: flags?['copyImage'] == true,
        wallpaper: defaultTargetPlatform == TargetPlatform.android &&
            flags?['setWallpaper'] == true,
      );
    } catch (_) {
      return (copy: false, wallpaper: false);
    }
  }

  static Future<String?> copy(Uint8List png) async =>
      (await _write('copyImage', {'bytes': png})).error;

  static Size? _size(Object? value) {
    if (value case {'width': int width, 'height': int height}) {
      if (width > 0 && height > 0 && width * height <= 32000000) {
        return Size(width.toDouble(), height.toDouble());
      }
    }
    return null;
  }

  static Future<Size?> displaySize() async {
    try {
      return _size(await channel.invokeMethod<Object>('displaySize')
          .timeout(const Duration(seconds: 5)));
    } catch (_) {
      return null;
    }
  }

  static Future<({String? error, Size? display})> wallpaper(
    Uint8List png, WallpaperTarget target, Size display, Color ground,
  ) => _write('setWallpaper', {
    'bytes': png,
    'which': target.flag,
    'width': display.width.round(),
    'height': display.height.round(),
    'ground': ground.toARGB32(),
  });

  // Only a positive acknowledgement is success. A lost reply may follow
  // a successful write, so don't claim the platform rejected it.
  static Future<({String? error, Size? display})> _write(
    String method, Map<String, Object> args,
  ) async {
    try {
      final ok = await channel.invokeMethod<bool>(method, args)
          .timeout(const Duration(seconds: 45));
      return (error: ok == true ? null : ok == false ? 'write' : 'unconfirmed',
          display: null);
    } on MissingPluginException {
      return (error: 'unsupported', display: null);
    } on PlatformException catch (error) {
      return (error: error.code, display: _size(error.details));
    } catch (_) {
      return (error: 'unconfirmed', display: null);
    }
  }

  static Future<ShareImageSaveResult> save(
    Uint8List png, {
    required String name,
  }) async {
    try {
      final saved = await channel.invokeMethod<bool>('saveImage', {
        'bytes': png,
        'name': name,
      });
      return saved == true
          ? ShareImageSaveResult.saved
          : ShareImageSaveResult.failed;
    } on MissingPluginException {
      return ShareImageSaveResult.unavailable;
    } on PlatformException {
      return ShareImageSaveResult.failed;
    }
  }
}

enum ShareImageSaveResult {
  saved,

  unavailable,

  failed,
}

enum WallpaperTarget {
  home(1), lock(2), both(3);

  const WallpaperTarget(this.flag);
  final int flag;
}
