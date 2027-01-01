import 'dart:math' hide e;
import 'dart:ui' hide Gradient, Image, TextStyle, window;

import '../../engine/film.dart';
import '../../engine/land.dart';
import '../../engine/noise.dart';
import '../../engine/plants.dart';
import '../../engine/recited.dart';
import '../../engine/sketch.dart';
import '../../engine/sky.dart';
import '../../engine/water.dart';
import '../card_page.dart';

/// The new moon: a thread of light in the afterglow. Beside it, from an old
/// palm, hangs a dry date stalk with the same curve, as the ayah says.
class HilalPage extends CardPage {
  HilalPage(CardWords text)
    : super(
        text,
        const FilmPalette(
          gold: 0xc09250,
          gleam: 0xffe8b8,
          ink: 0xfbf3e2,
          accent: 0xffd79a,
          sheet: [0x3a4c7c, 0x26345f, 0x141d40],
          night: true,
        ),
      );

  static const _shade = 0x101a3c;
  @override
  WordInk get words => const WordInk(
    ink: 0xfbf5e8,
    lit: 0xffd98e,
    glow: 0xffc577,
    glowAlpha: .25,
    second: 0xe4e6f0,
    shadow: 16,
    shadowColor: _shade,
  );
  @override
  CardInk get cover => const CardInk(
    ink: 0xfcf5e6,
    second: 0xdfe3f0,
    accent: 0xffd690,
    shadow: _shade,
  );
  @override
  (double, double) get coverRoom => (54, 430);
  @override
  (double, double) get ayahRoom => (48, 580);
  @override
  (double, double) get letterRoom => (40, 590);
  @override
  double get coverSize => 118;
  @override
  FilmNature get nature => around(NatureSound.evening);

  double get _down => mix(mix(0, 134, rise), 128, back);
  static const _water = 818.0;
  static double _low(double x, double y) =>
      smooth(480, 580, y) * (1 - smooth(690, 740, y));

  @override
  Future<void> prepareWorld() async {
    await Future.wait([
      washSky(
        'dusk',
        box(-10, -190, 560, 1120),
        const [
          (0, 0x101a42),
          (.235, 0x1d2f62),
          (.415, 0x35508a),
          (.54, 0x6a7ca6),
          (.64, 0xb79aa6),
          (.72, 0xf0ae8a),
          (.79, 0xffb46e),
          (.90, 0xf98f50),
          (1, 0xf98f50), //
        ],
        seed: 171,
        stroke: 0xdce6ff,
        strokeAlpha: .04,
      ),
      starSheet('stars', box(-10, -130, 560, 720), seed: 33, count: 210),
      moonDisc('moon', 40, seed: 5),
      cloudBank(
        'streaks',
        box(-140, 460, 860, 290),
        seed: 42,
        light: 0xffcf98,
        mid: 0xc98a8c,
        shade: 0x5f5a86,
        cover: .58,
        size: .0098,
        stretch: 7,
        soft: .05,
        sun: (-.2, .95),
        alpha: .85,
        where: _low,
      ),
      bake('grove', box(-10, 660, 560, 170), _grove, 2.2),
      layWater(
        'river',
        260,
        const [(0, 0xffb878), (.24, 0xc98a8e), (.6, 0x55618f), (1, 0x1e2b58)],
        light: 0xffe6b8,
        dark: 0x1a2650,
        seed: 4,
        calm: .85,
      ),
      bake('palm', box(300, 480, 300, 640), _palm, 2),
      bake('bank', box(-40, 860, 640, 240), _bank, 2),
    ]);
  }

  void _grove() {
    final r = Random(8);
    path(
      'M -10 $_water L -10 776 Q 90 764 200 776 Q 330 788 550 768 L 550 $_water Z',
      grad(0, 764, 0, _water, const [0x4a4470, 0x2b2c56]),
    );
    for (int i = 0; i < 9; i++) {
      final x = 196 + i * 15.0 + r.nextDouble() * 5,
          h = 14 + r.nextDouble() * 16;
      rect(x, 782 - h, 14, h + 6, blend(0x3a3866, 0x6a5a80, r.nextDouble()));
      if (i % 2 == 0) dot(x + 7, 776 - h * .3, 1.4, 0xffd88c);
    }
    rect(258, 734, 6, 48, 0x4a4470);
    path('M 256 734 L 261 724 L 266 734 Z', 0x4a4470);
    path('M 278 768 Q 278 754 290 752 Q 302 754 302 768 Z', 0x5a4f7a);
    for (final (x, h) in const [
      (20.0, 70.0),
      (44.0, 92.0),
      (70.0, 66.0),
      (102.0, 82.0),
      (150.0, 60.0),
      (350.0, 64.0),
      (384.0, 84.0),
      (420.0, 62.0),
      (520.0, 74.0),
    ]) {
      path(
        'M $x 790 Q ${x + 3} ${790 - h * .5} ${x + 1} ${790 - h}',
        0x24264e,
        3.4,
      );
      for (int k = 0; k < 9; k++) {
        blade(
          x + 1,
          790 - h,
          25,
          -2.3 + k * .575,
          dark: 0x1c2048,
          hi: 0x5a527c,
          wide: .55,
        );
      }
    }
  }

  /// The old palm close to us, at the right.
  void _palm() {
    path(
      'M 440 1120 C 452 960 440 800 462 640 L 492 640 C 480 800 498 960 500 1120 Z',
      grad(440, 0, 502, 0, const [0x8a5c50, 0x4a3450, 0x231f42]),
    );
    final r = Random(5);
    for (int i = 0; i < 27; i++) {
      final y = 650.0 + i * 17.6,
          x = 462 - 12 * smooth(640, 1000, y) + 5 * sin(y * .010),
          w = 32 + 8 * smooth(700, 1100, y);
      path(
        'M $x ${y + 8} L ${x + w * .2} ${y - 5} L ${x + w * .48} ${y + 7} L ${x + w * .74} ${y - 5} L ${x + w} ${y + 8} L ${x + w} ${y + 14} L $x ${y + 14} Z',
        i.isEven ? 0x5a3f56 : 0x3a2c4a,
        0,
        .9,
      );
      path(
        'M $x ${y + 8} L ${x + w * .2} ${y - 5} L ${x + w * .48} ${y + 7}',
        0xd09070,
        1.1,
        .6,
      );
    }
    // Old leaf bases under the crown.
    for (int i = 0; i < 13; i++) {
      final a = -.9 + i * .15;
      blade(
        476 + a * 12,
        664,
        40 + r.nextDouble() * 12,
        pi + a * .9,
        dark: 0x3a2c4a,
        hi: 0x9a6a5c,
        wide: .8,
      );
    }
  }

  void _bank() {
    double y(double x) =>
        942 - 46 * smooth(330, 560, x) - 16 * smooth(120, -30, x);
    path(
      Path()
        ..moveTo(-40, 1100)
        ..lineTo(-40, y(-40))
        ..lineTo(120, y(120) + 6)
        ..quadraticBezierTo(300, 960, 420, y(420))
        ..lineTo(600, y(600))
        ..lineTo(600, 1100)
        ..close(),
      grad(0, 900, 0, 1010, const [0x2a2a54, 0x12163a]),
    );
    grass(
      -40,
      600,
      (x) => y(x) + 14,
      420,
      5,
      const [0x14183c, 0x2a2c58, 0x5a4a70],
      tall: 44,
      lean: .35,
      w: 2,
    );
  }

  /// One long feathered leaf from the crown: its line and its leaflets.
  void _frond(double a, double l, double droop, double sway, int seed) {
    final from = p(477, 642), dir = Offset(cos(a), sin(a));
    final mid = from + dir * l * .55 + Offset(0, -l * .10),
        tip = from + dir * l + Offset(sway * l * .9, droop * l + sway * 6);
    final spine = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(mid.dx + sway * l * .3, mid.dy, tip.dx, tip.dy);
    final hi = Path(), lo = Path();
    for (final m in spine.computeMetrics()) {
      const n = 34;
      for (int i = 3; i < n; i++) {
        final q = m.getTangentForOffset(m.length * i / n)!,
            f = i / n,
            w = l * .30 * sin(pi * pow(f, .62)) + 5;
        for (final s in const [-1.0, 1.0]) {
          final d0 = q.vector.direction + s * mix(1.15, .62, f),
              t0 =
                  q.position +
                  Offset(cos(d0), sin(d0)) * w +
                  Offset(0, w * .22);
          final n0 = Offset(-sin(d0), cos(d0)) * 1.7,
              leaf = Path()
                ..moveTo(q.position.dx, q.position.dy)
                ..quadraticBezierTo(
                  (q.position.dx + t0.dx) / 2 + n0.dx * 2,
                  (q.position.dy + t0.dy) / 2 + n0.dy * 2,
                  t0.dx,
                  t0.dy,
                )
                ..quadraticBezierTo(
                  (q.position.dx + t0.dx) / 2 - n0.dx * 2,
                  (q.position.dy + t0.dy) / 2 - n0.dy * 2,
                  q.position.dx,
                  q.position.dy,
                );
          (s * cos(a) > 0 ? lo : hi).addPath(leaf, Offset.zero);
        }
      }
    }
    path(lo, 0x1d2350);
    path(hi, 0x343264);
    path(spine, 0x9a6a6a, 2);
  }

  @override
  void paintWorld() {
    final down = _down,
        wind = .5 * sin(t * .75) + .3 * sin(t * 1.4 + 1),
        late = life;
    group(() {
      c.translate(0, down * .5);
      layer('dusk');
      stars('stars', .55 + .45 * late);
    });
    rect(
      -10,
      380 + down * .9,
      560,
      440,
      radial(
        190,
        800 + down * .9,
        420,
        const [0xffd08a, 0xffa864],
        [.42 - .16 * late, 0],
      ),
    );
    // The young moon goes down slowly, its lit edge towards the sun.
    final mx = 196 + 8 * late, my = 500 + 26 * late + down * .82;
    dot(
      mx,
      my,
      130,
      radial(mx, my, 130, const [0xfff2d0, 0xffdca0], const [.22, 0]),
    );
    place(
      mx,
      my,
      1,
      .62,
      () => phasedMoon('moon', 0, 0, 40, .055, left: false),
    );
    group(() {
      c.translate(-t * 1.6 + 10, down * .8);
      layer('streaks');
    });
    group(() {
      c.translate(0, down);
      layer('grove');
      water('river', _water);
      lightPath(
        188,
        _water,
        170,
        0xffe2a8,
        a: .8,
        narrow: 16,
        wide: 60,
        count: 90,
      );
      layer('bank');
      // Leaves behind, the stalk, the trunk, leaves in front.
      const back = [
        (-2.75, 170.0, .18),
        (-2.30, 178.0, .05),
        (-1.85, 172.0, -.02),
        (-1.30, 168.0, .02),
        (-.80, 170.0, .08),
        (-.30, 168.0, .24),
      ];
      for (final (i, (a, l, d0)) in back.indexed) {
        _frond(a, l, d0, .035 * sin(t * .8 + i * .9) + .02 * wind, i);
      }
      _stalk(.05 * sin(t * .95) + .02 * sin(t * 1.9));
      layer('palm');
      const front = [
        (-3.05, 150.0, .42),
        (-2.55, 160.0, .30),
        (-.62, 156.0, .32),
        (.0, 148.0, .46),
      ];
      for (final (i, (a, l, d0)) in front.indexed) {
        _frond(a, l, d0, .04 * sin(t * .85 + i * 1.3 + 2) + .02 * wind, i + 9);
      }
    });
  }

  /// The old stalk of a bunch of dates: dry, yellow and bent like the moon.
  void _stalk(double a) => group(() {
    c.translate(462, 650);
    c.rotate(a);
    c.translate(-462, -650);
    const bow = 'M 462 650 C 420 640 372 662 352 706 C 344 726 344 744 350 760';
    path(bow, 0x6a4a34, 8.6);
    path(bow, grad(350, 650, 462, 760, const [0xffd98c, 0xd9984c]), 6);
    path(bow, 0xfff0c0, 1.6, .85);
    final r = Random(4);
    for (int i = 0; i < 17; i++) {
      final x = 350 + (i - 8) * 1.3,
          dx = (i - 8) * 4.4,
          l = 62 + r.nextDouble() * 34,
          w = 2.4 * sin(t * 1.3 + i);
      path(
        'M $x 757 C ${x + dx * .4} ${757 + l * .3} ${x + dx + w * .5} ${757 + l * .6} ${x + dx * 1.15 + w} ${757 + l}',
        i.isEven ? 0xe9b05c : 0xc07f44,
        1.7,
      );
      for (int k = 0; k < 2; k++) {
        if (r.nextInt(3) == 0) continue;
        final f = .55 + k * .32;
        oval(x + dx * f + w * f, 757 + l * f, 2.6, 3.6, 0x8a4a34);
      }
    }
  });
}
