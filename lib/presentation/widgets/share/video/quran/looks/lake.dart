import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/land.dart';
import '../../engine/lettering.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/strokes.dart';
import '../../engine/water.dart';
import '../quran_page.dart';

/// High mountains at dawn. The sun reaches the summits first, and its light
/// comes down the snow to the lake while the ayat are recited.
class LakePage extends QuranPage {
  LakePage(QuranWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xaf7326,
          gleam: 0xfff3b6,
          ink: 0x11363a,
          accent: 0x93351b,
          sheet: [0xfffbdf, 0xe9efd6, 0x88b6a5],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x10304a,
    lit: 0xa83c12,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x2b475a,
  );
  @override
  (double, double) get room => (52, 540);

  static const _shore = 806.0;

  static double _aroundSummits(double x, double y) =>
      smooth(350, 480, y) * (1 - smooth(600, 655, y));
  static double _overLake(double x, double y) =>
      smooth(704, 748, y) * (1 - smooth(786, 826, y));

  @override
  Future<void> prepareWorld() => Future.wait([
    washSky('sky', box(-10, -10, 560, 830), const [
      (0, 0x7fb3cf),
      (.26, 0xa9cfd9),
      (.48, 0xd6e4dc),
      (.66, 0xfbe9cd),
      (.80, 0xffd5ad),
      (.92, 0xfbb99c),
      (1, 0xf0a393),
    ], seed: 13),
    cloudBank(
      'cloud',
      box(-80, 330, 760, 330),
      seed: 27,
      light: 0xfff6e2,
      mid: 0xffd3b4,
      shade: 0xd9a0a4,
      cover: .57,
      size: .010,
      stretch: 4.8,
      sun: (-.2, .9),
      alpha: .85,
      where: _aroundSummits,
    ),
    // The same ground twice, before the sun and in it.
    _range(
      'cool',
      0x8a9db8,
      0x667c9f,
      0x465a82,
      haze: 0xb9c2d0,
      snowLight: 0xc6d2e4,
      snowShade: 0x8b9dc0,
    ),
    _range(
      'warm',
      0xf0b48a,
      0xb4768a,
      0x6b557f,
      haze: 0xf6c9ae,
      snowLight: 0xfff1d6,
      snowShade: 0xb59cc0,
    ),
    mountains(
      'behind',
      box(-10, 600, 560, 200),
      seed: 71,
      top: 700,
      peaks: const [Peak(250, 40, 60), Peak(440, 46, 70), Peak(60, 30, 70)],
      light: 0xc9c3d2,
      mid: 0xa9aac4,
      shade: 0x8892b2,
      haze: 0xf0cbb8,
      rough: 24,
      sun: -1,
      hazeFrom: 30,
      hazeTo: 120,
      snow: 40,
      snowLight: 0xe9e2e6,
      snowShade: 0xb7bcd4,
    ),
    bake('woods', box(-10, 690, 560, 126), _woods, 2.2),
    layWater(
      'lake',
      170,
      const [
        (0, 0xe9cfc0),
        (.10, 0xa9b9c6),
        (.35, 0x5f8aa2),
        (.7, 0x2c5f7c),
        (1, 0x174660),
      ],
      light: 0xffe9d2,
      dark: 0x174058,
      seed: 15,
      calm: .42,
    ),
    cloudBank(
      'mist',
      box(-160, 700, 860, 130),
      seed: 44,
      light: 0xfffaf0,
      mid: 0xf6e4da,
      shade: 0xd9cfd8,
      cover: .47,
      size: .016,
      stretch: 5.4,
      sun: (0, -1),
      alpha: .8,
      soft: .17,
      where: _overLake,
    ),
    bake('near', box(-60, 560, 660, 420), _near, 2),
  ]);

  Future<void> _range(
    String id,
    int light,
    int mid,
    int shade, {
    required int haze,
    required int snowLight,
    required int snowShade,
  }) => mountains(
    id,
    box(-10, 540, 560, 280),
    seed: 35,
    top: 736,
    peaks: const [
      Peak(352, 138, 86, 1.25),
      Peak(150, 88, 74, 1.2),
      Peak(505, 56, 60, 1.2),
      Peak(20, 34, 60, 1.2),
    ],
    light: light,
    mid: mid,
    shade: shade,
    haze: haze,
    rough: 30,
    size: .023,
    sun: -1,
    hazeFrom: 120,
    hazeTo: 250,
    hazeMost: .85,
    snow: 92,
    snowLight: snowLight,
    snowShade: snowShade,
    scale: 2,
  );

  /// A fir with layered boughs, [h] tall, its light on the left.
  void _fir(
    double x,
    double y,
    double h,
    int seed,
    int dark,
    int mid,
    int hi,
  ) => place(x, y, h / 100, 0, () {
    final r = Random(seed);
    line(0, 0, 0, -99, 0x3a2a30, 2.2);
    for (int j = 0; j < 15; j++) {
      final f = j / 14, v = -99 + 88 * pow(f, .94);
      final w = 2.4 + 21 * pow(f, .92) * (.9 + r.nextDouble() * .2);
      for (final s in const [1.0, -1.0]) {
        path(
          Path()
            ..moveTo(0, v - 3)
            ..quadraticBezierTo(
              w * .5 * s,
              v + 1,
              w * s,
              v + 8 + r.nextDouble() * 3,
            )
            ..lineTo(w * .74 * s, v + 7.4)
            ..lineTo(w * .66 * s, v + 11)
            ..lineTo(w * .44 * s, v + 8)
            ..lineTo(w * .30 * s, v + 11.6)
            ..lineTo(0, v + 9)
            ..close(),
          s < 0 ? blend(mid, dark, .3 + .5 * f) : dark,
        );
        path(
          Path()
            ..moveTo(0, v - 3)
            ..quadraticBezierTo(w * .5 * s, v + 1, w * s, v + 8),
          s < 0 ? hi : mid,
          .9,
          s < 0 ? .85 : .5,
        );
      }
    }
  });

  void _woods() {
    final r = Random(17);
    for (int j = 0; j < 3; j++) {
      for (int i = 0; i < 74; i++) {
        final x = r.nextDouble() * 580 - 20;
        final dip = 22 * exp(-pow((x - 262) / 90, 2));
        final y = 770 + j * 15.0 + dip * (1 - j * .3) + r.nextDouble() * 6;
        _fir(
          x,
          min(812, y),
          (24 + r.nextDouble() * 24) * (1 + j * .22),
          i + j * 100,
          blend(0x6d8aa0, 0x1c4454, j / 2),
          blend(0x8ea6b0, 0x35686a, j / 2),
          blend(0xe9d9c4, 0xd9b98a, j / 2),
        );
      }
      final y = 754.0 + j * 16;
      rect(
        -10,
        y,
        560,
        40,
        grad(
          0,
          y,
          0,
          y + 40,
          [0xf3dccb, 0xf3dccb, 0xf3dccb],
          null,
          [0, .30 - j * .09, 0],
        ),
      );
    }
    rect(-10, 805, 560, 4, 0x1d4252, .85);
  }

  void _near() {
    final r = Random(23);
    double ground(double x) => 74 * smooth(80, 270, (x - 270).abs());
    for (final s in const [-1.0, 1.0]) {
      path(
        Path()
          ..moveTo(270 + s * 340, 980)
          ..lineTo(270 + s * 340, 872)
          ..cubicTo(270 + s * 250, 868, 270 + s * 190, 896, 270 + s * 110, 940)
          ..quadraticBezierTo(270 + s * 70, 962, 270 + s * 40, 980)
          ..close(),
        grad(0, 870, 0, 970, [0x4f7a6a, 0x204c50]),
      );
      for (final (dx, dy, h) in const [
        (262.0, 886.0, 290.0),
        (214.0, 900.0, 214.0),
        (180.0, 912.0, 140.0),
        (240.0, 926.0, 170.0),
        (150.0, 930.0, 92.0),
        (278.0, 950.0, 210.0),
      ]) {
        _fir(
          270 + s * (dx + (s > 0 ? 8 : -4)),
          dy,
          h * (s > 0 ? 1.06 : .92),
          (dx + s * 7).round(),
          0x0f3844,
          0x23605e,
          s < 0 ? 0xcdbf7e : 0x9fb58a,
        );
      }
      grass(
        270 + s * 60,
        270 + s * 330,
        (x) => 958 - ground(x),
        230,
        s > 0 ? 3 : 4,
        const [0x2b5f55, 0x4f8764, 0xc2bd74],
        tall: 26,
        lean: .5,
        w: 1.8,
      );
      for (int i = 0; i < 24; i++) {
        final x = 270 + s * (100 + r.nextDouble() * 200);
        final y = 950 - ground(x) + r.nextDouble() * 22;
        blossom(
          x,
          y - 14,
          4.5 + r.nextDouble() * 4,
          r.nextDouble() * 6,
          turn: .7,
          k: i % 3 == 0
              ? const [0x7a78c8, 0xb7b4f0, 0xf2f0ff]
              : const [0xe8b04a, 0xffe08a, 0xfffbe0],
          heart: 0x8a5a3c,
        );
      }
    }
  }

  void _reflected(String id, double a) => mirrored(
    id,
    foot: 806,
    y: _shore,
    a: a,
    rows: 64,
    squash: .62,
    shake: .8,
  );

  @override
  void paintWorld() {
    layer('sky');
    dot(
      120,
      640,
      420,
      radial(
        120,
        640,
        420,
        [0xffe9c4, 0xffd9b0, 0xffd9b0],
        [.55 + .25 * life, .18, 0],
      ),
    );
    group(() {
      c.translate(20 - glide(1.6, 100), 0);
      layer('cloud');
    });
    farBirds(150 + t * 4, under(612), k: 0x4a5a78, count: 4, z: .7, a: .7);
    layer('behind');
    layer('cool');
    // The light comes down the slopes, and then into the water.
    litDownTo(
      mix(626, 820, s(clamp(life * 1.12))),
      58,
      () => layer('warm'),
      lean: -.7,
    );
    water('lake', _shore);
    _reflected('cool', .55);
    group(() {
      c.clipRect(box(0, _shore, 540, (_shore - 560) * .62));
      litDownTo(
        _shore + 170,
        40,
        () => veil(
          box(0, _shore, 540, 160),
          clamp(life * 1.3) * .8,
          () => _reflected('warm', .62),
        ),
      );
    });
    layer('woods');
    group(() {
      c.translate(glide(2, 140) - 40, 4);
      layer('mist', .8);
    });
    final glints = Strokes();
    for (int i = 0; i < 26; i++) {
      final f = i / 26, y = _shore + 8 + f * 120;
      final x = 270 + 220 * sin(i * 2.4) + 8 * sin(t * .5 + i);
      glints.line(
        x,
        y,
        x + 10 + 26 * f,
        y,
        0xfff3dc,
        .8 + f,
        .12 + .22 * (.5 + .5 * sin(t * 1.1 + i * 2)),
      );
    }
    glints.paint(this);
    layer('near');
  }
}
