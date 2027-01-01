import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/ground.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/strokes.dart';
import '../quran_page.dart';

/// The desert as the night ends. The dunes are ground lit by a low sun, and
/// morning comes over them while the ayat are recited.
class DesertPage extends QuranPage {
  DesertPage(QuranWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xd3a158,
          gleam: 0xffdf8c,
          ink: 0xfff4d5,
          accent: 0xf8c87c,
          sheet: [0x242f5b, 0x101c40, 0x060c27],
          night: true,
        ),
      );

  @override
  WordInk get words => const WordInk(
    ink: 0xfdf4e2,
    lit: 0xffd488,
    glow: 0xffbe6c,
    glowAlpha: .28,
    second: 0xfffafa,
    shadow: 18,
    shadowColor: 0x0d1536,
  );
  @override
  (double, double) get room => (60, 586);
  @override
  double get margin => -22;
  @override
  double get largest => 64;

  double get _day => e(1.5, duration * .96);

  /// Clouds low in the sky, and at its sides: not behind the words.
  static double _overSand(double x, double y) =>
      smooth(480, 560, y) *
      (1 - smooth(630, 672, y)) *
      max(smooth(585, 625, y), smooth(170, 290, (x - 270).abs()));

  @override
  Future<void> prepareWorld() => Future.wait([
    washSky(
      'night',
      box(-10, -10, 560, 760),
      const [
        (0, 0x070d2e),
        (.32, 0x10204f),
        (.58, 0x26407a),
        (.76, 0x52659a),
        (.88, 0x99849f),
        (.96, 0xdd9f92),
        (1, 0xf2b594),
      ],
      seed: 91,
      stroke: 0xd9e2ff,
      strokeAlpha: .035,
    ),
    washSky(
      'day',
      box(-10, -10, 560, 760),
      const [
        (0, 0x162658),
        (.30, 0x2b4580),
        (.54, 0x4d6199),
        (.72, 0x6d6b9d),
        (.80, 0x84749b),
        (.87, 0xdc988f),
        (.93, 0xffc48c),
        (1, 0xffdf9f),
      ],
      seed: 92,
      stroke: 0xffe6d0,
      strokeAlpha: .04,
    ),
    starSheet('stars', box(-60, -60, 660, 700), seed: 12, count: 460),
    cloudBank(
      'cloud',
      box(-80, 470, 760, 210),
      seed: 38,
      light: 0xffc9a0,
      mid: 0xc48a9c,
      shade: 0x6b6796,
      cover: .57,
      size: .012,
      stretch: 6,
      sun: (0, 1),
      alpha: .8,
      where: _overSand,
    ),
    _sand(
      'sand at night',
      const [
        (0, 0x141a45),
        (.28, 0x2a2b5e),
        (.52, 0x5a4672),
        (.76, 0x97687c),
        (1, 0xc98e84),
      ],
      haze: 0x5e5f92,
      far: 0xa98a9c,
    ),
    _sand(
      'sand by day',
      const [
        (0, 0x5a3060),
        (.20, 0x944a68),
        (.40, 0xd2735a),
        (.60, 0xf4a05c),
        (.80, 0xffc97a),
        (1, 0xffe7ac),
      ],
      haze: 0xf2a688,
      far: 0xffcf9c,
    ),
    bake('inn', box(-110, -130, 260, 150), _inn, 3),
  ]);

  Future<void> _sand(
    String id,
    List<(double, int)> tones, {
    required int haze,
    required int far,
  }) => terrain(
    id,
    box(-10, 610, 560, 360),
    _dunes(tones, haze, far),
    eye: 10.6,
    horizon: 676,
    focal: 620,
    near: 13,
    far: 420,
    steps: 760,
    sun: (-.88, .46, .34),
    shadow: .8,
  );

  static Ground Function() _dunes(
    List<(double, int)> tones,
    int haze,
    int far,
  ) => () {
    final n = Noise(12), m = Noise(40), grain = Noise(5);
    final ramp = Ramp(tones), fog = Rgb.hex(haze), last = Rgb.hex(far);
    return Ground(
      (x, z) {
        // Long crests across the wind, steep on the lee side.
        final warp = n.fbm(x * .012 + 9, z * .016, 3) * 5.2;
        final v = z * .052 + x * .017 + warp * .62, f = v - v.floorToDouble();
        final lean = f < .70
            ? s(f / .70)
            : pow(1 - (f - .70) / .30, 1.35).toDouble();
        final tall =
            1.3 + 4.6 * smooth(.34, .70, m.fbm(x * .010 + 3, z * .012 + 7, 3));
        final small =
            .34 * sin(x * .19 + z * .11 + warp * 3) * n.at(x * .05, z * .05);
        // A quiet hollow before us, and higher sand to the sides.
        final side =
            5.6 * smooth(10, 60, (x - z * .02).abs()) * smooth(14, 60, z);
        return lean * tall * smooth(5, 26, z) + small + side;
      },
      (at) {
        // Ripples the wind left, only close to us.
        final x = at.x, z = at.z, close = 1 - smooth(22, 90, z);
        final wave = sin((z * 3.1 + x * .9 + 2.2 * n.at(x * .4, z * .4)) * 2.3);
        final v = clamp(
          .10 +
              at.lit * 1.36 +
              wave * .055 * close +
              (grain.at(x * 9, z * 9) - .5) * .05 * close,
        );
        return ramp
            .read(v)
            .mix(fog, .72 * smooth(60, 330, z))
            .mix(last, .8 * smooth(260, 420, z));
      },
    );
  };

  static const _lamps = [
    (20.0, -8.0),
    (-51.0, -22.0),
    (91.0, -22.0),
    (-12.0, -20.0),
    (44.0, -20.0),
  ];

  /// A small walled inn with palms, seen across the sand.
  void _inn() {
    const wall = 0x8a5a68, dark = 0x3a2850, rim = 0xf6b98c;
    void palm(double x, double y, double h, double lean) {
      final top = p(x + lean, y - h);
      Path trunk(double off) => Path()
        ..moveTo(x + off, y)
        ..quadraticBezierTo(
          x + lean * .2 + off,
          y - h * .6,
          top.dx + off,
          top.dy,
        );
      path(trunk(0), dark, 2.6);
      path(trunk(-.7), rim, .7, .7);
      for (int i = 0; i < 9; i++) {
        final a = -pi + i * pi / 8 + .1 * sin(i * 3.0),
            l = 19 + 3 * sin(i * 2.0);
        final dx = cos(a) * l, dy = sin(a) * l;
        path(
          Path()
            ..moveTo(top.dx, top.dy)
            ..quadraticBezierTo(
              top.dx + dx * .6,
              top.dy + dy * .8 - 5,
              top.dx + dx,
              top.dy + dy * .62 + 6,
            )
            ..quadraticBezierTo(
              top.dx + dx * .5,
              top.dy + dy * .5 + 1,
              top.dx,
              top.dy,
            ),
          i < 4 ? blend(dark, rim, .28) : dark,
        );
      }
    }

    palm(-78, 6, 62, -8);
    palm(-64, 8, 44, 7);
    palm(104, 6, 56, 9);
    rect(
      -52,
      -34,
      140,
      44,
      grad(-52, 0, 88, 0, [blend(wall, rim, .5), wall, dark]),
    );
    for (int i = 0; i < 17; i++) {
      final x = -52 + i * 8.4;
      rect(x, -39, 4.6, 5.4, blend(wall, rim, .45 - i * .02));
      line(x, -39, x + 4.6, -39, rim, .8);
    }
    for (final (x, w, h) in const [
      (-60.0, 17.0, 52.0),
      (82.0, 17.0, 52.0),
      (4.0, 32.0, 58.0),
    ]) {
      rect(
        x,
        10 - h,
        w,
        h,
        grad(x, 0, x + w, 0, [blend(wall, rim, .6), wall, dark]),
      );
      line(x - 1, 10 - h, x + w + 1, 10 - h, rim, 1.1);
      for (double i = x; i < x + w - 2; i += 5.4) {
        rect(i, 6 - h, 3.2, 4, blend(wall, rim, .5));
      }
    }
    // The gate, lit from the court.
    const gate = 'M 11 10 L 11 -16 Q 11 -26 20 -31 Q 29 -26 29 -16 L 29 10 Z';
    path(gate, grad(0, -31, 0, 10, [0xb0521c, 0xffb548, 0xfff0b8]));
    path(gate, rim, 1);
    path(
      'M -40 10 L -40 -8 Q -40 -14 -35 -17 Q -30 -14 -30 -8 L -30 10 Z M 52 10 L 52 -8 Q 52 -14 57 -17 Q 62 -14 62 -8 L 62 10 Z',
      0x2a1a3c,
    );
    for (final (x, y) in _lamps.skip(1)) {
      rect(x - 1.5, y - 3, 3, 6, 0xffcf7a);
    }
    path(
      'M 26 -48 C 20 -62 34 -66 40 -72 C 46 -66 60 -62 54 -48 Z',
      grad(22, 0, 58, 0, [blend(wall, rim, .7), wall, dark]),
    );
    line(40, -72, 40, -79, rim);
    crescent(40, -81, 2.3, rim, 1);
  }

  @override
  void paintWorld() {
    final day = _day;
    layer('night');
    layer('day', day);
    group(() {
      c.translate(270, 700);
      c.rotate(-.02 + glide(.0013, .07));
      c.translate(-270, -700);
      stars('stars', 1 - .92 * day);
    });
    twinkle(box(10, 20, 520, 420), 31, 15, 1 - day);
    const sunX = 84.0;
    final glow = 672 - 20 * day;
    // The light lies along the horizon; it leaves the words alone.
    place(
      sunX,
      glow,
      1,
      0,
      () => dot(
        0,
        0,
        400,
        radial(
          0,
          0,
          400,
          [0xfff0c0, 0xffb880, 0xffa080],
          [.16 + .74 * day, .05 + .15 * day, 0],
        ),
      ),
      .6,
    );
    final sunY = mix(742, 646, s(clamp((day - .06) / .94)));
    dot(sunX, sunY, 26, radial(sunX, sunY, 26, [0xfffce0, 0xfff2b0]));
    group(() {
      c.translate(glide(1.4, 110) - 16, 0);
      layer('cloud', .9);
    });
    // The inn stands where the far sand meets the sky.
    place(392, 688, .92, 0, () {
      layer('inn');
      for (final (i, (x, y)) in _lamps.indexed) {
        final v = (1 - .75 * day) * (.85 + .10 * sin(t * 1.3 + i * 2));
        final r = i == 0 ? 34.0 : 13.0;
        dot(x, y, r, radial(x, y, r, [0xffd080, 0xff9a4a], [.62 * v, 0]));
      }
    });
    layer('sand at night');
    layer('sand by day', day);
    // Sand smoking off the crests.
    final r = Random(9), smoke = Strokes();
    final ink = blend(0xb7a3c6, 0xffe9bd, day);
    for (int i = 0; i < 90; i++) {
      final f = (t * (.05 + .05 * r.nextDouble()) + r.nextDouble()) % 1;
      final x = -20 + f * 600;
      final y = 706 + r.nextDouble() * 210 + 4 * sin(f * 9 + i);
      final l = 8 + r.nextDouble() * 26;
      smoke.line(x, y, x + l, y - 1.4, ink, .7, .20 * sin(pi * f));
    }
    smoke.paint(this);
  }
}
