import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../card_page.dart';

/// New starts: a seedling at sunrise that opens its first leaves while the
/// ayah is recited.
class BeginningPage extends CardPage {
  BeginningPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0x9c7426,
          gleam: 0xfff4ae,
          ink: 0x203c29,
          accent: 0x645119,
          sheet: [0xfffbd9, 0xeaf1bc, 0x9db477],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x17382a,
    lit: 0xa84a08,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x30503c,
  );
  @override
  CardInk get cover =>
      const CardInk(ink: 0x183a2b, second: 0x31513d, accent: 0x9a4a0c);
  @override
  (double, double) get coverRoom => (60, 440);
  @override
  (double, double) get ayahRoom => (60, 620);
  @override
  (double, double) get letterRoom => (56, 580);
  @override
  double get coverSize => 118;

  @override
  FilmNature get nature => around(NatureSound.birds);

  double get _down => mix(mix(0, 150, rise), 112, back);

  /// How far the seedling has come.
  double get _grown => mix(.30, 1, e(.4, duration - 3));

  static double _aroundWords(double x, double y) =>
      smooth(20, 180, y) *
      (1 - smooth(500, 610, y)) *
      smooth(130, 330, (x - 270).abs() + 60);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky('sky', box(-10, -220, 560, 1100), [
        (0, 0x84c8c6),
        (.26, 0xb2dcc8),
        (.46, 0xdfeccb),
        (.62, 0xfff5c8),
        (.76, 0xffe6a0),
        (.88, 0xffd084),
        (1, 0xf9b970),
      ], seed: 81),
      cloudBank(
        'cloud',
        box(-80, 10, 760, 600),
        seed: 94,
        light: 0xffffff,
        mid: 0xfff1d4,
        shade: 0xf0cda4,
        cover: .575,
        size: .0074,
        stretch: 3.4,
        sun: (.3, .9),
        alpha: .85,
        where: _aroundWords,
      ),
      bake('fields', box(-10, 600, 560, 330), _fields, 1.4),
      bake('soil', box(-40, 0, 620, 300), _soil, 2.2),
      bake('back', box(-60, -160, 660, 420), () => _meadow(5), 1),
      bake(
        'front',
        box(-60, -190, 660, 420),
        () => _meadow(9, near: true),
        1.2,
      ),
    ]);
  }

  void _fields() {
    final r = Random(4);
    for (int j = 0; j < 4; j++) {
      final y = 662 + j * 30.0;
      final f = Path()..moveTo(-10, 940);
      for (double x = -10; x <= 550; x += 5) {
        f.lineTo(x, y - 13 * sin(x * .011 + j * 2.0) - 4 * sin(x * .027 + j));
      }
      f
        ..lineTo(550, 940)
        ..close();
      path(
        f,
        grad(
          0,
          y - 16,
          0,
          y + 90,
          const [
            [0xf6e3a0, 0xe3d684],
            [0xe2d778, 0xbcc865],
            [0xbccb60, 0x8fb353],
            [0x93b850, 0x5c9447],
          ][j],
        ),
      );
      path(f, 0xfffbd8, 1.2, .6);
      for (int i = 0; i < 13; i++) {
        final x = r.nextDouble() * 560;
        if ((x - 270).abs() < 60) continue;
        roundTree(
          x,
          y - 13 * sin(x * .011 + j * 2.0) + 3,
          14 + j * 7 + r.nextDouble() * 8,
          dark: blend(0xa8b46c, 0x3f7048, j / 3),
          mid: blend(0xc9c878, 0x74a050, j / 3),
          hi: 0xf0e68e,
          seed: j * 20 + i,
          wide: 1.2,
          side: x < 270 ? 1 : -1,
        );
      }
    }
  }

  void _soil() {
    final r = Random(16);
    final f = Path()..moveTo(-40, 300);
    double top(double x) =>
        40 -
        34 * exp(-pow((x - 270) / 120, 2)) +
        5 * sin(x * .03) +
        3 * sin(x * .09);
    for (double x = -40; x <= 580; x += 4) {
      f.lineTo(x, top(x));
    }
    f
      ..lineTo(580, 300)
      ..close();
    path(f, grad(0, 0, 0, 190, [0x9a6238, 0x6b3f28, 0x3a2420]));
    mask(f, () {
      for (int i = 0; i < 1500; i++) {
        final x = r.nextDouble() * 620 - 40,
            v = r.nextDouble(),
            y = top(x) + v * v * 220;
        final z = 1.2 + r.nextDouble() * 4.6 * (.5 + v);
        oval(x, y + z * .5, z * 1.2, z * .8, 0x2a1713, 0, .5);
        oval(
          x,
          y,
          z,
          z * .72,
          blend(0x5d3622, 0xc78a52, r.nextDouble() * (1 - v * .6)),
          0,
          .92,
        );
        if (i % 3 == 0) {
          oval(x - z * .25, y - z * .28, z * .4, z * .2, 0xffdba0, 0, .6);
        }
      }
    });
    path(f, 0xffe2a4, 1.6, .7);
    // Moss and the first grass.
    grass(
      -40,
      210,
      (x) => top(x) + 8,
      190,
      1,
      const [0x4a8a3e, 0x7db04a, 0xc9d766],
      tall: 24,
      lean: .5,
      w: 1.9,
    );
    grass(
      330,
      580,
      (x) => top(x) + 8,
      190,
      2,
      const [0x4a8a3e, 0x7db04a, 0xc9d766],
      tall: 24,
      lean: .5,
      w: 1.9,
    );
  }

  /// Tall grass and daisies on both sides.
  void _meadow(int seed, {bool near = false}) {
    final z = near ? 1.5 : 1.0;
    final r = Random(seed);
    for (final s in const [-1.0, 1.0]) {
      double y(double x) => 120 - 60 * smooth(90, 300, (x - 270).abs());
      grass(
        270 + s * (near ? 190 : 120),
        270 + s * 330,
        y,
        near ? 120 : 210,
        seed + s.round(),
        near
            ? const [0x2f7a3c, 0x5aa045, 0x9cc653]
            : const [0x5f9a44, 0x98bd55, 0xdbe07e],
        tall: 96 * z,
        lean: .35,
        w: 3.4 * z,
      );
      for (int i = 0; i < (near ? 7 : 12); i++) {
        final x =
                270 +
                s * ((near ? 210 : 140) + r.nextDouble() * (near ? 100 : 170)),
            h = (70 + r.nextDouble() * 70) * z,
            b = s * (r.nextDouble() * 22 - 4);
        final yy = y(x);
        path(
          Path()
            ..moveTo(x, yy)
            ..quadraticBezierTo(x + b * .2, yy - h * .6, x + b, yy - h),
          0x5f9a44,
          2.2 * z,
        );
        // Small daisies.
        place(x + b, yy - h, z * (.8 + r.nextDouble() * .4), b * .02, () {
          c.scale(1, .72);
          for (int k = 0; k < 14; k++) {
            place(
              0,
              0,
              1,
              tau * k / 14,
              () => path(
                'M 0 -3 C -3.4 -8 -2.6 -15 0 -17 C 2.6 -15 3.4 -8 0 -3 Z',
                grad(0, -17, 0, -3, [0xffffff, 0xffeec2]),
              ),
            );
          }
          dot(0, 0, 5, radial(-1, -1.4, 6, [0xfff0a0, 0xf0a020]));
        });
      }
    }
  }

  /// A leaf with light through it: broad, veined, bright at the edge.
  void _leaf(
    double x,
    double y,
    double l,
    double a,
    double open, {
    bool left = false,
    bool first = false,
  }) {
    if (l < 1) return;
    place(x, y, l / 100, a, () {
      c.scale((left ? -1 : 1) * mix(.30, 1, open), 1);
      final f = first
          ? 'M 0 0 C -24 -10 -40 -44 -30 -76 C -24 -94 -8 -102 2 -100 C 20 -98 38 -80 36 -52 C 34 -26 18 -8 0 0 Z'
          : 'M 0 0 C -26 -14 -36 -46 -22 -74 C -14 -90 -2 -98 6 -112 C 14 -92 34 -74 32 -46 C 30 -24 16 -8 0 0 Z';
      path(
        f,
        radial(
          0,
          -50,
          72,
          first
              ? [0xe6f08a, 0xa8d04a, 0x5a9c38]
              : [0xf3f6a0, 0xb7dc55, 0x6aac3e],
        ),
      );
      mask(d(f), () {
        path('M -40 0 L -40 -110 L 1 -110 L 0 0 Z', 0x2f7a34, 0, .20);
        for (int i = 0; i < 6; i++) {
          final v = -14.0 - i * 14;
          path(
            Path()
              ..moveTo(1, v)
              ..quadraticBezierTo(16, v - 8, 34, v - 25),
            0xf8ffc4,
            1.3,
            .7,
          );
          path(
            Path()
              ..moveTo(1, v)
              ..quadraticBezierTo(-15, v - 8, -32, v - 25),
            0xf8ffc4,
            1.3,
            .6,
          );
        }
        path('M 0 0 Q -2 -50 3 -104', 0xfbffd4, 2.6, .9);
      });
      path(f, 0xfaffc8, 1.8, .85);
    });
  }

  /// A drop of dew.
  void _drop(double x, double y, double r) {
    oval(x + r * .3, y + r * .5, r, r * .8, 0x2f6a2c, 0, .35);
    dot(
      x,
      y,
      r,
      radial(
        x + r * .3,
        y + r * .4,
        r * 1.5,
        [0xffffff, 0xdff2c0, 0x8fc070],
        [.85, .55, .6],
      ),
    );
    dot(x - r * .32, y - r * .36, r * .3, 0xffffff);
    path(
      Path()
        ..addArc(Rect.fromCircle(center: p(x, y), radius: r * .72), .3, 1.5),
      0xffffff,
      r * .16,
      .8,
    );
  }

  @override
  void paintWorld() {
    final down = _down;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
    });
    const sunX = 270.0;
    final sunY = 654 - 84 * out(life) + down * .8;
    beams(sunX, sunY, 700, 0xfffbdc, .20, count: 11, seed: 31);
    sunOrb(sunX, sunY, 48, core: 0xfffdee, halo: 0xfff0b0);
    group(() {
      c.translate(-t * 1.2, down * .58);
      layer('cloud');
    });
    group(() {
      c.translate(0, down * .86);
      layer('fields');
    });
    dot(
      sunX,
      sunY + 60,
      330,
      radial(sunX, sunY + 60, 330, [0xfff6c8, 0xffeaa0], [.50, 0]),
    );
    // Soft lights, far out of focus.
    final r = Random(12);
    for (int i = 0; i < 15; i++) {
      final x = r.nextDouble() * 540,
          y = 660 + r.nextDouble() * 170 + down * .9 + 6 * sin(t * .4 + i),
          z = 8 + r.nextDouble() * 17;
      final v = (.05 + .07 * r.nextDouble()) * (.7 + .3 * sin(t * .7 + i * 2));
      dot(x, y, z, 0xffffff, v);
    }
    group(() {
      c.translate(0, 838 + down);
      place(270, 100, 1, .006 * sin(t * .9), () {
        c.translate(-270, -100);
        layer('back', .92);
      });
      layer('soil');
      _seedling();
    });
    place(270, 960 + down * 1.25, 1, .010 * sin(t * .75 + 1), () {
      c.translate(-270, -100);
      layer('front', .97);
    });
    // Seeds of light rising.
    for (int i = 0; i < 16; i++) {
      final f = ((t * .045 * (.7 + r.nextDouble() * .6)) + r.nextDouble()) % 1;
      final x = 60 + r.nextDouble() * 420 + 16 * sin(t * .5 + i * 1.8),
          y = 880 + down * .8 - f * 420;
      final v = sin(pi * f) * .8;
      dot(x, y, 6, radial(x, y, 6, [0xfffff0, 0xfff0a8], [.8 * v, 0]));
    }
  }

  void _seedling() {
    final g = _grown, sway = .020 * sin(t * .85);
    place(270, 14, 1, sway, () {
      final h = mix(96, 214, g);
      final stem = Path()
        ..moveTo(0, 6)
        ..cubicTo(-9, -h * .32, 9, -h * .62, 0, -h);
      oval(4, 6, 40, 7, 0x2a1713, 0, .4);
      path(stem, 0x3f7a34, 10);
      path(stem, grad(-5, 0, 5, 0, [0xd9ec7c, 0x7fb544]), 7.4);
      path(stem.shift(p(-1.8, 0)), 0xfaffcc, 1.6, .8);
      // Seed leaves, then the first true pair above them.
      final o = e(0, .75, g), y = -h * .56;
      _leaf(
        -1,
        y,
        mix(52, 100, o),
        mix(-.42, -1.18, o),
        o,
        left: true,
        first: true,
      );
      _leaf(1, y, mix(50, 96, o), mix(.44, 1.14, o), o, first: true);
      final q = e(.28, 1, g);
      _leaf(-1, -h + 3, mix(24, 122, q), mix(-.10, -.66, q), q, left: true);
      _leaf(1, -h + 3, mix(26, 126, q), mix(.10, .62, q), q);
      final n = e(.72, 1, g);
      if (n > 0) {
        _leaf(0, -h, 34 * n, -.10, .5 * n, left: true);
        _leaf(0, -h, 30 * n, .16, .5 * n);
      }
      final v = clamp(1.4 - g);
      final dew = smooth(.12, .75, o);
      if (dew > .02) {
        _drop(-44 - 12 * o, y - 27 + 18 * (1 - o), 4.6 * dew);
        _drop(52 + 6 * o, y - 30 + 14 * (1 - o), 3.6 * dew);
      }
      dot(
        0,
        -h - 10,
        46,
        radial(0, -h - 10, 46, [0xffffe0, 0xfff6a8], [.45 * v, 0]),
      );
    });
  }
}
