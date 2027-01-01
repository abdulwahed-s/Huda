import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/strokes.dart';
import '../../engine/water.dart';
import '../quran_page.dart';

/// Rain on a garden pond by day. It thins as the ayat go on, and the light
/// comes through.
class RainPage extends QuranPage {
  RainPage(QuranWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0x8a8a4c,
          gleam: 0xfbf6cc,
          ink: 0x14352f,
          accent: 0x2f6a54,
          sheet: [0xf4faec, 0xdcebdc, 0x9fc0ad],
          night: false,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0x12332e,
    lit: 0xa2470e,
    glow: 0xffffff,
    glowAlpha: .85,
    second: 0x2c4c46,
  );
  @override
  (double, double) get room => (72, 572);

  static const _shore = 686.0;

  double get _sun => e(2, duration * .92);

  /// How much of the rain still starts to fall at [at].
  double _raining(double at) => mix(1, .22, e(2, duration * .85, at));

  /// Leaves on the water: place, size, turn.
  static const _pads = [
    (94.0, 842.0, 86.0, .3),
    (212.0, 906.0, 74.0, 2.2),
    (440.0, 822.0, 72.0, 1.1),
    (396.0, 928.0, 100.0, 4.2),
    (24.0, 938.0, 78.0, 5.1),
    (300.0, 782.0, 40.0, 3.0),
    (176.0, 768.0, 30.0, 1.7),
    (506.0, 760.0, 34.0, .6),
  ];

  @override
  Future<void> prepareWorld() => Future.wait([
    bakePixels(
      this,
      'grey',
      box(0, 0, 540, 700),
      .5,
      14,
      _mist(const [
        (0, 0xd3dfd9),
        (.35, 0xdfe9e0),
        (.62, 0xe3ebdd),
        (.80, 0xc6d8c8),
        (1, 0x9dbda8),
      ], .9),
    ),
    bakePixels(
      this,
      'clear',
      box(0, 0, 540, 700),
      .5,
      14,
      _mist(const [
        (0, 0xc9e4e0),
        (.34, 0xe6f2df),
        (.60, 0xfdf6d2),
        (.78, 0xe9eab4),
        (1, 0xb4cd96),
      ], .8),
    ),
    bake('bank', box(-10, 600, 560, 110), _bank, 2.2),
    layWater(
      'pond',
      280,
      const [
        (0, 0xb9d0bd),
        (.10, 0x8db3a4),
        (.35, 0x4f8a80),
        (.7, 0x24605f),
        (1, 0x123f45),
      ],
      light: 0xe9f6e4,
      dark: 0x0d3a3e,
      seed: 50,
      calm: .55,
    ),
    for (int i = 0; i < 3; i++)
      bake('pad$i', box(-110, -60, 220, 120), () => _pad(i), 2.4),
    bake('lotus', box(-80, -110, 160, 130), _lotus, 2.8),
    bake('leaves', box(-80, -60, 700, 330), _canopy, 2),
    bake('reeds', box(-80, 560, 700, 440), _reeds, 2),
  ]);

  /// Trees that the rain has turned to colour.
  static PixelField _mist(List<(double, int)> tones, double strength) {
    final ramp = Ramp(tones), r = Random(9), m = Noise(71);
    final far = Rgb.hex(0x7fa58e);
    final crowns = [
      for (int i = 0; i < 46; i++)
        () {
          final x = r.nextDouble() * 640 - 50, y = 520 + r.nextDouble() * 150;
          final size = 34 + r.nextDouble() * 60, v = r.nextDouble();
          return (
            x,
            y,
            size,
            far.mix(Rgb.hex(blend(0x4f8468, 0xa9b46a, v)), smooth(520, 660, y)),
          );
        }(),
    ];
    return (n, x, y) {
      Rgb k = ramp.read(y / 700 + (n.fbm(x * .005, y * .006, 4) - .5) * .10);
      final ragged = (m.fbm(x * .03, y * .03, 3) - .5) * .5;
      for (final (cx, cy, size, tone) in crowns) {
        final d = sqrt(pow((x - cx) / 1.15, 2) + pow(y - cy, 2)) / size;
        if (d > 1.3) continue;
        k = k.mix(
          tone,
          (1 - smooth(.45, 1.3, d + ragged)) *
              strength *
              smooth(430, 640, cy + 40) *
              .62,
        );
      }
      return (k, 1);
    };
  }

  void _bank() {
    final r = Random(4);
    for (int i = 0; i < 40; i++) {
      final x = r.nextDouble() * 580 - 20;
      roundTree(
        x,
        690 + r.nextDouble() * 6,
        30 + r.nextDouble() * 34,
        dark: 0x5f8f78,
        mid: 0x86ad82,
        hi: 0xc9d79c,
        seed: i,
        wide: 1.4,
      );
    }
    for (int i = 0; i < 60; i++) {
      final x = r.nextDouble() * 580 - 20;
      oval(
        x,
        692,
        12 + r.nextDouble() * 16,
        5 + r.nextDouble() * 5,
        blend(0x4d7f6b, 0x8fae78, r.nextDouble()),
      );
    }
    for (int i = 0; i < 26; i++) {
      final x = r.nextDouble() * 580 - 20;
      blossom(
        x,
        684 + r.nextDouble() * 8,
        3 + r.nextDouble() * 3,
        r.nextDouble() * 6,
        turn: .7,
        k: i.isEven
            ? const [0xe59ab4, 0xffdbe6, 0xffffff]
            : const [0xa98fd0, 0xe2d6f6, 0xffffff],
      );
    }
    rect(-10, 692, 560, 3, 0x3f6d5e, .8);
    rect(
      -10,
      600,
      560,
      100,
      grad(
        0,
        600,
        0,
        700,
        [0xe6eede, 0xe6eede, 0xe6eede, 0xe6eede],
        null,
        [0, .16, .10, .02],
      ),
    );
  }

  /// A lotus leaf, seen low over the water: round, veined, with its notch.
  void _pad(int k) {
    final hi = const [0xb7d67e, 0xa3cd84, 0xcfdc82][k];
    final mid = const [0x5f9f58, 0x4f9668, 0x7faa50][k];
    final low = const [0x2a6a4a, 0x226450, 0x3f7440][k];
    const from = .32, round = tau - .52;
    group(() {
      c.scale(1, .40);
      final whole = Path()
        ..moveTo(0, 0)
        ..arcTo(
          Rect.fromCircle(center: Offset.zero, radius: 100),
          from,
          round,
          false,
        )
        ..close();
      final wavy = Path()..moveTo(0, 0);
      for (int i = 0; i <= 90; i++) {
        final a = from + round * i / 90;
        final r = 98 + 2.6 * sin(a * 9) + 1.6 * sin(a * 17 + k);
        wavy.lineTo(cos(a) * r, sin(a) * r);
      }
      wavy.close();
      c.drawPath(
        wavy.shift(p(4, 18)),
        brush(0x0a2c30, 0, .42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      path(wavy.shift(p(0, 5)), low);
      path(wavy, radial(-24, -34, 150, [hi, mid, low]));
      mask(whole, () {
        for (int i = 0; i < 21; i++) {
          final a = from + round * (i + .5) / 21;
          path(
            Path()
              ..moveTo(0, 0)
              ..quadraticBezierTo(
                cos(a + .06) * 52,
                sin(a + .06) * 52,
                cos(a) * 98,
                sin(a) * 98,
              ),
            blend(hi, 0xffffe6, .45),
            1.5,
            .62,
          );
          for (final q in const [-.07, .07]) {
            line(
              cos(a) * 58,
              sin(a) * 58,
              cos(a + q) * 94,
              sin(a + q) * 94,
              blend(hi, 0xffffe6, .3),
              .9,
              .5,
            );
          }
        }
        for (int i = 0; i < 5; i++) {
          c.drawCircle(Offset.zero, 24 + i * 16, brush(low, 1, .12));
        }
      });
      path(wavy, blend(hi, 0xffffff, .5), 1.8, .85);
      dot(0, 0, 5, blend(hi, 0xffffff, .3));
    });
    // Beads of water, each with its own window of sky.
    final r = Random(k + 30);
    for (int i = 0; i < 11; i++) {
      final a = r.nextDouble() * tau, l = 18 + r.nextDouble() * 62;
      final x = cos(a) * l, y = sin(a) * l * .40;
      final z = 2 + pow(r.nextDouble(), 2).toDouble() * 6.5;
      oval(x + 1, y + z * .5, z * 1.1, z * .62, 0x123f34, 0, .4);
      oval(
        x,
        y,
        z,
        z * .74,
        grad(x, y - z * .7, x, y + z * .7, [0x5f9a78, 0xcfe8d0, 0xffffff]),
        0,
        .92,
      );
      oval(x - z * .32, y - z * .28, z * .30, z * .2, 0xffffff);
    }
  }

  void _lotus() {
    path('M -3 14 L 3 14 L 2 -14 L -2 -14 Z', 0x5f8f58);
    void petal(double a, double l, double w, List<int> k, [double y = 0]) =>
        place(0, y, l / 70, a, () {
          c.scale(w, 1);
          const f = 'M 0 0 C -17 -14 -19 -44 0 -70 C 19 -44 17 -14 0 0 Z';
          path(f, grad(0, -70, 0, 0, k));
          path(
            'M 0 -4 L 0 -62 M -4 -8 Q -10 -34 -3 -58 M 4 -8 Q 10 -34 3 -58',
            blend(k.first, 0xffffff, .2),
            .8,
            .5,
          );
          path(f, 0xffffff, .8, .7);
        });
    const pale = [0xf09ab2, 0xffd6dd, 0xfffaf4];
    for (final a in const [-1.35, 1.35, -1.02, 1.02]) {
      petal(a, 60, 1.0, const [0xe88aa6, 0xf6bccb, 0xffe9e4], -8);
    }
    for (final a in const [-.72, .72, -.40, .40, 0.0]) {
      petal(a, 74, .95, const [0xea7f9f, 0xf9bfcd, 0xfff1ea], -8);
    }
    for (final a in const [-.92, .92, -.55, .55]) {
      petal(a, 56, 1.05, pale, -4);
    }
    for (final a in const [-.22, .22]) {
      petal(a, 58, 1.0, const [0xf3a4ba, 0xffdfe3, 0xffffff], -3);
    }
    oval(0, -6, 12, 6, 0xf2d060);
    for (int i = 0; i < 18; i++) {
      final a = i * 2.4, l = sqrt(i / 2);
      dot(cos(a) * 2.6 * l, -8 + sin(a) * 1.4 * l, 1, 0xc98a2c);
    }
    petal(-1.6, 44, 1.1, pale);
    petal(1.6, 44, 1.1, pale);
  }

  /// Branches over us, dark against the light, with drops at their tips.
  static const _tips = [
    (34.0, 104.0),
    (92.0, 88.0),
    (8.0, 112.0),
    (150.0, 60.0),
    (420.0, 66.0),
    (470.0, 92.0),
    (520.0, 110.0),
    (536.0, 90.0),
  ];

  void _canopy() {
    final r = Random(24);
    for (final s in const [-1.0, 1.0]) {
      place(270, 0, 1, 0, () {
        c.scale(s, 1);
        bough(
          'M 330 -30 C 250 -6 200 4 118 26',
          8,
          2,
          dark: 0x3a4a3c,
          mid: 0x5f6b4c,
          hi: 0xb7b98a,
        );
        for (int i = 0; i < 74; i++) {
          final f = r.nextDouble(), low = i % 3 == 0;
          final x = low ? 330 - 60 * f : 330 - 212 * f;
          final y = low ? 6 + 46 * f : -26 + 56 * f;
          blade(
            x + (r.nextDouble() - .5) * 40,
            y + (r.nextDouble() - .3) * 34,
            30 + r.nextDouble() * 24,
            pi + (r.nextDouble() - .5) * 1.7,
            dark: low ? 0x2f6a4c : 0x4a8a55,
            hi: low ? 0x86b468 : 0xcbdc86,
            wide: 1.25,
          );
        }
      });
    }
  }

  void _reeds() {
    final r = Random(2);
    for (final s in const [-1.0, 1.0]) {
      for (int i = 0; i < 34; i++) {
        final x = 270 + s * (226 + r.nextDouble() * 110);
        final h = 90 + r.nextDouble() * 170, b = -s * r.nextDouble() * 46;
        path(
          Path()
            ..moveTo(x - 3.4, 1000)
            ..quadraticBezierTo(x + b * .2, 1000 - h * .7, x + b, 1000 - h - 40)
            ..quadraticBezierTo(x + b * .3 + 5, 1000 - h * .6, x + 3.4, 1000)
            ..close(),
          const [0x2c6a4c, 0x4f8f57, 0x8fb866, 0xc6d484][i % 4],
        );
      }
      for (int i = 0; i < 4; i++) {
        final x = 270 + s * (238 + i * 13.0), y = 800 + i * 26.0;
        path(
          Path()
            ..moveTo(x + 4 * s, 1000)
            ..quadraticBezierTo(x + 2 * s, 900, x, y),
          0x5f8f57,
          2.4,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(
            box(x - 4.4, y - 40, 8.8, 40),
            const Radius.circular(4.4),
          ),
          brush(grad(x - 4, 0, x + 4, 0, [0xb9824c, 0x7a4a2c, 0x54301f])),
        );
        line(x, y - 40, x, y - 54, 0x7a4a2c, 1.4);
      }
    }
  }

  /// Whether a drop that lands here hits a leaf, not the water.
  static bool _onLeaf(double x, double y) => _pads.any((pad) {
    final (px, py, size, turn) = pad;
    final dx = (turn > pi ? -1 : 1) * (x - px) / size;
    final dy = (y - py) / size / .40;
    if (dx * dx + dy * dy > .98) return false;
    final a = atan2(dy, dx);
    return a > .32 || a < -.2;
  });

  static double _near(double y) => .45 + .9 * (y - _shore) / 260;

  /// On a leaf a drop bursts into three small beads that hop once.
  void _hop(double x, double y, double age) {
    if (age >= .40) return;
    final q = age / .40, near = _near(y);
    oval(
      x,
      y,
      (3 + 5 * q) * near,
      (1.2 + 1.9 * q) * near,
      0xffffff,
      0,
      .5 * (1 - q),
    );
    for (int k = -1; k <= 1; k++) {
      dot(
        x + k * 8 * q * near,
        y - (k == 0 ? 12 : 7.5) * near * sin(pi * q),
        (1.5 - .5 * q) * near,
        0xffffff,
        .85,
      );
    }
  }

  /// On the water: a splash, then rings that widen and fade.
  void _ring(double x, double y, double age) {
    final f = age / 2.2;
    if (f <= 0 || f >= 1) return;
    const strong = .9;
    final near = _near(y);
    for (int k = 0; k < 3; k++) {
      final r = (age * 21 - k * 7) * near;
      if (r <= 0) continue;
      final a = pow(1 - f, 1.5) * (.75 - k * .2) * strong;
      oval(x, y, r, r * .34, 0xf6fff2, 1.25 * near, a);
      oval(x, y + 1.4 * near, r * .97, r * .33, 0x0d3a3e, near, a * .55);
    }
    if (age >= .34) return;
    final q = age / .34, h = 13 * near * sin(pi * q);
    line(x, y, x, y - h, 0xffffff, 1.7 * near, .8 * strong);
    dot(x, y - h - 2, 1.5 * near, 0xffffff, .85 * strong);
    oval(x, y, 5 * near, 1.9 * near, 0xffffff, 1.2, .8 * (1 - q) * strong);
  }

  @override
  void paintWorld() {
    final q = _sun;
    layer('grey');
    layer('clear', q);
    dot(
      300,
      520,
      420,
      radial(300, 520, 420, [0xfffbe0, 0xfff2c0], [.18 + .55 * q, 0]),
    );
    if (q > 0) beams(300, 470, 620, 0xffffe6, .13 * q, seed: 52);
    layer('bank');
    water('pond', _shore);
    mirrored('bank', foot: 692, y: _shore, a: .52, rows: 26, squash: .9);
    dot(
      300,
      _shore + 40,
      330,
      radial(300, _shore + 40, 330, [0xfffbe0, 0xf6f2b8], [.22 + .40 * q, 0]),
    );
    // Each spot on the pond is hit again and again, at its own pace. Rings
    // spread under the leaves.
    final r = Random(77), hops = <(double, double, double)>[];
    for (int i = 0; i < 62; i++) {
      final beat = 2.3 + r.nextDouble() * 3.2, off = r.nextDouble() * beat;
      final x0 = r.nextDouble(), y0 = pow(r.nextDouble(), .8).toDouble();
      final round = ((t + off) / beat).floor(), age = t + off - round * beat;
      if (i / 62 > _raining(t - age)) continue;
      final j = Random(i * 97 + round);
      final x = ((x0 + j.nextDouble() * .3) % 1) * 540;
      final y = _shore + 12 + y0 * 256 + j.nextDouble() * 14;
      _onLeaf(x, y) ? hops.add((x, y, age)) : _ring(x, y, age);
    }
    double lift(int i) => 1.4 * sin(t * .8 + i * 1.7);
    for (final (i, (x, y, z, turn)) in _pads.indexed) {
      place(x + 1.8 * sin(t * .5 + i), y + lift(i), z / 100, 0, () {
        c.scale(turn > pi ? -1.0 : 1.0, 1);
        layer('pad${i % 3}');
      });
    }
    for (final (x, y, age) in hops) {
      _hop(x, y, age);
    }
    for (final (i, dx, dy, z, a) in const [
      (2, 6.0, -6.0, .98, .0),
      (0, -30.0, -12.0, .70, -.08),
    ]) {
      place(
        _pads[i].$1 + dx,
        _pads[i].$2 + dy + lift(i),
        z,
        a + .03 * sin(t * .7 + (i == 0 ? 1 : 0)),
        () => layer('lotus'),
      );
    }
    layer('reeds');
    place(270, -30, 1, .004 * sin(t * .8), () {
      c.translate(-270, 30);
      layer('leaves');
    });
    // Drops gather on the leaves above and let go.
    for (final (i, (x, y)) in _tips.indexed) {
      final beat = 3.1 + i * .43, f = ((t + i * 1.3) % beat) / beat;
      if (f < .7) {
        final z = 1 + 2.4 * f / .7;
        place(
          x,
          y + 2,
          z / 3.4,
          0,
          () =>
              path('M 0 -6 C -4 0 -4 5 0 6 C 4 5 4 0 0 -6 Z', 0xffffff, 0, .85),
        );
        dot(x, y + 3, z, 0xffffff, .75);
      } else {
        final fall = (f - .7) * beat, yy = y + 480 * fall * fall;
        if (yy < _shore + 60) {
          line(x, yy, x, yy + 9 + 20 * fall, 0xffffff, 1.7, .8);
        }
      }
    }
    // The rain itself: near drops long and few, far ones fine.
    final g = Random(29), rain = Strokes();
    for (int j = 0; j < 130; j++) {
      final x = -10 + g.nextDouble() * 560, v = .7 + g.nextDouble() * .6;
      final f = (g.nextDouble() + t * 1.05 * v) % 1;
      if (j / 130 > _raining(t - f / (1.05 * v))) continue;
      final y = f * 1000 - 40;
      rain.line(x, y, x - 1.6, y + 20 * v, 0xffffff, .6 + .6 * v, .42 * v);
    }
    rain.paint(this);
  }
}
