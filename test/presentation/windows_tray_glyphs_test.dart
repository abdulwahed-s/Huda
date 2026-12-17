import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:huda/presentation/widgets/home/windows_tray_glyphs.dart';

void main() {
  test('every tray glyph renders a mask with ink in it', () async {
    final out = Platform.environment['TRAY_GLYPH_PREVIEW'];
    for (final entry in WindowsTrayGlyphs.glyphs.entries) {
      final bytes = await WindowsTrayGlyphs.render(entry.value);
      expect(bytes, isNotNull, reason: entry.key);
      expect(bytes!.length, greaterThan(200), reason: entry.key);
      if (out != null) File('$out/${entry.key}.png').writeAsBytesSync(bytes);
    }
  });
}
