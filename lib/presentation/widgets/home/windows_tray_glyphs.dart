import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:huda/core/theme/huda_tokens.dart';
import 'package:huda/data/models/home/home_preferences.dart';
import 'package:huda/presentation/widgets/design/huda_app_bars.dart';
import 'package:huda/presentation/widgets/design/ornament/ornaments.dart';
import 'package:huda/presentation/widgets/home/home_identity.dart';

/// The tray menu on Windows shows the same glyphs as Huda's home plates. The
/// art lives in Dart, so each is rendered once as a white mask that the
/// companion tints with the palette's ornament (`menu\<name>.png`).
abstract final class WindowsTrayGlyphs {
  static const version = 1;

  /// Logical size of a menu icon; written at [scale] for high-DPI displays.
  static const size = 20.0, scale = 3.0;

  static final Map<String, HeaderArtBuilder> glyphs = {
    'prayers': homeToolArt(HomeFeatureId.prayerTimes),
    'quran': homeToolArt(HomeFeatureId.quran),
    'athkar': homeToolArt(HomeFeatureId.athkar),
  };

  static Future<Uint8List?> render(HeaderArtBuilder art) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(scale)
      ..translate(1, 1);
    // Thicker than on a plate: the menu shows these at 16 to 20 pixels.
    art(
      const OrnamentStyle(
        color: Color(0xFFFFFFFF),
        render: OrnamentRender.line,
        stroke: 1.25,
      ),
    ).paint(canvas, const Size(size - 2, size - 2));
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (size * scale).round(),
      (size * scale).round(),
    );
    picture.dispose();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes?.buffer.asUint8List();
  }

  /// Writes the masks into the companion's folder, once per [version].
  static Future<void> publish(String? root) async {
    if (root == null || root.isEmpty) return;
    final folder = Directory('$root${Platform.pathSeparator}menu');
    final stamp = File('${folder.path}${Platform.pathSeparator}version');
    if (await stamp.exists() &&
        (await stamp.readAsString()).trim() == '$version') {
      return;
    }
    await folder.create(recursive: true);
    for (final entry in glyphs.entries) {
      final bytes = await render(entry.value);
      if (bytes == null) continue;
      final path = '${folder.path}${Platform.pathSeparator}${entry.key}.png';
      final temporary = File('$path.tmp');
      await temporary.writeAsBytes(bytes, flush: true);
      await temporary.rename(path);
    }
    await stamp.writeAsString('$version', flush: true);
  }
}
