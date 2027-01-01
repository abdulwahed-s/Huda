import 'dart:math' hide e;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/strokes.dart';
import '../card_page.dart';
import 'scene_kit.dart';

/// Thunder: a storm stands far away over the plain. Light breathes inside its
/// clouds, softly and slowly; it moves off, and behind it the stars are clear.
class StormPage extends CardPage {
  StormPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xa99a72,
          gleam: 0xffeec8,
          ink: 0xf4f4ee,
          accent: 0xf6dca4,
          sheet: [0x3f4f72, 0x283654, 0x141d36],
          night: true,
        ),
      );

  static const _shade = 0x0d1630;
  @override
  WordInk get words => const WordInk(
    ink: 0xf7f6ef,
    lit: 0xffdf9c,
    glow: 0xf6cc88,
    glowAlpha: .24,
    second: 0xe0e5ec,
    shadow: 16,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xf9f7ef,
    second: 0xdbe1ea,
    accent: 0xf8dda2,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => (54, 420);
  @override
  (double, double) get ayahRoom => (48, 560);
  @override
  (double, double) get letterRoom => (46, 560);
  @override
  double get coverSize => 104;
  @override
  FilmNature get nature => around(NatureSound.plain);

  double get _down => mix(mix(0, 138, rise), 128, back);
  double get _away => e(1, duration);

  /// The cloud: puffs heaped on a wide flat foot, and higher in the middle.
  static final List<(double, double, double)> _puffs = () {
    final r = Random(12), out = <(double, double, double)>[];
    for (final (cx, cy, rx, ry, n, z) in const [
      (214.0, 604.0, 190.0, 26.0, 20, 44.0),
      (170.0, 540.0, 98.0, 52.0, 15, 46.0),
      (292.0, 520.0, 104.0, 70.0, 18, 48.0),
      (250.0, 444.0, 74.0, 46.0, 13, 40.0),
      (384.0, 590.0, 92.0, 34.0, 12, 36.0),
      (74.0, 606.0, 92.0, 22.0, 10, 30.0),
      (300.0, 404.0, 44.0, 22.0, 6, 30.0), //
    ]) {
      for (int i = 0; i < n; i++) {
        final a = r.nextDouble() * tau, l = sqrt(r.nextDouble());
        out.add((
          cx + cos(a) * l * rx,
          cy + sin(a) * l * ry,
          z * (.62 + .6 * r.nextDouble()),
        ));
      }
    }
    return out;
  }();

  /// The puffs round every place, in squares of [_square]; empty where the
  /// sky is.
  static const _square = 32.0;
  static final _near = <int, List<(double, double, double)>>{};
  static List<(double, double, double)> _puffsAt(double x, double y) {
    final i = (x / _square).floor(), j = (y / _square).floor();
    return _near[i << 16 ^ (j & 0xffff)] ??= [
      for (final (cx, cy, r) in _puffs)
        if (_gap(cx, i) * _gap(cx, i) + _gap(cy, j) * _gap(cy, j) <
            pow(max(r * 1.15, r + 6), 2))
          (cx, cy, r),
    ];
  }

  /// How far [at] is from the [i]th row of squares.
  static double _gap(double at, int i) =>
      max(0, max(i * _square - at, at - (i + 1) * _square));

  /// Where a point lies on the heap: how it leans to us, and how solid it is.
  static (double, double, double, double) _heap(Noise n, double x, double y) {
    final a = n.fbm(x * .016, y * .016, 5) - .5,
        b = n.fbm(x * .016 + 31, y * .016 + 9, 5) - .5,
        wx = x + 44 * a,
        wy = y + 40 * b;
    final puffs = _puffsAt(wx, wy);
    if (puffs.isEmpty) return (0, 0, 0, 0);
    double nx = 0, ny = 0, edge = 1e9, sum = 1e-9;
    for (final (cx, cy, r) in puffs) {
      final dx = (wx - cx) / r, dy = (wy - cy) / r, q = dx * dx + dy * dy;
      edge = min(edge, (sqrt(q) - 1) * r);
      if (q < 1.3) {
        // Puffs melt into each other where they meet.
        final w = exp((q < 1 ? sqrt(1 - q) * r : (1 - q) * r) / 5.5);
        sum += w;
        nx += dx * w;
        ny += dy * w;
      }
    }
    nx /= sum;
    ny /= sum;
    final fine = n.fbm(x * .07, y * .07, 3) - .5;
    return (
      nx + fine * .7,
      ny + (n.fbm(x * .07 + 5, y * .07, 3) - .5) * .7,
      1 - smooth(-7, 5, edge),
      sqrt(max(0, 1 - nx * nx - ny * ny)),
    );
  }

  static double _foot(double y) => 1 - smooth(622, 650, y);

  static (Rgb, double) _tower(Noise n, double x, double y) {
    final (nx, ny, solid, nz) = _heap(n, x, y);
    if (solid <= 0) return (const Rgb(0, 0, 0), 0);
    final v =
        clamp(.30 - .34 * nx - .46 * ny + .16 * nz) *
            mix(1, .45, smooth(520, 640, y)) +
        .10 * (1 - smooth(380, 560, y));
    final k = Rgb.hex(0x1c2744)
        .mix(Rgb.hex(0x45547a), smooth(.05, .38, v))
        .mix(Rgb.hex(0x8b9ab6), smooth(.38, .68, v))
        .mix(Rgb.hex(0xd9dfe4), smooth(.68, .98, v));
    return (k, solid * _foot(y));
  }

  /// The same heap, seen by the lights inside it.
  static void _lit(
    Noise n,
    double x,
    double y,
    void Function(int light, Rgb ink, double a) put,
  ) {
    (double, double, double, double)? heap;
    for (final (i, (gx, gy, w)) in _lights.indexed) {
      final dx = x - gx, dy = y - gy, far = sqrt(dx * dx + dy * dy) / w;
      if (far > 1) continue;
      final (nx, ny, solid, nz) = heap ??= _heap(n, x, y);
      if (solid <= 0) return;
      final to = far < .001 ? 0.0 : -(nx * dx + ny * dy) / (far * w),
          v = clamp(.52 + .50 * to + .20 * (1 - nz));
      put(
        i,
        Rgb.hex(
          0xffcf98,
        ).mix(Rgb.hex(0xfff6dc), smooth(.4, 1, v * (1.25 - far))),
        solid * _foot(y) * pow(1 - far, 1.5) * clamp(.30 + .90 * v),
      );
    }
  }

  static const _lights = [
    (196.0, 548.0, 190.0),
    (316.0, 508.0, 180.0),
    (252.0, 446.0, 150.0),
    (372.0, 584.0, 150.0),
  ];

  static double _high(double x, double y) =>
      (1 - smooth(300, 480, y)) * smooth(-60, 190, x);

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky(
        'sky',
        box(-10, -190, 560, 960),
        const [
          (0, 0x0a1230),
          (.30, 0x15214a),
          (.56, 0x263a68),
          (.74, 0x46608a),
          (.87, 0x7f93a8),
          (1, 0xc0b8ac), //
        ],
        seed: 181,
        stroke: 0xd5e2ff,
        strokeAlpha: .035,
      ),
      galaxy(
        'stars',
        box(-10, -210, 600, 920),
        seed: 44,
        centre: p(280, 200),
        lean: -.8,
        glow: .5,
        fade: .85,
        small: 3400,
        large: 60,
      ),
      cloudBank(
        'high',
        box(-60, -190, 1040, 700),
        seed: 63,
        light: 0x5f7396,
        mid: 0x36476c,
        shade: 0x17213f,
        cover: .42,
        size: .0052,
        stretch: 3,
        soft: .10,
        sun: (.5, .8),
        alpha: .92,
        where: _high,
      ),
      bakePixels(this, 'tower', box(-80, 340, 640, 320), 1.6, 24, _tower),
      bakeLayers(
        this,
        'lit',
        _lights.length,
        box(-80, 340, 640, 320),
        1.1,
        24,
        _lit,
      ),
      mountains(
        'ridge',
        box(-10, 600, 560, 90),
        seed: 44,
        top: 668,
        peaks: const [Peak(90, 24, 90), Peak(340, 34, 120), Peak(500, 20, 60)],
        light: 0x6f8098,
        mid: 0x4a5a78,
        shade: 0x33415f,
        haze: 0x9aa4b0,
        rough: 9,
        size: .014,
        sun: -1,
        hazeFrom: 8,
        hazeTo: 44,
      ),
      bake('plain', box(-10, 640, 560, 460), _plain, 2),
      bake('tree', box(330, 560, 220, 270), _tree, 2.2),
    ]);
  }

  static double _ground(double x) => 668 - 3 * sin(x * .012);

  void _plain() {
    meadow(
      _ground,
      const [0x6a7a80, 0x44586a, 0x2a3c52, 0x18263e],
      9,
      deep: 260,
      hi: 0xa3b0ac,
      lo: 0x1c2b44,
      strokes: 2000,
      z: 1.3,
    );
    // Wet places that hold the sky.
    final r = Random(5);
    for (final (x, y, w, h) in const [
      (150.0, 716.0, 90.0, 5.0),
      (330.0, 742.0, 70.0, 5.6),
      (96.0, 776.0, 120.0, 10.0),
      (260.0, 838.0, 170.0, 17.0),
      (452.0, 800.0, 60.0, 7.0),
    ]) {
      oval(x, y, w, h, 0x1c2b44, 0, .5);
      oval(
        x,
        y,
        w - 3,
        h - 1,
        grad(0, y - h, 0, y + h, const [0xb7c0c4, 0x6f86a4, 0x36507a]),
      );
      for (int i = 0; i < 8; i++) {
        final xx = x + (r.nextDouble() - .5) * w * 1.3;
        final yy = y + (r.nextDouble() - .5) * h * .9;
        line(xx, yy, xx + 14 + r.nextDouble() * 20, yy, 0xf4f2e6, .8, .4);
      }
    }
    grass(
      -10,
      550,
      (x) => 900 + 8 * sin(x * .02),
      420,
      6,
      const [0x14213a, 0x2c4058, 0x64788a],
      tall: 50,
      lean: .4,
      w: 2,
    );
  }

  void _tree() {
    shade(438, 806, 150, 14, .4, 6, 0x0d1630);
    path(
      'M 424 808 C 432 780 430 752 426 726 L 448 724 C 446 752 448 782 460 808 Z',
      grad(424, 0, 460, 0, const [0x4a4a5a, 0x1c2238]),
    );
    bough(
      'M 434 736 C 424 706 400 690 380 676',
      7,
      2,
      dark: 0x1c2238,
      mid: 0x3a4056,
      hi: 0x7a8494,
    );
    bough(
      'M 440 732 C 446 700 470 684 490 670',
      7,
      2,
      dark: 0x1c2238,
      mid: 0x3a4056,
      hi: 0x7a8494,
    );
    final r = Random(8);
    for (int i = 0; i < 90; i++) {
      final a = i * 2.39996,
          l = sqrt((i + .5) / 90),
          x = 436 + cos(a) * l * 92,
          y = 656 + sin(a) * l * (sin(a) < 0 ? 64 : 40);
      for (int j = 0; j < 9; j++) {
        final b = r.nextDouble() * tau, q = sqrt(r.nextDouble()) * 16;
        blade(
          x + cos(b) * q,
          y + sin(b) * q * .8,
          10 + r.nextDouble() * 6,
          r.nextDouble() * tau,
          dark: 0x1f3040,
          hi: blend(
            0x3f5a62,
            0x9ab0a8,
            clamp((436 - x) / 180 + .5 + (656 - y) / 160),
          ),
          wide: 1.1,
        );
      }
    }
  }

  @override
  void paintWorld() {
    final down = _down, off = _away;
    group(() {
      c.translate(0, down * .5);
      layer('sky');
      group(() {
        c.translate(-22, 14);
        stars('stars', .25 + .75 * off);
      });
      group(() {
        c.translate(-60 + 640 * off + t * 2, 0);
        layer('high');
      });
    });
    // Slow breaths of light, each somewhere else in the heap.
    double breath(double from, double long) =>
        pow(sin(pi * clamp((t - from) / long)), 2).toDouble();
    final glow = [
      for (int i = 0; i < 9; i++)
        (breath(.3 + i * 3.7, 4.2), const [0, 2, 1, 3][i % 4]),
    ];
    group(() {
      c.translate(0, down * .97);
      // The storm goes: smaller, further to the left.
      final z = mix(.80, .46, off), x = mix(10, -40, off);
      group(() {
        c.translate(200 + x, 652);
        c.scale(z);
        c.translate(-200, -652);
        // Rain under it, like a curtain.
        final s = Strokes(), r = Random(6);
        for (int i = 0; i < 150; i++) {
          final x = 30 + r.nextDouble() * 400,
              f = (r.nextDouble() + t * .5) % 1,
              y = 610 + f * 40;
          // It thins out over the water.
          final a = (6 * (1 - smooth(.5, 1, f))).ceil() / 6;
          s.line(x, y, x - 5, y + 22, 0xb8c6d4, 1, .30 * a);
        }
        path(
          'M 40 612 L 430 612 L 404 674 L 8 674 Z',
          grad(
            0,
            612,
            0,
            674,
            const [0x8fa0b8, 0x8fa0b8],
            null,
            const [.42, .06],
          ),
        );
        s.paint(this);
        layer('tower');
        for (final (v, i) in glow) {
          if (v > 0) layer('lit$i', v * .92);
        }
      });
      layer('ridge');
    });
    final v = glow.map((g) => g.$1).reduce(max);
    group(() {
      c.translate(0, down);
      layer('plain');
      // The ground answers the light a little.
      rect(
        -10,
        660,
        560,
        170,
        radial(
          190,
          668,
          300,
          const [0xfff0cc, 0xffe2b0],
          [.20 * v * (1 - .5 * off), 0],
        ),
      );
      swayed(
        'tree',
        808,
        .020 * sin(t * 1.1) * (1 - .6 * off) + .008 * sin(t * 2.3),
      );
    });
  }
}
