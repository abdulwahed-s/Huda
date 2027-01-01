import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/land.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/strokes.dart';
import '../../engine/water.dart';
import '../quran_page.dart';

/// A clear night: the river of stars over a lake among mountains, turning
/// slowly, and by the end the first light of day low in the east.
class StarsPage extends QuranPage {
  StarsPage(QuranWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xb9a274,
          gleam: 0xfff0cc,
          ink: 0xf6f3ea,
          accent: 0xffd9a4,
          sheet: [0x16264a, 0x0c1734, 0x050a1c],
          night: true,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0xfdf8ec,
    lit: 0xffd792,
    glow: 0xffc478,
    glowAlpha: .28,
    second: 0xe2e6f0,
    shadow: 18,
    shadowColor: 0x050b20,
  );
  @override
  (double, double) get room => (60, 584);
  @override
  double get margin => -4;

  static const _shore = 762.0;

  @override
  Future<void> prepareWorld() => Future.wait([
    washSky(
      'sky',
      box(-10, -10, 560, 800),
      const [
        (0, 0x050a20),
        (.34, 0x0a1736),
        (.62, 0x142b54),
        (.82, 0x27497a),
        (.94, 0x44688f),
        (1, 0x5e7f9c),
      ],
      seed: 3,
      stroke: 0xc9d8ff,
      strokeAlpha: .025,
    ),
    galaxy(
      'stars',
      box(-200, -220, 940, 1080),
      seed: 17,
      centre: p(300, 420),
      lean: 1.0237,
      glow: .66,
    ),
    mountains(
      'far',
      box(-10, 560, 560, 210),
      seed: 52,
      top: 676,
      peaks: const [
        Peak(430, 60, 90, 1.3),
        Peak(290, 34, 70, 1.4),
        Peak(60, 50, 110, 1.3),
      ],
      light: 0x5f7ea6,
      mid: 0x3c5b88,
      shade: 0x243f6c,
      haze: 0x6d8bab,
      rough: 24,
      sun: 1,
      hazeFrom: 40,
      hazeTo: 130,
      snow: 24,
      snowLight: 0xa9bdd6,
      snowShade: 0x6683ab,
      scale: 2,
    ),
    mountains(
      'near',
      box(-10, 620, 560, 150),
      seed: 61,
      top: 722,
      peaks: const [
        Peak(40, 48, 100, 1.3),
        Peak(520, 30, 80, 1.3),
        Peak(220, 14, 90, 1.6),
      ],
      light: 0x2c4a72,
      mid: 0x1a3459,
      shade: 0x0f2344,
      haze: 0x35557d,
      rough: 18,
      sun: 1,
      hazeFrom: 30,
      hazeTo: 90,
      scale: 2,
    ),
    bake('shore', box(-10, 690, 560, 80), _village, 2.4),
    layWater(
      'lake',
      210,
      const [(0, 0x4a6d92), (.10, 0x2b4b78), (.4, 0x122a55), (1, 0x061230)],
      light: 0xbcd0ee,
      dark: 0x030a20,
      seed: 29,
      calm: .34,
    ),
    bake('front', box(-60, 820, 660, 160), _front, 2),
  ]);

  /// Firs along the water and a handful of houses among them.
  void _village() {
    final r = Random(6);
    for (int i = 0; i < 90; i++) {
      final x = r.nextDouble() * 560 - 10, h = 10 + r.nextDouble() * 20;
      path(
        Path()
          ..moveTo(x - h * .22, 764)
          ..lineTo(x, 764 - h - 6 * sin(x * .02))
          ..lineTo(x + h * .22, 764)
          ..close(),
        0x0a1a36,
      );
    }
    for (final (x, w, h) in const [
      (346.0, 11.0, 8.0),
      (360.0, 9.0, 11.0),
      (374.0, 13.0, 8.0),
      (392.0, 9.0, 9.0),
    ]) {
      rect(x, 762 - h, w, h, 0x122748);
      rect(x + w * .38, 762 - h * .62, 2.4, 3.6, 0xffcf80);
    }
    rect(384, 738, 4, 24, 0x122748);
    path('M 383 738 L 389 738 L 386 731 Z', 0x122748);
    rect(385, 741, 2, 3, 0xffcf80);
    rect(-10, 760, 560, 6, 0x081630);
  }

  void _front() {
    double hollow(double x) => 42 * pow((x - 290).abs() / 290, 1.7).toDouble();
    final ground = Path()..moveTo(-60, 990);
    for (double x = -60; x <= 600; x += 4) {
      ground.lineTo(x, 934 - hollow(x) + 3 * sin(x * .06));
    }
    ground
      ..lineTo(600, 990)
      ..close();
    path(ground, grad(0, 890, 0, 970, [0x14294a, 0x070f22]));
    grass(
      -60,
      600,
      (x) => 940 - hollow(x),
      420,
      8,
      const [0x0c1c38, 0x17305a, 0x2c4a78, 0x4c6a94],
      tall: 30,
      lean: .5,
      w: 1.6,
    );
    final r = Random(13);
    for (final (x, y, z) in const [
      (56.0, 926.0, 34.0),
      (92.0, 938.0, 20.0),
      (478.0, 930.0, 30.0),
      (446.0, 942.0, 18.0),
    ]) {
      path(
        Path()
          ..moveTo(x - z, y + 8)
          ..quadraticBezierTo(x - z * .9, y - z * .5, x - z * .2, y - z * .62)
          ..quadraticBezierTo(x + z * .8, y - z * .55, x + z, y + 8)
          ..close(),
        grad(x, y - z * .6, x, y + 8, [0x4f6c96, 0x142a4c, 0x0a1730]),
      );
      for (int i = 0; i < 14; i++) {
        line(
          x - z * .5 + r.nextDouble() * z,
          y - z * .3 + r.nextDouble() * z * .3,
          x - z * .3 + r.nextDouble() * z,
          y - z * .26 + r.nextDouble() * z * .3,
          0x7f9ac0,
          .6,
          .3,
        );
      }
    }
  }

  /// The whole sky turns round one point, as it does.
  void _wheel(double a) => group(() {
    c.translate(300, 190);
    c.rotate(-.05 + glide(.0030, .16));
    c.translate(-300, -190);
    stars('stars', a);
  });

  @override
  void paintWorld() {
    final dawn = e(3, duration);
    layer('sky');
    _wheel(1 - .35 * dawn);
    twinkle(box(8, 14, 524, 560), 41, 17, 1 - .4 * dawn);
    dot(
      120,
      744,
      420,
      radial(
        120,
        744,
        420,
        [0xffd3a2, 0xf3a08c, 0x8f8fc0],
        [.10 + .52 * dawn, .03 + .17 * dawn, 0],
      ),
    );
    layer('far');
    layer('near');
    layer('shore');
    // The lake holds the sky.
    water('lake', _shore);
    group(() {
      c.clipRect(box(0, _shore, 540, 200));
      c.translate(1.2 * sin(t * .7), _shore * 2 - 40);
      c.scale(1, -1);
      _wheel(.42 * (1 - .4 * dawn));
    });
    mirrored(
      'far',
      foot: 764,
      y: _shore,
      a: .50,
      rows: 66,
      squash: .62,
      shake: .5,
    );
    mirrored(
      'near',
      foot: 764,
      y: _shore,
      a: .66,
      rows: 48,
      squash: .62,
      shake: .5,
    );
    dot(
      120,
      _shore,
      300,
      radial(120, _shore, 300, [0xffc79a, 0xff9f88], [.26 * dawn, 0]),
    );
    final glints = Strokes();
    for (final (x, y) in const [
      (351.5, 758.0),
      (364.6, 755.0),
      (380.0, 758.0),
      (396.5, 757.0),
      (386.0, 742.0),
    ]) {
      dot(
        x,
        y,
        9,
        radial(x, y, 9, [0xffc870, 0xff9a40], [.55 + .06 * sin(t + x), 0]),
      );
      for (int i = 0; i < 9; i++) {
        final w = 2 + i * .5, mid = x + 1.6 * sin(t * 1.6 + i);
        final yy = _shore + 4 + i * 4.6;
        glints.line(mid - w, yy, mid + w, yy, 0xffc870, 1, .42 * (1 - i / 9));
      }
    }
    for (int i = 0; i < 34; i++) {
      final f = i / 34, y = _shore + 5 + f * 140;
      final x = 270 + 280 * sin(i * 2.4) + 7 * sin(t * .5 + i);
      glints.line(
        x,
        y,
        x + 8 + 24 * f,
        y,
        0xd6e4ff,
        .6 + .8 * f,
        .06 + .15 * (.5 + .5 * sin(t * 1.1 + i * 2)),
      );
    }
    glints.paint(this);
    layer('front');
  }
}
