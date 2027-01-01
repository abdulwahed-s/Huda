import 'dart:math' hide e;

import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../quran_page.dart';

/// Only the words: a dark page, and one lamp that leans toward the line being
/// recited.
class QuietPage extends QuranPage {
  QuietPage(QuranWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xc79a54,
          gleam: 0xffe6b3,
          ink: 0xf7f0e1,
          accent: 0xf0c37a,
          sheet: [0x17342e, 0x0d211d, 0x071411],
          night: true,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0xf4ecdc,
    lit: 0xffc873,
    glow: 0xffb95c,
    glowAlpha: .20,
    second: 0xc9c7ba,
    dim: 0x8f9a8c,
  );
  @override
  (double, double) get room => (130, 790);
  @override
  double get largest => 72;
  @override
  double get smallest => 54;
  @override
  double get largestMeaning => 28;
  @override
  double get lead => .6;
  @override
  double get tail => 1.6;

  @override
  Future<void> prepareWorld() =>
      bakePixels(this, 'page', box(0, 0, 540, 960), .5, 5, _page());

  static PixelField _page() {
    final ramp = Ramp(const [
      (0, 0x183831),
      (.45, 0x102721),
      (.8, 0x0a1a17),
      (1.2, 0x050f0d),
    ]);
    return (n, x, y) {
      final d = sqrt(pow((x - 270) / 430, 2) + pow((y - 430) / 640, 2));
      final v = (n.fbm(x * .012, y * .012, 3) - .5) * .10;
      return (ramp.read(d) * (1 + v), 1);
    };
  }

  /// The lamp leans from line to line, slowly, a little ahead of the voice:
  /// where it is, and how strong.
  (double, double) get _lamp {
    double y = 0, on = 0, sum = 0;
    for (int k = 0; k < 25; k++) {
      final x = (k - 12) / 12, w = cos(x * pi / 2), at = t + .25 + x * 1.1;
      y += reading.lineAt(at) * w;
      if (at > lead - .2 && at < voiceEnd) on += w;
      sum += w;
    }
    return (y / sum, .35 + .65 * on / sum);
  }

  @override
  void paintWorld() {
    layer('page');
    final (y, on) = _lamp;
    final a = on * (.92 + .08 * sin(t * .8));
    const light = 0xffc77a;
    group(() {
      c.translate(270, y);
      c.scale(1, .62);
      dot(
        0,
        0,
        430,
        radial(0, 0, 430, [light, light, light], [.115 * a, .045 * a, 0]),
      );
    });
  }
}
